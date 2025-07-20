#!/bin/bash

# Exit script on error
set -euo pipefail

# Default values
TAG=""
TARGET="dev"
COMPOSE_FILE=""
SERVICE_NAME=""
IMAGE_NAME=""

# Function to display usage
usage() {
    echo "Usage: $0 --tag <tag> [--target <dev|prod>] [--compose <path>] [--service <service_name>] [--name <image_name>]"
    echo ""
    echo "Options:"
    echo "  --tag <tag>             Image tag (required)"
    echo "  --target <dev|prod>     Build target (default: dev)"
    echo "  --compose <path>        Path to docker-compose file (auto-detected if not provided)"
    echo "  --service <service>     Service name to build (auto-detected if not provided)"
    echo "  --name <image_name>     Custom image name (default: derived from compose service)"
    echo "  -h, --help             Show this help message"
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
        --compose)
            COMPOSE_FILE="$2"
            shift 2
            ;;
        --service)
            SERVICE_NAME="$2"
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

# Auto-detect docker-compose file if not provided
if [[ -z "$COMPOSE_FILE" ]]; then
    # Look for docker-compose files in common locations and naming patterns
    POTENTIAL_COMPOSE_FILES=(
        "docker-compose.yml"
        "docker-compose.yaml"
        "docker-compose.${TARGET}.yml"
        "docker-compose.${TARGET}.yaml"
        "compose.yml"
        "compose.yaml"
        ".context/docker-compose.yml"
        ".context/docker-compose.yaml"
        "docker/docker-compose.yml"
        "docker/docker-compose.yaml"
    )
    
    for compose in "${POTENTIAL_COMPOSE_FILES[@]}"; do
        if [[ -f "$compose" ]]; then
            COMPOSE_FILE="$compose"
            log "Auto-detected docker-compose file at: $compose"
            break
        fi
    done
    
    if [[ -z "$COMPOSE_FILE" ]]; then
        error "No docker-compose file found. Please specify with --compose <path>"
    fi
fi

# Validate docker-compose file exists
if [[ ! -f "$COMPOSE_FILE" ]]; then
    error "Docker-compose file not found at: $COMPOSE_FILE"
fi

# Auto-detect service name if not provided
if [[ -z "$SERVICE_NAME" ]]; then
    # Extract first service name from docker-compose file
    if command -v yq >/dev/null 2>&1; then
        SERVICE_NAME=$(yq eval '.services | keys | .[0]' "$COMPOSE_FILE" 2>/dev/null || true)
    fi
    
    # Fallback to parsing with grep/awk if yq is not available
    if [[ -z "$SERVICE_NAME" ]]; then
        SERVICE_NAME=$(grep -A 1000 '^services:' "$COMPOSE_FILE" | grep -E '^  [a-zA-Z0-9_-]+:' | head -1 | awk '{print $1}' | sed 's/:$//' | sed 's/^  //' || true)
    fi
    
    if [[ -n "$SERVICE_NAME" ]]; then
        log "Auto-detected service name: $SERVICE_NAME"
    else
        error "Could not auto-detect service name. Please specify with --service <service_name>"
    fi
fi

# Set image name based on service if not provided
if [[ -z "$IMAGE_NAME" ]]; then
    # Convert to lowercase for Docker compliance
    IMAGE_NAME="$(echo "$SERVICE_NAME" | tr '[:upper:]' '[:lower:]')"
fi

# Build the final image tag
FINAL_TAG="${IMAGE_NAME}:${TAG}"

# Log build information
log "Building Docker Compose service..."
log "  Service: $SERVICE_NAME"
log "  Image: $FINAL_TAG"
log "  Target: $TARGET"
log "  Compose file: $COMPOSE_FILE"

# Set build args for target
BUILD_ARGS=""
if [[ "$TARGET" == "prod" ]]; then
    BUILD_ARGS="--build-arg BUILD_TARGET=production"
elif [[ "$TARGET" == "dev" ]]; then
    BUILD_ARGS="--build-arg BUILD_TARGET=development"
fi

# Build the Docker Compose service
DOCKER_COMPOSE_CMD="docker-compose"
if command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1; then
    DOCKER_COMPOSE_CMD="docker compose"
fi

# Build command with proper tagging
if [[ -n "$BUILD_ARGS" ]]; then
    BUILD_CMD="$DOCKER_COMPOSE_CMD -f \"$COMPOSE_FILE\" build $BUILD_ARGS \"$SERVICE_NAME\""
else
    BUILD_CMD="$DOCKER_COMPOSE_CMD -f \"$COMPOSE_FILE\" build \"$SERVICE_NAME\""
fi

if eval "$BUILD_CMD"; then
    # Tag the built image with our desired tag
    # First, get the image ID of the built service
    BUILT_IMAGE=$(eval "$DOCKER_COMPOSE_CMD -f \"$COMPOSE_FILE\" images -q \"$SERVICE_NAME\"" | head -1)
    
    if [[ -n "$BUILT_IMAGE" ]]; then
        docker tag "$BUILT_IMAGE" "$FINAL_TAG"
        log "Successfully built and tagged image: $FINAL_TAG"
        # Output the final image name to stdout for script consumption
        echo "$FINAL_TAG"
    else
        # Fallback: use service name from compose as image name
        COMPOSE_IMAGE_NAME=$(eval "$DOCKER_COMPOSE_CMD -f \"$COMPOSE_FILE\" config" | grep -A 5 "services:" | grep -A 3 "$SERVICE_NAME:" | grep "image:" | awk '{print $2}' | head -1 || echo "${SERVICE_NAME}:latest")
        docker tag "$COMPOSE_IMAGE_NAME" "$FINAL_TAG"
        log "Successfully built and tagged image: $FINAL_TAG"
        echo "$FINAL_TAG"
    fi
else
    error "Failed to build Docker Compose service: $SERVICE_NAME"
fi
