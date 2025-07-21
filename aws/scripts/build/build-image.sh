#!/bin/bash

# Exit script on error
set -euo pipefail

# Default values
TAG=""
TARGET="dev"
DOCKERFILE_PATH=""
BUILD_CONTEXT="."
IMAGE_NAME=""
INCLUDE_ENV=false
NON_INTERACTIVE=false
APP_DOMAIN=""
APP_ORGANIZATION=""
ENABLE_SSL=false

# Function to display usage
usage() {
    echo "Usage: $0 --tag <tag> [OPTIONS]"
    echo ""
    echo "Build Docker images with security best practices."
    echo ""
    echo "Options:"
    echo "  --tag <tag>           Image tag (required)"
    echo "  --target <dev|prod>   Build target (default: dev)"
    echo "  --dockerfile <path>   Path to Dockerfile (auto-detected if not provided)"
    echo "  --context <path>      Build context path (default: current directory)"
    echo "  --name <image_name>   Custom image name (default: derived from directory)"
    echo "  --include-env         Include .env file in build context (NOT RECOMMENDED)"
    echo "  --app-domain DOMAIN   Application domain for SSL certificate generation"
    echo "  --app-org ORG         Organization name for certificates"
    echo "  --enable-ssl          Enable SSL certificate generation in the image"
    echo "  --non-interactive     Skip interactive prompts"
    echo "  -h, --help           Show this help message"
    echo ""
    echo "Security Note:"
    echo "  By default, .env files are excluded from Docker builds for security."
    echo "  Use --include-env only if absolutely necessary and ensure no secrets are exposed."
    exit 1
}

# Function to log messages
log() {
    echo -e "[INFO] $1" >&2
}

# Function to log warnings
warn() {
    echo -e "[WARN] $1" >&2
}

# Function to log errors
error() {
    echo -e "[ERROR] $1" >&2
    exit 1
}

# Function to prompt user for confirmation
confirm() {
    local prompt="$1"
    local default="${2:-n}"
    
    if [[ "$NON_INTERACTIVE" == "true" ]]; then
        return 1  # Default to no in non-interactive mode
    fi
    
    while true; do
        if [[ "$default" == "y" ]]; then
            read -p "$prompt [Y/n]: " response
        else
            read -p "$prompt [y/N]: " response
        fi
        
        case "$response" in
            [Yy]|[Yy][Ee][Ss]) return 0 ;;
            [Nn]|[Nn][Oo]|"")
                if [[ "$default" == "y" ]]; then
                    return 0
                else
                    return 1
                fi
                ;;
            *) echo "Please answer yes or no." ;;
        esac
    done
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --tag)
            TAG="$2"
            shift 2
            ;;
        --target)
            TARGET="$2"
            if [[ "$TARGET" != "dev" && "$TARGET" != "prod" && "$TARGET" != "development" && "$TARGET" != "production" ]]; then
                error "Target must be 'dev', 'prod', 'development', or 'production'"
            fi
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
        --name)
            IMAGE_NAME="$2"
            shift 2
            ;;
        --include-env)
            INCLUDE_ENV=true
            shift
            ;;
        --app-domain)
            APP_DOMAIN="$2"
            shift 2
            ;;
        --app-org)
            APP_ORGANIZATION="$2"
            shift 2
            ;;
        --enable-ssl)
            ENABLE_SSL=true
            shift
            ;;
        --non-interactive)
            NON_INTERACTIVE=true
            shift
            ;;
        -h|--help)
            usage
            ;;
        *)
            error "Unknown option: $1"
            ;;
    esac
done

# Validate required parameters
if [[ -z "$TAG" ]]; then
    error "Tag is required. Use --tag <tag>"
fi

# Auto-detect Dockerfile if not provided
if [[ -z "$DOCKERFILE_PATH" ]]; then
    # Look for Dockerfiles in common locations
    POTENTIAL_DOCKERFILES=(
        "Dockerfile"
        ".context/deploy/docker/Dockerfile"
        "docker/Dockerfile"
        "build/Dockerfile"
    )
    
    for dockerfile in "${POTENTIAL_DOCKERFILES[@]}"; do
        if [[ -f "$dockerfile" ]]; then
            DOCKERFILE_PATH="$dockerfile"
            log "Auto-detected Dockerfile at: $dockerfile"
            break
        fi
    done
    
    if [[ -z "$DOCKERFILE_PATH" ]]; then
        error "No Dockerfile found. Please specify with --dockerfile <path>"
    fi
fi

# Validate Dockerfile exists
if [[ ! -f "$DOCKERFILE_PATH" ]]; then
    error "Dockerfile not found at: $DOCKERFILE_PATH"
fi

# Set default image name if not provided
if [[ -z "$IMAGE_NAME" ]]; then
    # Use directory name as default image name (convert to lowercase for Docker compliance)
    IMAGE_NAME="$(basename "$(pwd)" | tr '[:upper:]' '[:lower:]')"
fi

# Build the final image tag
FINAL_TAG="${IMAGE_NAME}:${TAG}"

# Log build information
log "Building Docker image..."
log "  Image: $FINAL_TAG"
log "  Target: $TARGET"
log "  Dockerfile: $DOCKERFILE_PATH"
log "  Context: $BUILD_CONTEXT"

# Prepare build arguments
BUILD_ARGS=()
if [[ -n "$APP_DOMAIN" ]]; then
    BUILD_ARGS+=("--build-arg" "APP_DOMAIN=$APP_DOMAIN")
fi
if [[ -n "$APP_ORGANIZATION" ]]; then
    BUILD_ARGS+=("--build-arg" "APP_ORGANIZATION=$APP_ORGANIZATION")
fi

# Add additional build args for SSL
if [[ "$ENABLE_SSL" == "true" ]]; then
    BUILD_ARGS+=("--build-arg" "ENABLE_SSL=true")
fi

# Add timestamp and version build args
BUILD_ARGS+=("--build-arg" "BUILD_DATE=$(date -u +'%Y-%m-%dT%H:%M:%SZ')")
BUILD_ARGS+=("--build-arg" "VERSION=$TAG")

# Add git commit if available
if git rev-parse HEAD >/dev/null 2>&1; then
    BUILD_ARGS+=("--build-arg" "GIT_COMMIT=$(git rev-parse HEAD)")
fi

log "Build arguments: ${BUILD_ARGS[*]:-none}"

# Build the Docker image
if docker build --target "$TARGET" -t "$FINAL_TAG" -f "$DOCKERFILE_PATH" "${BUILD_ARGS[@]}" "$BUILD_CONTEXT"; then
    log "Successfully built image: $FINAL_TAG"
    
    # Display SSL/DNS information if enabled
    if [[ "$ENABLE_SSL" == "true" ]]; then
        log "SSL certificate generation enabled for domain: ${APP_DOMAIN:-localhost}"
        log "Organization: ${APP_ORGANIZATION:-My Organization}"
    fi
    
    # Output the final image name to stdout for script consumption
    echo "$FINAL_TAG"
else
    error "Failed to build Docker image"
fi
