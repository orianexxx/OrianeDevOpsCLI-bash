# Oriane DevOps CLI

**Production-grade DevOps Command Line Interface for Multi-Cloud Operations**

Oriane DevOps CLI is a comprehensive, menu-driven command-line interface designed to streamline the building, deployment, and management of containerized applications across multiple cloud providers. Built with automation and reproducibility in mind.

## Features

### 🚀 **AWS Operations**
- **Quick Deploy**: Automated deployment pipeline chaining build, push, and deploy operations
- **Backup Resources**: Comprehensive resource backup before destruction operations
- **Resource Cost Estimation**: AWS Cost Explorer integration for cost analysis and forecasting
- **Environment Clone**: Replicate infrastructure configurations across dev/staging/prod environments
- **Security Audit**: Automated security configuration checks and compliance validation
- **Resource Tagging Management**: Centralized tag management across all AWS resources
- **Configuration Validation**: Pre-operation validation for Kubernetes, Docker, Terraform, and CloudFormation
- **Operation History**: Complete operation logging with rollback capabilities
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
- **Kubernetes Config Generation**: Complete production-grade manifest suite with .env.k8s integration:
  - Deployments with RBAC and security contexts for CPU and GPU workloads
  - Services (LoadBalancer) and Ingress (ALB with SSL/TLS)
  - ConfigMaps and Secrets management
  - HorizontalPodAutoscaler for auto-scaling
  - Namespace isolation
  - Comprehensive interactive configuration with all .env.k8s variables
  - EKS cluster configuration (name, version, node groups)
  - CPU and GPU node configuration with instance types and scaling
  - ALB/Ingress configuration with domain and certificate support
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

# Generate complete Kubernetes manifests with comprehensive configuration
oriane-aws-cli generate-k8s-config                       # Interactive mode with all .env.k8s options
oriane-aws-cli generate-k8s-config --non-interactive     # Use .env.k8s defaults
oriane-aws-cli generate-k8s-config --build-push --deploy # Full workflow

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
EKS_VERSION=1.33
K8S_NAMESPACE=my-app-namespace

# EKS Node Groups Configuration (from .env.k8s)
CPU_INSTANCE_TYPES=c6g.large,c6g.xlarge,c6g.2xlarge
GPU_INSTANCE_TYPES=g5.xlarge,g5.2xlarge,g5.4xlarge,g4dn.xlarge,p3.2xlarge
CPU_MIN_NODES=2
CPU_MAX_NODES=10
CPU_DESIRED_NODES=3
GPU_MIN_NODES=0
GPU_MAX_NODES=5
GPU_DESIRED_NODES=1

# ALB Configuration
ALB_DOMAIN=pipeline.api.qdrant.admin.oriane.xyz
ALB_CERTIFICATE_ARN=arn:aws:acm:us-east-1:509399609859:certificate/45e119aa-7ed1-4035-b3b2-5749a9d4553a

# Application Configuration
API_PORT=8000
HOST=0.0.0.0
```

## Generated Kubernetes Manifests

The `generate-k8s-config` command creates a complete production-ready Kubernetes deployment:

```bash
kubernetes/
├── namespace.yaml        # Namespace definition
├── deployment-cpu.yaml   # API deployment for CPU nodes with RBAC
├── deployment-gpu.yaml   # GPU worker deployment with NVIDIA support
├── service.yaml         # LoadBalancer service
├── configmap.yaml       # Non-sensitive configuration
├── secret.yaml          # Sensitive data template
├── ingress.yaml         # ALB ingress with SSL/TLS from .env.k8s
└── hpa.yaml            # Horizontal Pod Autoscaler
```

### Security Features
- **RBAC**: Service accounts, cluster roles, and role bindings
- **Security Contexts**: Non-root user, read-only filesystem
- **Resource Limits**: CPU and memory constraints
- **Health Checks**: Liveness and readiness probes
- **SSL/TLS**: HTTPS termination at load balancer

## Enhanced AWS Monitoring

### Overview

Oriane DevOps CLI now includes comprehensive AWS monitoring capabilities powered by Python integration, providing real-time monitoring, advanced reporting, and intelligent alerting across 13+ AWS services. This enhanced monitoring system builds upon the existing basic monitoring while offering production-grade features for enterprise environments.

### Key Features

#### 🔍 **Comprehensive Service Coverage**
- **Compute Services**: EC2, Lambda, Batch, App Runner
- **Container Services**: ECS, ECR, EKS
- **Database Services**: DynamoDB, Aurora SQL, Aurora NoSQL, RDS
- **Storage & CDN**: S3 buckets and objects
- **Networking**: VPC, Route53, security groups
- **Messaging**: SQS queues and dead letter queues
- **Developer Tools**: Amplify applications
- **Identity & Access**: IAM (via Python system)

#### 📊 **Advanced Reporting & Analytics**
- **Interactive HTML Dashboards**: Beautiful, responsive dashboards with charts and visual analytics
- **Multi-Format Exports**: JSON, CSV, Excel, PDF, XML, YAML, Markdown support
- **Historical Analysis**: Trend tracking, performance comparisons, and reliability metrics
- **Cost Analysis**: Service cost breakdowns and optimization recommendations
- **Executive Summaries**: High-level reports for stakeholders

#### 🚨 **Intelligent Alerting**
- **Multi-Channel Notifications**: Email, Slack, Microsoft Teams, SNS integration
- **Threshold-Based Alerting**: Configurable thresholds for all monitored metrics
- **Smart Alert Grouping**: Reduce noise with intelligent alert correlation
- **Escalation Policies**: Multi-tier escalation with time-based triggers
- **Custom Alert Templates**: Branded notification templates

#### ⏰ **Automated Scheduling**
- **Cron-Based Execution**: Flexible scheduling with cleanup and error handling
- **Multi-Environment Support**: Different schedules for dev/staging/production
- **Report Automation**: Automated report generation and distribution
- **Maintenance Windows**: Schedule monitoring during maintenance periods

### Enhanced Monitoring Usage

#### Basic Enhanced Monitoring
```bash
# Access enhanced monitoring through system status
oriane-aws-cli
# Select "Monitor System Status" from menu, then choose "enhanced"

# Or use direct enhanced monitoring command
aws/scripts/monitoring/check_system_status.sh enhanced

# Monitor specific services with enhanced features
aws/scripts/monitoring/check_system_status.sh enhanced --service lambda,ec2,dynamodb
```

#### Multi-Region Monitoring
```bash
# Monitor across multiple AWS regions
check_system_status.sh enhanced --regions us-east-1,us-west-2,eu-west-1

# Regional compliance monitoring
check_system_status.sh enhanced --regions eu-west-1,eu-central-1 --profile eu-production
```

#### Advanced Report Generation
```bash
# Generate interactive HTML reports
check_system_status.sh enhanced --format html --output-dir /tmp/reports

# Include CloudWatch metrics in reports
check_system_status.sh enhanced --include-metrics --format all

# Executive summary reports
aws-service-monitor/generate_report.sh --template summary --title "Monthly Status Report"
```

#### Comprehensive Monitoring Interface
```bash
# Access the comprehensive monitoring center
aws/scripts/monitoring/comprehensive-monitor.sh

# Features include:
# - Service selection menu (13+ services)
# - Report generation in multiple formats
# - Scheduling and alerting configuration
# - Historical analysis and trends
# - Interactive dashboard generation
```

### Configuration Options

#### Enhanced Monitoring Configuration (`.env`)
```bash
# Enhanced Monitoring Configuration
ENABLE_ENHANCED_MONITORING=true
MONITORING_MODE=comprehensive    # basic, enhanced, comprehensive

# Python Monitoring System
PYTHON_MONITOR_ENV=python-monitor-env
MONITOR_LOG_LEVEL=INFO
MONITOR_PARALLEL_EXECUTION=true

# Alerting Configuration
ALERT_EMAIL_ENABLED=true
ALERT_EMAIL_RECIPIENTS="ops@company.com,admin@company.com"
ALERT_SLACK_WEBHOOK="https://hooks.slack.com/services/..."
ALERT_SNS_TOPIC_ARN="arn:aws:sns:us-east-1:123456789012:alerts"

# Thresholds (examples)
EC2_CPU_THRESHOLD=80              # CPU utilization percentage
LAMBDA_ERROR_RATE_THRESHOLD=5     # Error rate percentage
DYNAMODB_READ_THROTTLE_THRESHOLD=10  # Throttled read requests
RDS_CONNECTION_THRESHOLD=80       # Database connection percentage

# Scheduling Configuration
MONITORING_SCHEDULE_ENABLED=true
MONITORING_CRON_EXPRESSION="0 */15 * * *"  # Every 15 minutes
REPORT_SCHEDULE="0 8 * * 1"               # Weekly reports on Monday 8 AM

# Output Configuration
REPORT_OUTPUT_DIR="./reports"
REPORT_RETENTION_DAYS=90
EXPORT_FORMATS="json,csv,html"     # Supported: json,csv,html,excel,pdf,xml,yaml,md
```

#### Service-Specific Configuration
```bash
# Lambda Monitoring
LAMBDA_INCLUDE_LOGS=true
LAMBDA_LOG_RETENTION_HOURS=24

# EC2 Monitoring
EC2_INCLUDE_CLOUDWATCH=true
EC2_DETAILED_MONITORING=true

# Database Monitoring
DB_PERFORMANCE_INSIGHTS=true
DB_SLOW_QUERY_THRESHOLD=1000      # milliseconds

# Container Monitoring
ECS_INCLUDE_TASK_DEFINITION=true
EKS_INCLUDE_POD_METRICS=true
```

### Migration Guide: Basic to Enhanced Monitoring

#### Phase 1: Setup Enhanced System
```bash
# 1. Install Python monitoring dependencies
aws/scripts/monitoring/setup-python-monitor.sh

# 2. Verify enhanced monitoring availability
aws/scripts/monitoring/check_system_status.sh --help
# Should show 'enhanced' option in usage

# 3. Test enhanced monitoring
aws/scripts/monitoring/check_system_status.sh enhanced --service lambda --dry-run
```

#### Phase 2: Gradual Migration
```bash
# Start with enhanced monitoring for specific services
check_system_status.sh enhanced --service lambda,ec2

# Compare outputs with basic monitoring
check_system_status.sh ec2        # Basic mode
check_system_status.sh enhanced --service ec2  # Enhanced mode

# Gradually add more services
check_system_status.sh enhanced --service lambda,ec2,ecs,dynamodb
```

#### Phase 3: Full Enhanced Deployment
```bash
# Configure comprehensive monitoring
cp aws-service-monitor/.env.example .env
# Edit .env with your specific configurations

# Setup automated scheduling
aws-service-monitor/scripts/schedule_monitoring.sh --setup

# Configure alerting
aws-service-monitor/reporting/alerting.py --configure

# Enable full enhanced monitoring
check_system_status.sh enhanced  # All services
```

### Backward Compatibility

#### Existing Commands Continue to Work
```bash
# All basic monitoring commands remain unchanged
check_system_status.sh            # Still works as before
check_system_status.sh ec2        # Basic EC2 monitoring
check_system_status.sh --non-interactive  # Non-interactive basic mode

# CLI menu integration remains the same
oriane-aws-cli                    # Access through main menu
# "Monitor System Status" option provides both basic and enhanced modes
```

#### Gradual Adoption Strategy
- **Default Behavior**: Basic monitoring remains the default
- **Opt-in Enhanced**: Use `enhanced` keyword to access advanced features
- **Fallback Protection**: Enhanced monitoring gracefully falls back to basic if Python system unavailable
- **Same Interface**: CLI menu structure remains identical
- **Configuration Compatibility**: Existing `.env` configurations continue to work

### Advanced Usage Examples

#### Production Environment Monitoring
```bash
# Comprehensive production monitoring with all features
check_system_status.sh enhanced \
  --profile production \
  --regions us-east-1,us-west-2 \
  --include-metrics \
  --format html \
  --output-dir /var/reports/production

# Automated monitoring with Slack alerts
MONITORING_MODE=comprehensive \
ALERT_SLACK_WEBHOOK="https://hooks.slack.com/..." \
  aws-service-monitor/run_all_monitors.sh
```

#### Development Environment Setup
```bash
# Development monitoring with basic services
check_system_status.sh enhanced \
  --service lambda,ec2,dynamodb \
  --format json \
  --profile dev

# Cost-optimized monitoring (sequential execution)
check_system_status.sh enhanced --sequential --service lambda,ecs
```

#### Compliance and Auditing
```bash
# Generate compliance reports
aws-service-monitor/generate_report.sh \
  --template detailed \
  --format pdf,excel \
  --title "Q1 AWS Infrastructure Audit"

# Historical trend analysis
aws-service-monitor/reporting/historical_analyzer.py \
  --days 90 \
  --services all \
  --export-trends
```

#### Custom Dashboard Generation
```bash
# Interactive HTML dashboards
aws-service-monitor/reporting/dashboard_generator.py \
  --template executive \
  --include-charts \
  --output-dir ./dashboards

# Real-time monitoring dashboard
comprehensive-monitor.sh
# Select "Interactive Dashboard" from menu
```

### Integration with CI/CD Pipelines

```yaml
# GitHub Actions Example
name: AWS Infrastructure Monitoring
on:
  schedule:
    - cron: '0 8 * * 1'  # Weekly monitoring
  workflow_dispatch:

jobs:
  monitor:
    runs-on: ubuntu-latest
    steps:
    - uses: actions/checkout@v2
    - name: Setup AWS credentials
      uses: aws-actions/configure-aws-credentials@v1
      with:
        aws-access-key-id: ${{ secrets.AWS_ACCESS_KEY_ID }}
        aws-secret-access-key: ${{ secrets.AWS_SECRET_ACCESS_KEY }}
        aws-region: us-east-1
    
    - name: Run Enhanced Monitoring
      run: |
        aws/scripts/monitoring/setup-python-monitor.sh
        aws/scripts/monitoring/check_system_status.sh enhanced \
          --non-interactive \
          --format html,json \
          --output-dir ./monitoring-reports
    
    - name: Upload Reports
      uses: actions/upload-artifact@v2
      with:
        name: monitoring-reports
        path: ./monitoring-reports/
```

### Troubleshooting Enhanced Monitoring

#### Common Issues and Solutions
```bash
# Python environment issues
aws/scripts/monitoring/setup-python-monitor.sh --force

# Missing dependencies
python3 -m pip install -r aws-service-monitor/requirements.txt

# AWS credentials validation
aws-service-monitor/scripts/validate_aws_setup.sh

# Debug mode for detailed logging
DEBUG=true check_system_status.sh enhanced --service lambda
```

#### Performance Optimization
```bash
# Use parallel execution for faster monitoring (default)
check_system_status.sh enhanced --parallel

# Use sequential for resource-constrained environments
check_system_status.sh enhanced --sequential

# Monitor specific services only
check_system_status.sh enhanced --service ec2,lambda  # Faster than 'all'
```

---

## Contributors

Alex Colls

---

*Built with the philosophy: "Less that works is more than a lot that doesn't work"*
