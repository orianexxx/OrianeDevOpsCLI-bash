# EKS Infrastructure Scripts

This directory contains modular, single-responsibility scripts for EKS infrastructure provisioning. These scripts have been extracted from the large `deploy_to_eks.sh` to provide better maintainability, testability, and reusability.

## Architecture

The infrastructure deployment is orchestrated by `scripts/deploy/deploy-eks.sh` which coordinates the following components:

```
deploy-eks.sh (orchestrator)
├── build_and_push_image()
├── deploy_infrastructure()
│   ├── eks-create-cluster.sh
│   ├── eks-create-nodegroups.sh
│   └── eks-setup-alb-controller.sh
├── deploy_manifests()
│   └── eks-deploy-manifests.sh
└── verify_deployment()
    └── eks-verify.sh
```

## Scripts Overview

### 1. `eks-create-cluster.sh`
**Purpose**: Creates EKS cluster with proper networking configuration.

**Features**:
- Creates EKS cluster if it doesn't exist
- Uses existing VPC to avoid limits
- Configurable cluster version and region
- Dry-run mode support

**Usage**:
```bash
./eks-create-cluster.sh [--dry-run]
```

**Required Environment Variables**:
- `CLUSTER_NAME`: Name of the EKS cluster
- `EKS_VERSION`: Kubernetes version (e.g., "1.33")
- `AWS_REGION`: AWS region

### 2. `eks-create-nodegroups.sh`
**Purpose**: Creates CPU and GPU node groups for the EKS cluster.

**Features**:
- Creates separate CPU and GPU node groups
- Configurable instance types and scaling parameters
- Automatic GPU AMI selection with fallback logic
- NVIDIA device plugin installation
- Dry-run mode support

**Usage**:
```bash
./eks-create-nodegroups.sh [--dry-run]
```

**Required Environment Variables**:
- `CLUSTER_NAME`, `AWS_REGION`
- `CPU_NODE_GROUP_NAME`, `GPU_NODE_GROUP_NAME`
- `CPU_INSTANCE_TYPES`, `GPU_INSTANCE_TYPES`
- `EKS_VERSION`, `AMI_FAMILY`

### 3. `eks-setup-alb-controller.sh`
**Purpose**: Sets up AWS Load Balancer Controller (ALB Controller) for EKS cluster.

**Features**:
- Creates ALB Controller IAM policy if not exists
- Sets up IAM service account with proper permissions
- Installs AWS Load Balancer Controller via Helm
- Configures cluster for ingress load balancing
- Dry-run mode support

**Usage**:
```bash
./eks-setup-alb-controller.sh [--dry-run]
```

**Required Environment Variables**:
- `CLUSTER_NAME`, `AWS_REGION`
- `ALB_DOMAIN`, `ALB_CERTIFICATE_ARN`, `AWS_PROFILE`

### 4. `eks-deploy-manifests.sh`
**Purpose**: Deploys Kubernetes manifests including ConfigMaps, Secrets, Deployments, Services, Ingress, and HPA configurations.

**Features**:
- Creates namespace if not exists
- Manages ConfigMaps and Secrets from .env file
- Updates Docker image references in deployment files
- Applies all Kubernetes manifests with environment substitution
- Handles both CPU and GPU workload deployments
- Dry-run mode support

**Usage**:
```bash
./eks-deploy-manifests.sh [--dry-run] [--image-uri ECR_IMAGE_URI]
```

**Required Environment Variables**:
- `K8S_NAMESPACE`, `IMAGE_NAME`
- `DB_PASSWORD`, `API_KEY`, `QDRANT_KEY`
- `ALB_DOMAIN`

### 5. `eks-verify.sh`
**Purpose**: Verifies EKS deployment by checking cluster health, deployments status, API accessibility, and external ingress connectivity.

**Features**:
- Checks cluster and node status
- Verifies deployment and pod health
- Tests API endpoints and connectivity
- Validates ingress and load balancer configuration
- Provides detailed health reports
- Dry-run mode support

**Usage**:
```bash
./eks-verify.sh [--dry-run] [--skip-external]
```

**Required Environment Variables**:
- `CLUSTER_NAME`, `K8S_NAMESPACE`
- `ALB_DOMAIN`

## Configuration

All scripts use configuration from a `.env` file in the current working directory. The scripts follow the user's preference for:

- **All configuration in .env files** 
- **All commands in bash scripts for reproducibility**
- **Absolute routes instead of relative ones**

### Sample .env Configuration

```bash
# Cluster Configuration
CLUSTER_NAME=oriane-pipeline-api-cluster
EKS_VERSION=1.33
AWS_REGION=us-east-1
K8S_NAMESPACE=oriane-pipeline-api

# Node Groups
CPU_NODE_GROUP_NAME=oriane-pipeline-api-cpu-node
GPU_NODE_GROUP_NAME=oriane-pipeline-worker-gpu-node

# Instance Types
CPU_INSTANCE_TYPES=c6g.large,c6g.xlarge,c6g.2xlarge
GPU_INSTANCE_TYPES=g5.xlarge,g5.2xlarge,g4dn.xlarge,g4dn.2xlarge

# Scaling Configuration
CPU_MIN_NODES=2
CPU_MAX_NODES=10
CPU_DESIRED_NODES=3
GPU_MIN_NODES=0
GPU_MAX_NODES=5
GPU_DESIRED_NODES=1

# Storage
GPU_DISK_SIZE=200
CPU_DISK_SIZE=80

# ALB Configuration
ALB_DOMAIN=pipeline.api.qdrant.admin.oriane.xyz
ALB_CERTIFICATE_ARN=arn:aws:acm:region:account:certificate/cert-id
AWS_PROFILE=default

# Application Configuration
IMAGE_NAME=oriane-pipeline-api
API_VERSION=0.9.0

# Secrets (should be properly secured)
DB_PASSWORD=your-db-password
API_KEY=your-api-key
QDRANT_KEY=your-qdrant-key
```

## Usage Examples

### Full Deployment
```bash
# From project root with .env file present
cd /path/to/project
./scripts/deploy/deploy-eks.sh
```

### Dry Run
```bash
./scripts/deploy/deploy-eks.sh --dry-run
```

### Use Existing Image
```bash
./scripts/deploy/deploy-eks.sh --no-rebuild
```

### Skip Verification
```bash
./scripts/deploy/deploy-eks.sh --skip-verification
```

### Individual Script Usage
```bash
# Run individual components
./scripts/infrastructure/eks-create-cluster.sh
./scripts/infrastructure/eks-create-nodegroups.sh
./scripts/infrastructure/eks-setup-alb-controller.sh
./scripts/infrastructure/eks-deploy-manifests.sh --image-uri your-ecr-uri
./scripts/infrastructure/eks-verify.sh
```

## Benefits of Modularization

1. **Single Responsibility**: Each script has one clear purpose
2. **Testability**: Individual components can be tested in isolation
3. **Reusability**: Scripts can be used independently or in different combinations
4. **Maintainability**: Easier to understand, modify, and debug
5. **Parallel Development**: Different team members can work on different components
6. **Error Isolation**: Issues are contained to specific components
7. **Selective Execution**: Run only needed parts of the deployment

## Integration with Existing Tools

The modular scripts integrate seamlessly with:

- **Common utilities**: All scripts source `../utils/common.sh` for consistent logging and error handling
- **Environment configuration**: Consistent `.env` file loading across all scripts
- **Dry-run mode**: All scripts support `--dry-run` for safe testing
- **Error handling**: Consistent error handling and exit codes
- **Logging**: Standardized logging with colors and timestamps

## Migration from Legacy Script

The large `deploy_to_eks.sh` script has been broken down as follows:

| Original Function | New Script |
|------------------|------------|
| `create_eks_cluster()` | `eks-create-cluster.sh` |
| `create_node_groups()` | `eks-create-nodegroups.sh` |
| `setup_alb_controller()` | `eks-setup-alb-controller.sh` |
| `update_and_apply_manifests()` | `eks-deploy-manifests.sh` |
| `deploy_status()` + `verify_external_access()` | `eks-verify.sh` |
| Main orchestration | `deploy-eks.sh` |

This modular approach maintains all the functionality of the original script while providing better organization and maintainability.
