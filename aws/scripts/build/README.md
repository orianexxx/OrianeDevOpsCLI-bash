# Build Scripts

This directory contains modular build scripts for Docker projects that support both Dockerfile and docker-compose based builds.

## Scripts

### `build.sh` - Main Build Script (Recommended)
Auto-detects your project type and calls the appropriate build script.

**Usage:**
```bash
# Basic usage (auto-detects project type)
./scripts/build/build.sh --tag v1.0.0

# With production target
./scripts/build/build.sh --tag v1.0.0 --target prod

# Force specific build type
./scripts/build/build.sh --tag v1.0.0 --type compose
```

### `build-image.sh` - Dockerfile Projects
For projects using standalone Dockerfiles.

**Usage:**
```bash
# Basic usage (auto-detects Dockerfile location)
./scripts/build/build-image.sh --tag v1.0.0

# With custom Dockerfile path
./scripts/build/build-image.sh --tag v1.0.0 --dockerfile .context/deploy/docker/Dockerfile

# With production target
./scripts/build/build-image.sh --tag v1.0.0 --target prod

# With custom image name and build context
./scripts/build/build-image.sh --tag v1.0.0 --name my-app --context ./src
```

### `build-compose.sh` - Docker Compose Projects
For projects using docker-compose files.

**Usage:**
```bash
# Basic usage (auto-detects compose file and service)
./scripts/build/build-compose.sh --tag v1.0.0

# With custom compose file and service
./scripts/build/build-compose.sh --tag v1.0.0 --compose docker-compose.dev.yml --service api

# With production target
./scripts/build/build-compose.sh --tag v1.0.0 --target prod
```

## Options

### Common Options
- `--tag <tag>`: Image tag (required)
- `--target <dev|prod>`: Build target, defaults to `dev`
- `-h, --help`: Show help message

### build-image.sh Specific Options
- `--dockerfile <path>`: Path to Dockerfile (auto-detected if not provided)
- `--context <path>`: Build context path (default: current directory)
- `--name <image_name>`: Custom image name (default: derived from directory name)

### build-compose.sh Specific Options
- `--compose <path>`: Path to docker-compose file (auto-detected if not provided)
- `--service <service_name>`: Service name to build (auto-detected if not provided)
- `--name <image_name>`: Custom image name (default: derived from service name)

### build.sh Specific Options
- `--type <image|compose>`: Force build type (auto-detected if not provided)

## Auto-Detection

### Project Type Detection
The main `build.sh` script automatically detects your project type by looking for:

1. **Docker Compose files** (checked first):
   - `docker-compose.yml`, `docker-compose.yaml`
   - `docker-compose.{target}.yml`, `docker-compose.{target}.yaml`
   - `compose.yml`, `compose.yaml`
   - `.context/docker-compose.yml`, `.context/docker-compose.yaml`
   - `docker/docker-compose.yml`, `docker/docker-compose.yaml`

2. **Dockerfiles** (if no compose files found):
   - `Dockerfile`
   - `.context/deploy/docker/Dockerfile`
   - `docker/Dockerfile`
   - `build/Dockerfile`

### Dockerfile Detection
The `build-image.sh` script looks for Dockerfiles in these locations:
- `Dockerfile` (current directory)
- `.context/deploy/docker/Dockerfile`
- `docker/Dockerfile`
- `build/Dockerfile`

### Service Detection
The `build-compose.sh` script automatically detects the first service in your compose file using:
1. `yq` tool (if available)
2. Fallback parsing with `grep` and `awk`

## Output

All scripts output the final built image name to stdout for use in other scripts:

```bash
# Capture the built image name
IMAGE_NAME=$(./scripts/build/build.sh --tag v1.0.0)
echo "Built image: $IMAGE_NAME"
```

## Examples

### Current Project (Dockerfile-based)
```bash
# Build development image
./scripts/build/build.sh --tag dev

# Build production image
./scripts/build/build.sh --tag v1.0.0 --target prod

# Force use of specific Dockerfile
./scripts/build/build-image.sh --tag v1.0.0 --dockerfile .context/deploy/docker/Dockerfile
```

### Docker Compose Project
```bash
# Build with auto-detection
./scripts/build/build.sh --tag v1.0.0

# Build specific service
./scripts/build/build-compose.sh --tag v1.0.0 --service web --target prod
```
