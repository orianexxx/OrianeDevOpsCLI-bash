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
- **☸️ EKS Deployment**: Complete Kubernetes deployment and management on Amazon EKS
- **📋 Kubernetes Config Generation**: Production-grade manifest generation with 7 essential files:
  - Deployment with RBAC and security contexts
  - Service (LoadBalancer) and Ingress (ALB with SSL/TLS)
  - ConfigMap and Secret management
  - HorizontalPodAutoscaler for auto-scaling
  - Namespace definition
- **🔧 Resource Management**: Centralized AWS resource lifecycle management and cleanup
- **⚙️ Configuration Management**: Safe `.env` file parsing with support for quoted values and spaces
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

2. **Install Globally** (Recommended - installs both main and AWS CLI):
   ```bash
   bash install-global.sh
   ```

   **Or Install AWS CLI Only**:
   ```bash
   sudo bash aws/installer.sh
   ```

3. **Verify Installation**:
   ```bash
   oriane-devops-cli --help  # Main CLI
   oriane-aws-cli --help     # AWS CLI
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

# Project Configuration (supports spaces with quotes)
PROJECT_NAME="Oriane DevOps CLI"  # Supports spaces and special chars
PROJECT_DESCRIPTION="A modern DevOps CLI for AWS"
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

# SSL/DNS Configuration (NEW)
APP_DOMAIN=api.example.com           # Your application domain
APP_ORGANIZATION="My Organization"    # Organization for certificates
ALB_CERTIFICATE_ARN=arn:aws:acm:...  # ACM certificate ARN (auto-populated)

# EKS Configuration
CLUSTER_NAME=oriane-eks-cluster
EKS_VERSION=1.28
K8S_NAMESPACE=my-app-namespace
EKS_CLUSTER_NAME=oriane-cluster  # Legacy support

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
1. **Setup SSL & DNS** (NEW - SSL certificates and Route 53 DNS management)
2. **Build Image**
3. **Push to ECR**
4. **Deploy to App Runner**
5. **Deploy to EKS**
6. **Generate Kubernetes Config** (Creates 7 production-ready manifests with SSL/TLS)
7. **Destroy Resources**
8. **Exit**

### Non-Interactive Mode

Execute specific operations directly:

```bash
# NEW: SSL Certificate and DNS management
oriane-aws-cli setup-ssl-dns                                    # Interactive setup
oriane-aws-cli setup-ssl-dns --domain api.example.com --env prod --use-acm
oriane-aws-cli setup-ssl-dns --generate-self-signed --domain localhost

# Core operations with SSL support
oriane-aws-cli build-image --enable-ssl --app-domain api.example.com
oriane-aws-cli push-ecr --tag v2.0.0
oriane-aws-cli deploy-apprunner --cpu 2 --memory 4096
oriane-aws-cli deploy-eks --namespace production

# Generate complete Kubernetes manifests with SSL/TLS
oriane-aws-cli generate-k8s-config --build-push --deploy       # Full workflow
oriane-aws-cli generate-k8s-config --app-name my-api --namespace my-app

# Non-interactive mode
oriane-aws-cli --non-interactive setup-ssl-dns --domain api.example.com --use-acm
oriane-aws-cli --non-interactive build-image
oriane-aws-cli --non-interactive generate-k8s-config

# Resource cleanup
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

### Setup SSL & DNS

Manage SSL certificates and DNS configuration:

```bash
# Interactive SSL/DNS setup
oriane-aws-cli setup-ssl-dns

# Production setup with ACM
oriane-aws-cli setup-ssl-dns --domain api.example.com --env prod --use-acm

# Development setup with self-signed certificates
oriane-aws-cli setup-ssl-dns --generate-self-signed --domain localhost

# Create Route 53 hosted zone and configure DNS
oriane-aws-cli setup-ssl-dns --domain api.example.com --create-route53

# Non-interactive mode
oriane-aws-cli setup-ssl-dns --domain api.example.com --use-acm --non-interactive
```

**Features:**
- Self-signed certificate generation for development
- AWS Certificate Manager (ACM) integration for production
- Route 53 hosted zone creation and management
- Automatic DNS validation record creation
- Environment-aware certificate selection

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

### Generate Kubernetes Config

Generate complete production-ready Kubernetes manifests:

```bash
oriane-aws-cli generate-k8s-config                    # Interactive mode
oriane-aws-cli generate-k8s-config --non-interactive  # Use auto-detected values
oriane-aws-cli generate-k8s-config --app-name my-api --namespace production
```

**Generated Files:**
- `kubernetes/deployment-cpu.yaml` - API deployment with RBAC and security
- `kubernetes/service.yaml` - LoadBalancer service configuration
- `kubernetes/configmap.yaml` - Non-sensitive configuration data
- `kubernetes/secret.yaml` - Sensitive data template (customize before deploy)
- `kubernetes/ingress.yaml` - ALB ingress with SSL/TLS support
- `kubernetes/hpa.yaml` - Horizontal Pod Autoscaler
- `kubernetes/namespace.yaml` - Namespace definition

### Deploy to EKS

Deploy to Kubernetes:

```bash
oriane-aws-cli deploy-eks
oriane-aws-cli deploy-eks --namespace production
oriane-aws-cli deploy-eks --dry-run  # Preview what will be deployed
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
