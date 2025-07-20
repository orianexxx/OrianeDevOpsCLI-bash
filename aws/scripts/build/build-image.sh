#!/bin/bash

# Exit script on error
set -euo pipefail

# Default values
TAG=""
TARGET="dev"
DOCKERFILE_PATH=""
BUILD_CONTEXT="."
IMAGE_NAME=""

# Function to display usage
usage() {
    echo "Usage: $0 --tag <tag> [--target <dev|prod>] [--dockerfile <path>] [--context <path>] [--name <image_name>]"
    echo ""
    echo "Options:"
    echo "  --tag <tag>           Image tag (required)"
    echo "  --target <dev|prod>   Build target (default: dev)"
    echo "  --dockerfile <path>   Path to Dockerfile (auto-detected if not provided)"
    echo "  --context <path>      Build context path (default: current directory)"
    echo "  --name <image_name>   Custom image name (default: derived from directory)"
    echo "  -h, --help           Show this help message"
    exit 1
}

# Function to log messages
log() {
    echo -e "[INFO] $1" >&2
}

# Function to log errors
error() {
    echo -e "[ERROR] $1" >&2
    exit 1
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
            if [[ "$TARGET" != "dev" && "$TARGET" != "prod" ]]; then
                error "Target must be 'dev' or 'prod'"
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

# Build the Docker image
if docker build --target "$TARGET" -t "$FINAL_TAG" -f "$DOCKERFILE_PATH" "$BUILD_CONTEXT"; then
    log "Successfully built image: $FINAL_TAG"
    # Output the final image name to stdout for script consumption
    echo "$FINAL_TAG"
else
    error "Failed to build Docker image"
fi
