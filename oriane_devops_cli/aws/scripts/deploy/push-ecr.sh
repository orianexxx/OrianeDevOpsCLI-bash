#!/bin/bash

# =============================================================================
# ECR Image Push Script - Oriane Cloud SDK
# =============================================================================
# Wraps image tag detection and push to Amazon ECR with enhanced configurability.
# Refactored version of push_to_ecr.sh with improved structure and error handling.
#
# Features:
# - Automatic image tag detection from git commits
# - CLI parameter overrides for all configuration values  
# - .env file configuration with fallback defaults
# - Enhanced error handling and logging
# - Comprehensive build argument support
#
# Usage:
#   ./push-ecr.sh [options]
#
# Examples:
#   ./push-ecr.sh                                    # Use .env defaults
#   ./push-ecr.sh --tag v2.0.0                      # Override image tag
#   ./push-ecr.sh --region us-west-2 --tag latest   # Override region and tag
#   ./push-ecr.sh --repository my-repo --no-latest  # Custom repository, skip latest tag
# =============================================================================

set -euo pipefail

# Get script directory and source utilities
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UTILS_DIR="$(cd "${SCRIPT_DIR}/../utils" && pwd)"

# shellcheck source=../utils/common.sh
source "${UTILS_DIR}/common.sh"

# Script-specific usage function
usage() {
    cat << EOF
Usage: $(basename "${0}") [OPTIONS]

ECR Image Push Script - Build, tag, and push Docker images to Amazon ECR.

Options:
    --region REGION           AWS region for ECR (default: from .env or us-east-1)
    --account-id ID          AWS account ID (default: auto-detect)
    --repository NAME        ECR repository name (default: from .env)
    --tag TAG                Image tag (default: auto-generated from git/version)
    --image-name NAME        Local image name (default: from .env)
    --dockerfile PATH        Path to Dockerfile (default: auto-detect)
    --context PATH           Build context directory (default: project root)
    --no-latest             Skip pushing latest tag
    --no-build              Skip building, only push existing image
    --force-create          Force create repository even if it exists
    --non-interactive       Skip interactive prompts
    -f, --force             Force deployment without confirmation
    -y, --yes               Auto-confirm all prompts  
    -d, --debug             Enable debug output
    -h, --help              Show this help message

Environment Variables (.env):
    AWS_REGION              Default AWS region
    AWS_ACCOUNT_ID          AWS account ID (optional, auto-detected if not set)
    ECR_REPOSITORY_NAME     ECR repository name
    IMAGE_NAME              Local Docker image name
    PROJECT_VERSION         Project version for tagging
    
Examples:
    $(basename "${0}")                                    # Use .env configuration
    $(basename "${0}") --tag v2.0.0                      # Override image tag  
    $(basename "${0}") --region us-west-2 --no-latest    # Different region, no latest tag
    $(basename "${0}") --repository my-app --tag dev     # Custom repository and tag

EOF
}

# Default configuration values
DEFAULT_AWS_REGION="us-east-1"
DEFAULT_IMAGE_NAME="oriane-search-api-v1"
DEFAULT_REPOSITORY_NAME="oriane-search-api-v1"

# Configuration variables (will be set from .env and CLI args)
AWS_REGION=""
AWS_ACCOUNT_ID=""
ECR_REPOSITORY_NAME=""
IMAGE_NAME=""
PROJECT_VERSION=""
IMAGE_TAG=""
DOCKERFILE_PATH=""
BUILD_CONTEXT=""
PUSH_LATEST=true
SKIP_BUILD=false
FORCE_CREATE_REPO=false
NON_INTERACTIVE=false

# Parse command line arguments
parse_script_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --region)
                AWS_REGION="$2"
                shift 2
                ;;
            --account-id)
                AWS_ACCOUNT_ID="$2"
                shift 2
                ;;
            --repository)
                ECR_REPOSITORY_NAME="$2"
                shift 2
                ;;
            --tag)
                IMAGE_TAG="$2"
                shift 2
                ;;
            --image-name)
                IMAGE_NAME="$2"
                shift 2
                ;;
            --dockerfile)
                DOCKERFILE_PATH="$2"
                shift 2
                ;;
            --context)
                BUILD_CONTEXT="$2"
                shift 2
                ;;
            --no-latest)
                PUSH_LATEST=false
                shift
                ;;
            --no-build)
                SKIP_BUILD=true
                shift
                ;;
            --force-create)
                FORCE_CREATE_REPO=true
                shift
                ;;
            --non-interactive)
                NON_INTERACTIVE=true
                shift
                ;;
            *)
                # Let common.sh handle standard args (--force, --yes, --debug, --help)
                break
                ;;
        esac
    done
}

# Detect and generate image tag
detect_image_tag() {
    if [[ -n "${IMAGE_TAG}" ]]; then
        info "Using provided image tag: ${IMAGE_TAG}"
        return
    fi

    # Try to detect from git
    local git_commit git_tag timestamp
    
    if git_commit=$(git rev-parse --short HEAD 2>/dev/null); then
        # Check if we're on a tagged commit
        if git_tag=$(git describe --exact-match --tags 2>/dev/null); then
            IMAGE_TAG="${git_tag}"
            info "Using git tag: ${IMAGE_TAG}"
        else
            # Use version + git commit + timestamp
            timestamp=$(date -u +'%Y%m%d-%H%M%S')
            IMAGE_TAG="${PROJECT_VERSION:-1.0.0}-${git_commit}-${timestamp}"
            info "Generated tag from git: ${IMAGE_TAG}"
        fi
    else
        # Fallback to version + timestamp
        timestamp=$(date -u +'%Y%m%d-%H%M%S')
        IMAGE_TAG="${PROJECT_VERSION:-1.0.0}-${timestamp}"
        warn "No git repository found, using timestamp-based tag: ${IMAGE_TAG}"
    fi
}

# Auto-detect Dockerfile path
detect_dockerfile() {
    if [[ -n "${DOCKERFILE_PATH}" ]]; then
        validate_file "${DOCKERFILE_PATH}" "Dockerfile"
        return
    fi

    local potential_paths=(
        "${PROJECT_ROOT}/Dockerfile"
        "${PROJECT_ROOT}/api/search/Dockerfile"
        "${PROJECT_ROOT}/deploy/docker/Dockerfile"
        "${PROJECT_ROOT}/docker/Dockerfile"
    )

    for path in "${potential_paths[@]}"; do
        if [[ -f "${path}" ]]; then
            DOCKERFILE_PATH="${path}"
            info "Auto-detected Dockerfile: ${DOCKERFILE_PATH}"
            return
        fi
    done

    fatal "No Dockerfile found. Please specify with --dockerfile option" 4
}

# Auto-detect AWS account ID
detect_aws_account_id() {
    if [[ -n "${AWS_ACCOUNT_ID}" ]]; then
        info "Using provided AWS account ID: ${AWS_ACCOUNT_ID}"
        return
    fi

    debug "Auto-detecting AWS account ID..."
    if AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text 2>/dev/null); then
        info "Auto-detected AWS account ID: ${AWS_ACCOUNT_ID}"
    else
        fatal "Failed to detect AWS account ID. Please ensure AWS credentials are configured" 5
    fi
}

# Ensure ECR repository exists
ensure_ecr_repository() {
    local registry_domain="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
    
    info "Checking ECR repository: ${ECR_REPOSITORY_NAME}"
    
    if aws ecr describe-repositories --repository-names "${ECR_REPOSITORY_NAME}" --region "${AWS_REGION}" >/dev/null 2>&1; then
        success "ECR repository '${ECR_REPOSITORY_NAME}' exists"
        return
    fi

    if [[ "${FORCE_CREATE_REPO}" == "true" ]] || [[ "${NON_INTERACTIVE}" == "true" ]] || confirm "ECR repository '${ECR_REPOSITORY_NAME}' does not exist. Create it?" "y"; then
        info "Creating ECR repository: ${ECR_REPOSITORY_NAME}"
        aws ecr create-repository \
            --repository-name "${ECR_REPOSITORY_NAME}" \
            --region "${AWS_REGION}" \
            --image-scanning-configuration scanOnPush=true \
            --encryption-configuration encryptionType=AES256
        success "ECR repository '${ECR_REPOSITORY_NAME}' created"
    else
        fatal "ECR repository required but not created" 6
    fi
}

# Authenticate with ECR
authenticate_ecr() {
    local registry_domain="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
    
    info "Authenticating with ECR registry: ${registry_domain}"
    
    if aws ecr get-login-password --region "${AWS_REGION}" | docker login --username AWS --password-stdin "${registry_domain}"; then
        success "ECR authentication successful"
    else
        fatal "ECR authentication failed" 7
    fi
}

# Build Docker image
build_docker_image() {
    if [[ "${SKIP_BUILD}" == "true" ]]; then
        info "Skipping build (--no-build flag set)"
        
        # Verify image exists locally
        if ! docker images --format "table {{.Repository}}:{{.Tag}}" | grep -q "${IMAGE_NAME}:${IMAGE_TAG}"; then
            fatal "Image ${IMAGE_NAME}:${IMAGE_TAG} not found locally. Remove --no-build to build it" 8
        fi
        
        success "Using existing local image: ${IMAGE_NAME}:${IMAGE_TAG}"
        return
    fi

    info "Building Docker image: ${IMAGE_NAME}:${IMAGE_TAG}"
    info "Dockerfile: ${DOCKERFILE_PATH}"
    info "Build context: ${BUILD_CONTEXT}"
    
    # Build arguments
    local build_date git_commit
    build_date=$(date -u +'%Y-%m-%dT%H:%M:%SZ')
    git_commit=$(git rev-parse HEAD 2>/dev/null || echo "unknown")
    
    docker build \
        -t "${IMAGE_NAME}:${IMAGE_TAG}" \
        --build-arg BUILD_DATE="${build_date}" \
        --build-arg VERSION="${IMAGE_TAG}" \
        --build-arg GIT_COMMIT="${git_commit}" \
        -f "${DOCKERFILE_PATH}" \
        "${BUILD_CONTEXT}"
    
    success "Docker image built successfully: ${IMAGE_NAME}:${IMAGE_TAG}"
}

# Tag image for ECR
tag_image_for_ecr() {
    local ecr_repo="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/${ECR_REPOSITORY_NAME}"
    
    info "Tagging image for ECR repository"
    
    # Tag with specific version
    docker tag "${IMAGE_NAME}:${IMAGE_TAG}" "${ecr_repo}:${IMAGE_TAG}"
    debug "Tagged: ${IMAGE_NAME}:${IMAGE_TAG} -> ${ecr_repo}:${IMAGE_TAG}"
    
    # Tag as latest if requested
    if [[ "${PUSH_LATEST}" == "true" ]]; then
        docker tag "${IMAGE_NAME}:${IMAGE_TAG}" "${ecr_repo}:latest"
        debug "Tagged: ${IMAGE_NAME}:${IMAGE_TAG} -> ${ecr_repo}:latest"
    fi
    
    success "Images tagged for ECR"
}

# Push image to ECR
push_image_to_ecr() {
    local ecr_repo="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/${ECR_REPOSITORY_NAME}"
    
    info "Pushing images to ECR repository: ${ecr_repo}"
    
    # Push specific version
    info "Pushing tagged version: ${IMAGE_TAG}"
    docker push "${ecr_repo}:${IMAGE_TAG}"
    success "Pushed: ${ecr_repo}:${IMAGE_TAG}"
    
    # Push latest if requested
    if [[ "${PUSH_LATEST}" == "true" ]]; then
        info "Pushing latest tag"
        docker push "${ecr_repo}:latest"
        success "Pushed: ${ecr_repo}:latest"
    fi
}

# Display deployment summary
display_summary() {
    local ecr_repo="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/${ECR_REPOSITORY_NAME}"
    
    echo
    success "🎉 ECR Push Complete!"
    echo "=========================================================================================="
    info "Repository URI: ${ecr_repo}"
    info "Image Tag: ${IMAGE_TAG}"
    if [[ "${PUSH_LATEST}" == "true" ]]; then
        info "Latest Tag: ${ecr_repo}:latest"
    fi
    info "Region: ${AWS_REGION}"
    echo
    info "Next steps:"
    echo "  • Deploy to ECS/EKS: Use image URI ${ecr_repo}:${IMAGE_TAG}"
    echo "  • Update deployment manifests with the new image URI"
    echo "  • Ensure deployment environment has proper IAM roles for ECR access"
    if [[ "${ECR_REPOSITORY_NAME}" =~ gpu|cuda ]]; then
        echo "  • For GPU workloads: Ensure GPU-enabled instances are available"
    fi
    echo "=========================================================================================="
}

# Main execution function
main() {
    # Initialize script with common setup (disable project root validation for external projects)
    init_script "ECR Image Push" "Build, tag, and push Docker images to Amazon ECR" false
    
    # Parse script-specific arguments first
    parse_script_args "$@"
    
    # Then parse common arguments  
    parse_args "$@"
    
    # Set configuration from environment with defaults
    AWS_REGION="${AWS_REGION:-${AWS_REGION:-$DEFAULT_AWS_REGION}}"
    IMAGE_NAME="${IMAGE_NAME:-${IMAGE_NAME:-$DEFAULT_IMAGE_NAME}}"
    ECR_REPOSITORY_NAME="${ECR_REPOSITORY_NAME:-${ECR_REPOSITORY_NAME:-$DEFAULT_REPOSITORY_NAME}}"
    BUILD_CONTEXT="${BUILD_CONTEXT:-${PROJECT_ROOT}}"
    
    # Validate required tools
    require_commands docker aws git
    require_aws
    
    # Validate required configuration
    require_env AWS_REGION
    if [[ -z "${IMAGE_NAME}" ]]; then
        fatal "IMAGE_NAME is required. Set it in .env or use --image-name" 3
    fi
    if [[ -z "${ECR_REPOSITORY_NAME}" ]]; then
        fatal "ECR_REPOSITORY_NAME is required. Set it in .env or use --repository" 3  
    fi
    
    # Detect/generate values
    detect_image_tag
    detect_dockerfile
    detect_aws_account_id
    
    # Validate build context
    validate_directory "${BUILD_CONTEXT}" "Build context"
    
    info "Starting ECR push process..."
    info "Configuration:"
    info "  AWS Region: ${AWS_REGION}"
    info "  Account ID: ${AWS_ACCOUNT_ID}"
    info "  Repository: ${ECR_REPOSITORY_NAME}"
    info "  Image Name: ${IMAGE_NAME}"
    info "  Image Tag: ${IMAGE_TAG}"
    info "  Push Latest: ${PUSH_LATEST}"
    info "  Skip Build: ${SKIP_BUILD}"
    
    # Execute deployment steps
    ensure_ecr_repository
    authenticate_ecr
    build_docker_image
    tag_image_for_ecr
    push_image_to_ecr
    
    # Show summary
    display_summary
}

# Custom cleanup for ECR push process
custom_cleanup() {
    debug "ECR push cleanup completed"
}

# Execute main function
main "$@"
