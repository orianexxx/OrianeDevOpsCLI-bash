#!/bin/bash

# =============================================================================
# EKS Deployment Orchestration Script - Oriane Cloud SDK
# =============================================================================
# Orchestrates modular EKS infrastructure provisioning by coordinating
# single-responsibility scripts for cluster creation, node groups, ALB setup,
# manifest deployment, and verification.
#
# Features:
# - Creates EKS cluster with proper networking
# - Sets up CPU and GPU node groups
# - Configures AWS ALB Controller
# - Deploys Kubernetes manifests
# - Verifies deployment health
# - Supports dry-run mode and image building
# - Configuration from .env file
#
# Usage:
#   ./deploy-eks.sh [options]
#
# Examples:
#   ./deploy-eks.sh                      # Full deployment with new image build
#   ./deploy-eks.sh --dry-run            # Show what would be done
#   ./deploy-eks.sh --no-rebuild         # Use existing image from ECR
#   ./deploy-eks.sh --skip-verification  # Skip final verification
# =============================================================================

set -euo pipefail

# Source common utilities
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UTILS_DIR="$(cd "${SCRIPT_DIR}/../utils" && pwd)"
INFRA_DIR="$(cd "${SCRIPT_DIR}/../infrastructure" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

source "${UTILS_DIR}/common.sh"

# Load environment chain with precedence (.env.k8s → .env.eks → .env)
load_env_chain "$(pwd)/.env.k8s" "$(pwd)/.env.eks" "$(pwd)/.env"

# Parse command line arguments
DRY_RUN=false
NO_REBUILD=false
SKIP_VERIFICATION=false
ECR_IMAGE_URI=""
NON_INTERACTIVE=false
ROOKIE_MODE=false
EXTERNAL_PROJECT_PATH=""
ASK_FOR_HELP=false

show_help() {
    cat << EOF
Usage: $0 [OPTIONS]

Orchestrates EKS deployment using modular infrastructure components.

Options:
    --dry-run             Show what would be done without executing
    --no-rebuild          Skip Docker image rebuild and use existing ECR image
    --skip-verification   Skip final deployment verification
    --image-uri URI       Use specific ECR image URI (overrides build/existing)
    --non-interactive     Skip interactive prompts
    -h, --help           Show this help message

Examples:
    $0                          # Full deployment with new image build
    $0 --dry-run                # Show what would be done without executing
    $0 --no-rebuild             # Deploy using latest existing image from ECR
    $0 --skip-verification      # Skip final verification step
    $0 --image-uri ECR_URI      # Use specific ECR image

Environment:
    Configuration is loaded from .env file in the current directory.
    Required variables: CLUSTER_NAME, EKS_VERSION, AWS_REGION, K8S_NAMESPACE

EOF
}

# Rookie-friendly guidance functions
show_rookie_welcome() {
    if [[ "$NON_INTERACTIVE" == "true" ]]; then
        return
    fi
    
    echo
    info "🚀 Welcome to the Oriane EKS Deployment Wizard!"
    echo "====================================================="
    echo
    echo "This wizard will help you deploy your application to Amazon EKS (Kubernetes)."
    echo "We'll guide you through each step and explain what's happening."
    echo
    echo "📋 What we'll do:"
    echo "   1. 🔍 Detect and validate your project"
    echo "   2. 🐳 Build and push your Docker image to ECR"
    echo "   3. ☁️  Create EKS cluster (if needed)"
    echo "   4. 🚀 Deploy your application to Kubernetes"
    echo "   5. ✅ Verify everything is working"
    echo
    read -p "Press Enter to continue or Ctrl+C to exit..."
}

# Function to detect external projects
detect_external_project() {
    local potential_projects=()
    local current_dir="$(pwd)"
    
    # Check for FastAPI projects in common locations
    local search_paths=(
        "../OrianePipeline-fastapi"
        "../../OrianePipeline-fastapi" 
        "../*/"
        "../../*/"
    )
    
    info "🔍 Looking for your project..."
    
    for search_path in "${search_paths[@]}"; do
        for project_path in $search_path; do
            if [[ -d "$project_path" ]]; then
                # Check if it's a FastAPI project
                if [[ -f "$project_path/Dockerfile" ]] && [[ -d "$project_path/kubernetes" ]]; then
                    potential_projects+=("$project_path")
                fi
            fi
        done
    done
    
    if [[ ${#potential_projects[@]} -eq 0 ]]; then
        warn "No projects detected with Dockerfile and kubernetes/ directory."
        if [[ "$NON_INTERACTIVE" != "true" ]]; then
            echo
            read -p "Enter the path to your project directory: " EXTERNAL_PROJECT_PATH
            if [[ ! -d "$EXTERNAL_PROJECT_PATH" ]]; then
                error "Directory not found: $EXTERNAL_PROJECT_PATH"
            fi
        fi
        return 1
    fi
    
    if [[ ${#potential_projects[@]} -eq 1 ]]; then
        EXTERNAL_PROJECT_PATH="${potential_projects[0]}"
        success "✅ Found project: $EXTERNAL_PROJECT_PATH"
        return 0
    fi
    
    # Multiple projects found, let user choose
    if [[ "$NON_INTERACTIVE" != "true" ]]; then
        echo "🎯 Found multiple projects:"
        for i in "${!potential_projects[@]}"; do
            echo "   $((i+1))) ${potential_projects[i]}"
        done
        echo
        read -p "Select project number (1-${#potential_projects[@]}): " project_choice
        
        if [[ "$project_choice" =~ ^[0-9]+$ ]] && [[ "$project_choice" -ge 1 ]] && [[ "$project_choice" -le "${#potential_projects[@]}" ]]; then
            EXTERNAL_PROJECT_PATH="${potential_projects[$((project_choice-1))]}"
            success "✅ Selected project: $EXTERNAL_PROJECT_PATH"
        else
            error "Invalid selection"
        fi
    fi
}

# Function to validate external project
validate_external_project() {
    if [[ -z "$EXTERNAL_PROJECT_PATH" ]]; then
        return 0  # No external project specified
    fi
    
    local project_path="$(cd "$EXTERNAL_PROJECT_PATH" && pwd)"
    EXTERNAL_PROJECT_PATH="$project_path"
    
    info "🔍 Validating project: $EXTERNAL_PROJECT_PATH"
    
    # Check for required files
    local required_files=(
        "Dockerfile"
        ".env"
        "kubernetes/deployment-cpu.yaml"
    )
    
    local missing_files=()
    for file in "${required_files[@]}"; do
        if [[ ! -f "$EXTERNAL_PROJECT_PATH/$file" ]]; then
            missing_files+=("$file")
        fi
    done
    
    if [[ ${#missing_files[@]} -gt 0 ]]; then
        error "❌ Missing required files in $EXTERNAL_PROJECT_PATH:"
        for file in "${missing_files[@]}"; do
            error "   - $file"
        done
        
        if [[ "$NON_INTERACTIVE" != "true" ]]; then
            echo
            echo "💡 Tips for fixing this:"
            if [[ " ${missing_files[*]} " =~ " Dockerfile " ]]; then
                echo "   • Create a Dockerfile for your application"
            fi
            if [[ " ${missing_files[*]} " =~ " .env " ]]; then
                echo "   • Create a .env file with your configuration"
            fi
            if [[ " ${missing_files[*]} " =~ " kubernetes/ " ]]; then
                echo "   • Create kubernetes/ directory with deployment manifests"
            fi
            echo
            read -p "Press Enter to continue anyway or Ctrl+C to fix these issues first..."
        fi
        return 1
    fi
    
    success "✅ Project validation passed!"
    return 0
}

# Function to show configuration summary
show_deployment_summary() {
    if [[ "$NON_INTERACTIVE" == "true" ]]; then
        return
    fi
    
    echo
    info "📋 Deployment Summary"
    echo "====================="
    
    if [[ -n "$EXTERNAL_PROJECT_PATH" ]]; then
        echo "📁 Project: $EXTERNAL_PROJECT_PATH"
        echo "🐳 Dockerfile: $(basename "$EXTERNAL_PROJECT_PATH")/Dockerfile"
        echo "☸️  Kubernetes: $(basename "$EXTERNAL_PROJECT_PATH")/kubernetes/"
    else
        echo "📁 Project: Current directory"
    fi
    
    echo "🏷️  Image: ${IMAGE_NAME:-oriane-pipeline-api}"
    echo "☁️  Cluster: ${CLUSTER_NAME:-N/A}"
    echo "🌍 Region: ${AWS_REGION:-us-east-1}"
    echo "📦 Namespace: ${K8S_NAMESPACE:-default}"
    
    if [[ -n "$ECR_IMAGE_URI" ]]; then
        echo "📥 Using existing image: $ECR_IMAGE_URI"
    else
        echo "🔨 Will build new Docker image"
    fi
    
    echo
    read -p "Press Enter to proceed with deployment or Ctrl+C to cancel..."
}

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        --no-rebuild)
            NO_REBUILD=true
            shift
            ;;
        --skip-verification)
            SKIP_VERIFICATION=true
            shift
            ;;
        --image-uri)
            ECR_IMAGE_URI="$2"
            shift 2
            ;;
        --non-interactive)
            NON_INTERACTIVE=true
            shift
            ;;
        -h|--help)
            show_help
            exit 0
            ;;
        *)
            warn "Unknown option: $1"
            shift
            ;;
    esac
done

# Safe function to parse .env files
parse_env_file() {
    local env_file="$1"
    if [[ -f "$env_file" ]]; then
        # Parse .env file safely, ignoring comments and handling quoted values
        while IFS='=' read -r key value; do
            # Skip comments and empty lines
            if [[ $key =~ ^[[:space:]]*# ]] || [[ -z "$key" ]]; then
                continue
            fi
            
            # Remove leading/trailing whitespace from key
            key=$(echo "$key" | xargs)
            
            # Remove quotes from value if present
            value=$(echo "$value" | sed 's/^"\|"$//g' | sed "s/^'\|'$//g")
            
            # Export the variable
            export "$key"="$value"
        done < "$env_file"
    fi
}

# Load environment configuration
load_env_config() {
    # Environment variables were already loaded via load_env_chain at script start.
    if [[ "$DRY_RUN" == "true" ]]; then
        if [[ ! -f "$(pwd)/.env" && ! -f "$(pwd)/.env.eks" && ! -f "$(pwd)/.env.k8s" ]]; then
            warn "No environment file (.env.k8s|.env.eks|.env) found. Using sample values for dry-run previews."
        fi
    fi
    return
}
    ENV_FILE="$(pwd)/.env"
    
    if [[ "$DRY_RUN" == "true" ]]; then
        if [[ ! -f "$ENV_FILE" ]]; then
            warn ".env file not found in current directory. Using sample values for dry run."
            return
        fi
    else
        [[ -f "$ENV_FILE" ]] || { error ".env not found in current directory"; }
    fi
    
    parse_env_file "$ENV_FILE"
}

# Build and push Docker image
build_and_push_image() {
    if [[ -n "$ECR_IMAGE_URI" ]]; then
        info "Using provided ECR image URI: $ECR_IMAGE_URI"
        return
    fi
    
    local build_script="${SCRIPT_DIR}/push-ecr.sh"
    local build_args=""
    
    if [[ "$DRY_RUN" == "true" ]]; then
        build_args="--dry-run"
    fi
    
    if [[ "$NO_REBUILD" == "true" ]]; then
        build_args="$build_args --no-rebuild"
    fi
    
    if [[ "$NON_INTERACTIVE" == "true" ]]; then
        build_args="$build_args --non-interactive"
    fi
    
    if [[ -f "$build_script" ]]; then
        info "Building and pushing Docker image..."
        bash "$build_script" $build_args
        
        # Extract ECR image URI from build script output or environment
        if [[ "$DRY_RUN" != "true" && -z "$ECR_IMAGE_URI" ]]; then
            # Try to get the most recent image from ECR if not provided
            local aws_account_id
            aws_account_id=$(aws sts get-caller-identity --query Account --output text)
            local image_name="${IMAGE_NAME:-oriane-pipeline-api}"
            local aws_region="${AWS_REGION:-us-east-1}"
            
            ECR_IMAGE_URI="${aws_account_id}.dkr.ecr.${aws_region}.amazonaws.com/${image_name}:latest"
            info "Using ECR image URI: $ECR_IMAGE_URI"
        fi
    else
        warn "Build script not found: $build_script"
        if [[ "$DRY_RUN" == "true" ]]; then
            # For dry run, create a dummy ECR URI if none provided
            if [[ -z "$ECR_IMAGE_URI" ]]; then
                ECR_IMAGE_URI="123456789012.dkr.ecr.${AWS_REGION:-us-east-1}.amazonaws.com/${IMAGE_NAME:-oriane-pipeline-api}:latest"
                info "[DRY-RUN] Using dummy ECR image URI: $ECR_IMAGE_URI"
            fi
        elif [[ -z "$ECR_IMAGE_URI" ]]; then
            error "No image URI provided and build script not available"
        fi
    fi
}

# Deploy EKS infrastructure
deploy_infrastructure() {
    info "Starting EKS infrastructure deployment..."
    
    local dry_run_flag=""
    if [[ "$DRY_RUN" == "true" ]]; then
        dry_run_flag="--dry-run"
    fi
    
    # Step 1: Create EKS cluster
    info "Step 1: Creating EKS cluster..."
    bash "${INFRA_DIR}/eks-create-cluster.sh" $dry_run_flag
    
    # Step 2: Create node groups
    info "Step 2: Creating node groups..."
    bash "${INFRA_DIR}/eks-create-nodegroups.sh" $dry_run_flag
    
    # Step 3: Setup ALB Controller
    info "Step 3: Setting up ALB Controller..."
    bash "${INFRA_DIR}/eks-setup-alb-controller.sh" $dry_run_flag
    
    success "EKS infrastructure deployment completed!"
}

# Deploy application manifests
deploy_manifests() {
    info "Deploying application manifests..."
    
    local deploy_args=""
    if [[ "$DRY_RUN" == "true" ]]; then
        deploy_args="--dry-run"
    fi
    
    if [[ -n "$ECR_IMAGE_URI" ]]; then
        deploy_args="$deploy_args --image-uri $ECR_IMAGE_URI"
    fi
    
    bash "${INFRA_DIR}/eks-deploy-manifests.sh" $deploy_args
    
    success "Application manifests deployed!"
}

# Verify deployment
verify_deployment() {
    if [[ "$SKIP_VERIFICATION" == "true" ]]; then
        info "Skipping deployment verification (--skip-verification flag set)"
        return
    fi
    
    info "Verifying deployment..."
    
    local verify_args=""
    if [[ "$DRY_RUN" == "true" ]]; then
        verify_args="--dry-run"
    fi
    
    bash "${INFRA_DIR}/eks-verify.sh" $verify_args
    
    success "Deployment verification completed!"
}

# Main deployment orchestration
main() {
    init_script "EKS Deployment Orchestration" "Coordinates modular EKS infrastructure provisioning" "false"
    
    # Show rookie-friendly welcome if in interactive mode
    if [[ "$NON_INTERACTIVE" != "true" ]]; then
        show_rookie_welcome
    fi
    
    # Detect and validate external projects
    if detect_external_project; then
        validate_external_project || true  # Continue even if validation fails
        
        # Change to external project directory for configuration
        if [[ -n "$EXTERNAL_PROJECT_PATH" ]]; then
            info "📂 Working with external project: $(basename "$EXTERNAL_PROJECT_PATH")"
            pushd "$EXTERNAL_PROJECT_PATH" > /dev/null
        fi
    fi
    
    if [[ "$DRY_RUN" == "true" ]]; then
        info "Running in DRY-RUN mode - no actual changes will be made"
    fi
    
    load_env_config
    require_commands kubectl aws eksctl helm
    
    # Show deployment summary for interactive users
    if [[ "$NON_INTERACTIVE" != "true" ]]; then
        show_deployment_summary
    fi
    
    # Check if infrastructure scripts exist
    local required_scripts=(
        "${INFRA_DIR}/eks-create-cluster.sh"
        "${INFRA_DIR}/eks-create-nodegroups.sh"
        "${INFRA_DIR}/eks-setup-alb-controller.sh"
        "${INFRA_DIR}/eks-deploy-manifests.sh"
        "${INFRA_DIR}/eks-verify.sh"
    )
    
    for script in "${required_scripts[@]}"; do
        if [[ ! -f "$script" ]]; then
            error "Required script not found: $script"
        fi
    done
    
    info "Starting EKS deployment orchestration..."
    info "Cluster: ${CLUSTER_NAME:-N/A}"
    info "Region: ${AWS_REGION:-N/A}"
    info "Namespace: ${K8S_NAMESPACE:-N/A}"
    
    # Execute deployment steps
    build_and_push_image
    deploy_infrastructure
    deploy_manifests
    verify_deployment
    
    if [[ "$DRY_RUN" == "true" ]]; then
        success "Dry-run of EKS deployment orchestration completed!"
    else
        success "EKS deployment orchestration completed successfully!"
        info "Your application should be available at: https://${ALB_DOMAIN:-your-domain}"
    fi
}

# Execute main function
main "$@"

