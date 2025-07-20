# Oriane DevOps CLI

**Production-grade DevOps Command Line Interface for Multi-Cloud Operations**

Oriane DevOps CLI is a comprehensive, menu-driven command-line interface designed to streamline the building, deployment, and management of containerized applications across multiple cloud providers. Built with automation and reproducibility in mind.

## Features

### 🚀 **AWS Operations**
- **SSL Certificate Management**: 
  - Self-signed certificates for development environments
  - AWS Certificate Manager (ACM) integration for production
  - Automatic DNS validation and certificate provisioning
- **Route 53 DNS Integration**:
  - Automated hosted zone creation and management
  - DNS record creation for applications
  - SSL certificate validation record management
- **Nginx Integration**:
  - Production-ready nginx configuration with SSL termination
  - Security headers and rate limiting
  - Reverse proxy setup for containerized applications
- **Docker Image Building**: Multi-stage builds with dev/prod targets and SSL support
- **ECR Integration**: Seamless push and management of Docker images
- **EKS Deployment**: Complete Kubernetes deployment with CPU/GPU node support
- **App Runner**: One-click serverless container deployment
- **Kubernetes Config Generation**: Complete production-grade manifest suite:
  - Deployments with RBAC and security contexts
  - Services (LoadBalancer) and Ingress (ALB with SSL/TLS)
  - ConfigMaps and Secrets management
  - HorizontalPodAutoscaler for auto-scaling
  - Namespace isolation
- **Infrastructure Management**: Modular EKS cluster creation and management
- **Resource Cleanup**: Complete lifecycle management and cleanup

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
oriane-devops-cli aws              # Launch AWS CLI menu
oriane-aws-cli                     # Direct AWS CLI access

# SSL Certificate and DNS management
oriane-aws-cli setup-ssl-dns       # Interactive SSL/DNS setup
oriane-aws-cli setup-ssl-dns --domain api.example.com --env prod --use-acm
oriane-aws-cli setup-ssl-dns --generate-self-signed --domain localhost

# Build and deploy workflow with SSL support
oriane-aws-cli build-image --enable-ssl --app-domain api.example.com
oriane-aws-cli push-ecr            # Push to Amazon ECR
oriane-aws-cli deploy-eks          # Deploy to EKS

# Generate complete Kubernetes manifests with SSL/DNS integration
oriane-aws-cli generate-k8s-config --build-push --deploy  # Full workflow

# Non-interactive automation
oriane-aws-cli --non-interactive setup-ssl-dns --domain api.example.com --use-acm
oriane-aws-cli --non-interactive push-ecr --tag v1.0.0
oriane-aws-cli --non-interactive deploy-eks --no-rebuild
```

## Directory Structure

```
OrianeDevOpsCLI-bash/
├── installer.sh              # Legacy installer (.sh version)
├── install-global.sh         # Global installer (no .sh extension)
├── oriane-devops-cli.sh      # Main CLI with cloud selection (.sh version)
├── oriane-devops-cli         # Main CLI with cloud selection (no extension)
├── aws/                      # AWS operations
│   ├── oriane-aws-cli.sh     # AWS-specific CLI (.sh version)
│   ├── oriane-aws-cli        # AWS-specific CLI (no extension)
│   ├── installer.sh          # AWS-only installer
│   ├── scripts/
│   │   ├── build/            # Docker build scripts
│   │   ├── deploy/           # Deployment scripts
│   │   │   ├── setup-ssl-dns.sh    # SSL certificate and DNS management
│   │   │   ├── deploy-eks.sh       # EKS orchestration
│   │   │   ├── generate-k8s-config.sh  # K8s manifest generator
│   │   │   └── push-ecr.sh         # ECR push automation
│   │   ├── infrastructure/   # EKS infrastructure scripts
│   │   └── utils/           # Common utilities
├── .context/                 # Additional resources
│   ├── certs/               # Certificate generation tools
│   │   ├── oriane-cert.sh   # SSL certificate generator
│   │   └── *.conf           # Certificate configurations
│   └── deploy/
│       └── nginx/           # Nginx configurations
│           └── nginx.conf   # Production-ready nginx config
│   └── README.md             # AWS documentation
├── gcp/                      # GCP operations (Coming Soon)
│   ├── oriane-gcp-cli.sh     # GCP-specific CLI
│   ├── scripts/              # GCP operation scripts  
│   └── README.md             # GCP documentation
└── README.md                 # This file
```

## Configuration

All operations use `.env` files for configuration. The CLI safely parses `.env` files with support for quoted values and spaces:

```bash
# Project Configuration
PROJECT_NAME="My Application Name"  # Supports spaces with quotes
PROJECT_VERSION=1.0.0
DEBUG=false

# SSL/DNS Configuration
APP_DOMAIN=api.example.com           # Your application domain
APP_ORGANIZATION="My Organization"    # Organization for certificates
ALB_CERTIFICATE_ARN=arn:aws:acm:...  # ACM certificate ARN (auto-populated)

# AWS Configuration
AWS_REGION=us-east-1
AWS_ACCOUNT_ID=123456789012
AWS_PROFILE=default
IMAGE_NAME=my-app

# EKS Deployment Configuration
CLUSTER_NAME=my-app-eks-cluster
EKS_VERSION=1.28
K8S_NAMESPACE=my-app-namespace

# Application Configuration
API_PORT=8000
HOST=0.0.0.0
```

## Generated Kubernetes Manifests

The `generate-k8s-config` command creates a complete production-ready Kubernetes deployment:

```bash
kubernetes/
├── namespace.yaml        # Namespace definition
├── deployment-cpu.yaml   # API deployment with security & RBAC
├── service.yaml         # LoadBalancer service
├── configmap.yaml       # Non-sensitive configuration
├── secret.yaml          # Sensitive data template
├── ingress.yaml         # ALB ingress with SSL/TLS
└── hpa.yaml            # Horizontal Pod Autoscaler
```

### Security Features
- **RBAC**: Service accounts, cluster roles, and role bindings
- **Security Contexts**: Non-root user, read-only filesystem
- **Resource Limits**: CPU and memory constraints
- **Health Checks**: Liveness and readiness probes
- **SSL/TLS**: HTTPS termination at load balancer

## Author

**Alex Colls**

---

*Built with the philosophy: "Less that works is more than a lot that doesn't work"*
