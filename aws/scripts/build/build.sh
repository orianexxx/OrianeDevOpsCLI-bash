#!/bin/bash

# Exit script on error
set -euo pipefail

# Get the script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Default values
TAG=""
TARGET="dev"
FORCE_TYPE=""
OTHER_ARGS=()

# Function to display usage
usage() {
    echo "Usage: $0 --tag <tag> [--target <dev|prod>] [--type <image|compose>] [additional options]"
    echo ""
    echo "This script automatically detects whether your project uses Dockerfile or docker-compose"
    echo "and calls the appropriate build script, passing through additional options."
    echo ""
    echo "Options:"
    echo "  --tag <tag>           Image tag (required)"
    echo "  --target <dev|prod>   Build target (default: dev)"
    echo "  --type <image|compose> Force build type (auto-detected if not provided)"
    echo "  -h, --help           Show this help message"
    echo ""
    echo "Additional options are passed through to the underlying build script."
    echo "Run './scripts/build/build-image.sh --help' or './scripts/build/build-compose.sh --help'"
    echo "for script-specific options."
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
        --type)
            FORCE_TYPE="$2"
            if [[ "$FORCE_TYPE" != "image" && "$FORCE_TYPE" != "compose" ]]; then
                error "Type must be 'image' or 'compose'"
            fi
            shift 2
            ;;
        -h|--help)
            usage
            ;;
        *)
            # Collect unrecognized arguments to pass through
            OTHER_ARGS+=("$1")
            shift
            ;;
    esac
done

# Validate required parameters
if [[ -z "$TAG" ]]; then
    error "Tag is required. Use --tag <tag>"
fi

# Auto-detect build type if not forced
BUILD_TYPE="$FORCE_TYPE"

if [[ -z "$BUILD_TYPE" ]]; then
    # Check for docker-compose files first
    COMPOSE_FILES=(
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
    
    for compose in "${COMPOSE_FILES[@]}"; do
        if [[ -f "$compose" ]]; then
            BUILD_TYPE="compose"
            log "Auto-detected docker-compose project (found: $compose)"
            break
        fi
    done
    
    # If no compose file found, check for Dockerfiles
    if [[ -z "$BUILD_TYPE" ]]; then
        DOCKERFILES=(
            "Dockerfile"
            ".context/deploy/docker/Dockerfile"
            "docker/Dockerfile"
            "build/Dockerfile"
        )
        
        for dockerfile in "${DOCKERFILES[@]}"; do
            if [[ -f "$dockerfile" ]]; then
                BUILD_TYPE="image"
                log "Auto-detected Dockerfile project (found: $dockerfile)"
                break
            fi
        done
    fi
    
    # If still no build type detected, default to image
    if [[ -z "$BUILD_TYPE" ]]; then
        BUILD_TYPE="image"
        log "No docker-compose or Dockerfile auto-detected, defaulting to image build"
    fi
fi

# Call the appropriate build script
if [[ "$BUILD_TYPE" == "compose" ]]; then
    log "Using docker-compose build approach"
    exec "$SCRIPT_DIR/build-compose.sh" --tag "$TAG" --target "$TARGET" "${OTHER_ARGS[@]}"
else
    log "Using Dockerfile build approach"
    exec "$SCRIPT_DIR/build-image.sh" --tag "$TAG" --target "$TARGET" "${OTHER_ARGS[@]}"
fi
