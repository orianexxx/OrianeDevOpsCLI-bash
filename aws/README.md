# Oriane AWS CLI

**Interactive DevOps Tool for AWS Containerized Application Management**

The Oriane AWS CLI is a comprehensive, menu-driven command-line interface designed to streamline the building, deployment, and management of containerized applications on Amazon Web Services (AWS). This tool provides both interactive and non-interactive modes for seamless integration into development workflows and CI/CD pipelines.

## Overview

Oriane AWS CLI is an interactive DevOps tool that simplifies the entire lifecycle of containerized applications on AWS infrastructure. It provides a unified interface for Docker image building, Amazon Elastic Container Registry (ECR) management, AWS App Runner deployments, Amazon Elastic Kubernetes Service (EKS) orchestration, and comprehensive resource management.

The tool is built with automation and reproducibility in mind, supporting both manual operations through an intuitive menu system and automated deployments through command-line parameters. All configurations are managed through `.env` files for consistency and security.

## Features

### Core Capabilities

- **🐳 Docker Image Building**: Automated Docker image building with multi-stage support (dev/prod targets)
- **📦 ECR Integration**: Seamless push and management of Docker images in Amazon ECR
- **🚀 App Runner Deployment**: One-click deployment to AWS App Runner with auto-scaling configuration
- **☸️ EKS Deployment**: Comprehensive Kubernetes deployment and management on Amazon EKS
- **🔧 Resource Management**: Centralized AWS resource lifecycle management and cleanup
- **⚙️ Configuration Management**: Environment-based configuration with `.env` file support
- **🎛️ Interactive Menu**: User-friendly menu system with multiple UI fallbacks (fzf, whiptail, text)
- **🤖 Non-Interactive Mode**: CLI-driven operations for automation and CI/CD integration
- **📊 Comprehensive Logging**: Detailed logging with debug modes and colored output
- **✅ Pre-flight Checks**: Automatic validation of dependencies and AWS credentials

### Advanced Features

- **Multi-Environment Support**: Separate configurations for development, staging, and production
- **Auto-Detection**: Intelligent detection of Dockerfiles, AWS account IDs, and image tags
- **Git Integration**: Automatic image tagging based on git commits and tags
- **Health Monitoring**: Automatic service health checks and deployment verification
- **Error Handling**: Robust error handling with meaningful error messages and recovery suggestions
- **Security**: Secure credential management and AWS profile support

## Installation

### Prerequisites

Before using Oriane AWS CLI, ensure you have the following dependencies installed:

- bash (4.0+)
- git
- docker
- aws-cli (v2 recommended)
- fzf (for interactive menu)
- whiptail (fallback menu system)

### Setup Instructions

1. **Clone the Repository**:
   ```bash
   git clone <repository-url>
   cd OrianeDevOpsCLI-bash
   ```

2. **Run the Installer**:
   ```bash
   sudo bash aws/installer.sh
   ```

3. **Verify Installation**:
   ```bash
   oriane-aws-cli --help
   ```

### Alternative Manual Setup (Development)

For development or local testing, you can run the CLI directly:

```bash
chmod +x aws/oriane-aws-cli.sh
./aws/oriane-aws-cli.sh --help
```

### AWS Configuration

Ensure your AWS CLI is properly configured:

```bash
aws configure
aws configure --profile myprofile
export AWS_PROFILE=myprofile
aws sts get-caller-identity
```

## Configuration

### Environment Configuration (.env)

Oriane AWS CLI uses `.env` files for configuration management. Create or modify the `.env` file in the project root:

```bash
# .env - Main Configuration File

# Project Configuration
PROJECT_NAME=OrianeDevOpsCLI-bash
PROJECT_VERSION=1.0.0

# AWS Configuration
AWS_REGION=us-east-1
AWS_PROFILE=default
AWS_ACCOUNT_ID=123456789012

# Docker Configuration
IMAGE_NAME=oriane-search-api-v1
DOCKERFILE_PATH=./Dockerfile
BUILD_CONTEXT=.

# ECR Configuration
ECR_REPOSITORY_NAME=oriane-search-api-v1

# App Runner Configuration
APP_RUNNER_SERVICE_NAME=oriane-search-service
APP_RUNNER_CPU=1
APP_RUNNER_MEMORY=2048
APP_RUNNER_PORT=8080

# EKS Configuration
EKS_CLUSTER_NAME=oriane-cluster
EKS_NAMESPACE=default

# Debug and Control Configuration
DEBUG=false
FORCE=false
YES=false
```

### Required Environment Variables

| Variable | Description | Example | Required |
|----------|-------------|---------|----------|
| `AWS_REGION` | AWS region for deployments | `us-east-1` | Yes |
| `AWS_PROFILE` | AWS CLI profile to use | `default` | No |
| `IMAGE_NAME` | Docker image name | `my-app` | Yes |
| `ECR_REPOSITORY_NAME` | ECR repository name | `my-app-repo` | Yes* |
| `APP_RUNNER_SERVICE_NAME` | App Runner service name | `my-service` | Yes* |

*Required for specific operations

### Optional Environment Variables

| Variable | Description | Default | Usage |
|----------|-------------|---------|-------|
| `DEBUG` | Enable debug logging | `false` | Development |
| `FORCE` | Skip confirmation prompts | `false` | Automation |
| `YES` | Auto-confirm all prompts | `false` | Automation |
| `PROJECT_VERSION` | Project version for tagging | `1.0.0` | Image tagging |
| `DOCKERFILE_PATH` | Custom Dockerfile path | Auto-detected | Custom builds |
| `BUILD_CONTEXT` | Docker build context | `.` | Custom builds |

## Usage

### Interactive Mode (Default)

Launch the interactive menu system:

```bash
oriane-aws-cli
DEBUG=true oriane-aws-cli
```

The interactive mode presents a menu with the following options:
1. **Build Image**
2. **Push to ECR**
3. **Deploy to App Runner**
4. **Deploy to EKS**
5. **Destroy Resources**
6. **Exit**

### Non-Interactive Mode

Execute specific operations directly:

```bash
oriane-aws-cli build-image
oriane-aws-cli --non-interactive build-image
oriane-aws-cli push-ecr --tag v2.0.0
oriane-aws-cli deploy-apprunner --cpu 2 --memory 4096
oriane-aws-cli deploy-eks --namespace production
oriane-aws-cli destroy-resources --force
```

### Command-Line Options

| Option | Description |
|--------|-------------|
| `--non-interactive` | Run without menu |
| `--force, -f` | Skip confirmation prompts |
| `--yes, -y` | Auto-confirm all prompts |
| `--debug, -d` | Enable debug logging |
| `--help, -h` | Show help information |

## Operations

### Build Image

Build Docker images with:

```bash
oriane-aws-cli build-image
oriane-aws-cli build-image --tag v1.2.0 --target prod
```

### Push to ECR

Push Docker images:

```bash
oriane-aws-cli push-ecr
oriane-aws-cli push-ecr --tag v2.0.0
```

### Deploy to App Runner

Deploy applications:

```bash
oriane-aws-cli deploy-apprunner
oriane-aws-cli deploy-apprunner --service-name my-service
```

### Deploy to EKS

Deploy to Kubernetes:

```bash
oriane-aws-cli deploy-eks
oriane-aws-cli deploy-eks --namespace production
```

### Destroy Resources

Clean up resources:

```bash
oriane-aws-cli destroy-resources
oriane-aws-cli destroy-resources --force
```

## Troubleshooting

### Common Issues

1. **AWS Authentication Errors**
   - Check AWS configuration:
     ```bash
     aws configure list
     aws sts get-caller-identity
     ```

2. **Docker Build Failures**
   - Specify a custom Dockerfile:
     ```bash
     oriane-aws-cli build-image --dockerfile ./path/to/Dockerfile
     ```

3. **ECR Push Failures**
   - Login to ECR:
     ```bash
     aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin 123456789012.dkr.ecr.us-east-1.amazonaws.com
     ```

## Author

**Author**: Alex Colls

**License**: MIT License

**Version**: 1.0.0

For issues, feature requests, or contributions, please refer to the project repository.
