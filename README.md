# Oriane DevOps CLI

**Production-grade DevOps Command Line Interface for Multi-Cloud Operations**

Oriane DevOps CLI is a comprehensive, menu-driven command-line interface designed to streamline the building, deployment, and management of containerized applications across multiple cloud providers. Built with automation and reproducibility in mind.

## Features

### 🚀 **AWS Operations**
- **Docker Image Building**: Multi-stage builds with dev/prod targets
- **ECR Integration**: Seamless push and management of Docker images
- **EKS Deployment**: Kubernetes deployment with CPU/GPU node support
- **App Runner**: One-click serverless container deployment
- **Kubernetes Config Generation**: Production-grade manifest templates
- **Resource Management**: Complete lifecycle management and cleanup

### 🧠 **GCP Operations** (Coming Soon)
- **AI Model Training**: Specialized workflows for Oriane AI models
- **Google Kubernetes Engine**: Advanced ML workload orchestration
- **Cloud Run**: Serverless container deployment
- **Vertex AI**: Machine learning pipeline integration

## Quick Start

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd OrianeDevOpsCLI-bash

# Install globally (enables calling 'oriane-devops-cli' from anywhere)
bash install-global.sh

# Alternative: Use existing installer for .sh version
sudo bash installer.sh

# Start using the CLI (no .sh extension needed!)
oriane-devops-cli
```

### Usage Examples

```bash
# Interactive mode with cloud selection
oriane-devops-cli

# Direct AWS operations
oriane-devops-cli aws
oriane-devops-cli aws build-image
oriane-devops-cli aws deploy-eks

# Generate Kubernetes manifests
oriane-devops-cli aws generate-k8s-config

# Non-interactive automation
oriane-devops-cli aws --non-interactive push-ecr --tag v1.0.0
```

## Directory Structure

```
OrianeDevOpsCLI-bash/
├── installer.sh              # Legacy installer (.sh version)
├── install-global.sh         # Global installer (no .sh extension)
├── oriane-devops-cli.sh      # Main CLI with cloud selection (.sh version)
├── oriane-devops-cli         # Main CLI with cloud selection (no extension)
├── aws/                      # AWS operations
│   ├── oriane-aws-cli.sh     # AWS-specific CLI
│   ├── installer.sh          # AWS-only installer
│   ├── scripts/              # AWS operation scripts
│   └── README.md             # AWS documentation
├── gcp/                      # GCP operations (Coming Soon)
│   ├── oriane-gcp-cli.sh     # GCP-specific CLI
│   ├── scripts/              # GCP operation scripts  
│   └── README.md             # GCP documentation
└── README.md                 # This file
```

## Configuration

All operations use `.env` files for configuration:

```bash
# Project Configuration
PROJECT_NAME=my-app
PROJECT_VERSION=1.0.0

# AWS Configuration
AWS_REGION=us-east-1
AWS_PROFILE=default
IMAGE_NAME=my-app

# Debug Configuration
DEBUG=false
```

## Author

**Alex Colls**

---

*Built with the philosophy: "Less that works is more than a lot that doesn't work"*
