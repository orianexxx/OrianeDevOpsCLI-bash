# Changelog

All notable changes to the Oriane DevOps CLI project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.1.2] - 2025-07-23

### ✨ New Features
- **feat(k8s)**: Enhanced Kubernetes configuration generator with comprehensive .env.k8s integration
- **feat(k8s)**: Interactive menu now includes ALL variables from .env.k8s with defaults in brackets
- **feat(installer)**: Installer now copies .env.k8s to library directory for maintainer configuration
- **feat(k8s)**: Added comprehensive EKS cluster configuration options (cluster name, version, node groups)
- **feat(k8s)**: Added CPU and GPU node configuration with instance types, scaling, and disk sizes
- **feat(k8s)**: Added ALB/Ingress configuration with domain and certificate ARN support
- **feat(k8s)**: Added application ports configuration (API and worker ports)
- **feat(retro)**: Fixed retro CLI theme issues with proper terminal detection and fallback

### 🐛 Bug Fixes
- **fix(k8s)**: Fixed unbound variable error for GPU_INSTANCE_TYPES in Kubernetes generator
- **fix(k8s)**: Fixed PROJECT_ROOT path resolution for .env.k8s file loading
- **fix(k8s)**: Added proper variable initialization and export handling
- **fix(retro)**: Fixed retro menu exit functionality and infinite loop issues
- **fix(retro)**: Added missing RETRO_RED color constant
- **fix(retro)**: Improved terminal compatibility with proper stty error handling

### 🔧 Configuration
- **config**: Added comprehensive .env.sample file with all configuration options documented
- **config**: Updated .gitignore with comprehensive rules for DevOps CLI project
- **config**: Environment files properly managed (.env ignored, .env.sample and .env.k8s tracked)

### 📚 Documentation
- **docs**: Enhanced interactive prompts with clear descriptions for all Kubernetes options
- **docs**: Added comprehensive configuration display showing all .env.k8s values
- **docs**: Improved help text and parameter descriptions in usage functions

## [1.1.1] - 2025-07-22

### ✨ New Features
- **feat**: Add Quick Deploy option
- **feat**: Implement Backup Resources functionality
- **feat**: Add Resource Cost Estimation
- **feat**: Create Environment Clone option
- **feat**: Add Security Audit functionality
- **feat**: Implement Resource Tagging management
- **feat**: Add configuration validation before operations
- **feat**: Create operation history logging with rollback capabilities

## [0.9.10] - 2025-01-22

### ✨ Features
- **feat**: rebrand monitoring center to 'Oriane Advanced AWS Monitoring Center'
- **feat(menu)**: Add Advanced AWS Monitoring and System Status to CLI menu
- **feat(monitoring)**: Add comprehensive AWS monitoring system with Python integration
- **feat**: Add comprehensive reporting and alerting system
- **feat**: implement comprehensive database monitoring framework
- **feat**: implement comprehensive EC2 monitoring framework

### 🐛 Bug Fixes
- **fix(monitoring)**: Fix system status monitoring loop and add export options

### 🔧 Refactoring
- **refactor**: Remove 'by Alex Colls' and 'Author: Alex Colls' references

### 🔄 Other Changes
- **Merge**: pull request #1 from Orianexyz/feat/reporting-and-alerting
- **upgrade**: cli tests

### 🎨 Branding and User Experience Updates

#### Oriane Advanced AWS Monitoring Center Rebranding
- **UPDATED**: Comprehensive monitoring interface title from "AWS COMPREHENSIVE MONITORING CENTER" to "ORIANE ADVANCED AWS MONITORING CENTER"
- **UPDATED**: Installer subtitle from "Global Installer with AWS Monitoring Support" to "Global installer for Oriane DevOps CLI"
- **UPDATED**: Exit message to maintain consistent branding: "Thank you for using Oriane Advanced AWS Monitoring Center!"
- **ENHANCED**: Direct access to comprehensive monitoring from basic monitoring option 2
  - Added `launch_comprehensive_monitoring` function for seamless transition
  - Fixed path resolution to ensure comprehensive monitoring script is found correctly
  - Eliminates unnecessary menu navigation for improved user experience
- **IMPROVED**: User flow from basic monitoring to advanced interface
  - Option 2 "Run enhanced monitoring with Python" now directly launches comprehensive interface
  - Graceful fallback to Python enhanced monitoring if comprehensive script not found
  - Consistent branding throughout the entire monitoring experience

### 🔍 Advanced AWS Monitoring System

#### Comprehensive Monitoring Framework
- **NEW**: `comprehensive-monitor.sh` - Advanced menu-driven monitoring interface
  - Service selection across Infrastructure, Serverless, Container, Database, and Application categories
  - Support for EC2, RDS, Lambda, ECS, EKS, DynamoDB, CloudWatch, S3, VPC, and more
  - Interactive service selection with multi-service monitoring capabilities
  - Integration with existing Python monitoring utilities

#### Report Generation & Analytics
- **NEW**: Multiple report formats for comprehensive analysis
  - HTML dashboards with interactive charts and visualizations
  - CSV exports for data analysis and spreadsheet integration
  - JSON data output for programmatic consumption and API integration
  - Custom dashboards with cost analysis and performance metrics
  - Historical trend analysis and comparative reporting

#### Scheduled Monitoring & Automation
- **NEW**: Advanced scheduling system via cron integration
  - Configurable monitoring schedules (hourly, daily, weekly, monthly)
  - Predefined schedule templates for common monitoring patterns
  - Schedule management interface (view, modify, remove, test)
  - Integration with CI/CD pipelines and automation workflows
  - Non-interactive mode support for automated execution

#### Comprehensive Alerting System
- **NEW**: Multi-channel alerting configuration
  - CPU, memory, disk, and error rate threshold monitoring
  - Email notifications with SMTP configuration support
  - Slack integration with webhook notifications
  - Microsoft Teams integration for enterprise environments
  - SNS notifications for AWS-native alerting
  - PagerDuty integration for incident management
  - Alert filtering, history review, and test alert capabilities

#### Historical Analysis & Insights
- **NEW**: Advanced analytical capabilities
  - Trend analysis for performance and cost optimization
  - Resource growth tracking and capacity planning
  - Comparative analysis across time periods and services
  - Anomaly detection with configurable sensitivity
  - Cost trend analysis with budget alerts
  - Performance trend analysis with bottleneck identification

#### Python Monitor Integration
- **NEW**: `setup-python-monitor.sh` - Python environment setup and management
  - Virtual environment creation with isolated dependencies
  - boto3 and AWS SDK installation and configuration
  - Symlink creation for seamless Python-Bash integration
  - AWS credentials validation and connectivity testing
  - Integration with existing `.env` configuration system

#### Enhanced Configuration Management
- **ENHANCED**: Extended `.env` file structure with monitoring-specific settings
  - Python monitor preferences (output format, log level)
  - Report generation configurations and retention settings
  - Comprehensive alerting configurations for all channels
  - Monitoring intervals and threshold customizations
  - Monitor enabling flags for selective monitoring
  - Backward compatibility with existing AWS configurations

#### CLI Integration & User Experience
- **ADDED**: "Advanced AWS Monitoring" menu option in main CLI
- **ENHANCED**: Menu descriptions and navigation flow
- **IMPROVED**: User-friendly prompts with colored output
- **ADDED**: Help system with contextual guidance
- **INTEGRATED**: Seamless transition between bash and Python components

#### Testing & Quality Assurance
- **NEW**: Comprehensive integration test suite (`test-integration.sh`)
  - Prerequisites validation and environment checking
  - Basic functionality testing with help and service listing
  - Python integration verification and syntax validation
  - CLI menu navigation and flow testing
  - Non-interactive mode validation with argument testing
  - Configuration completeness and `.env` file validation
  - Error handling and recovery testing with rollback procedures
  - Detailed logging and pass/fail reporting

#### Documentation & Support
- **UPDATED**: Main README with "Enhanced AWS Monitoring" section
  - Python integration overview and setup instructions
  - Advanced features documentation and usage examples
  - Migration guide from basic to enhanced monitoring
  - CI/CD integration examples and troubleshooting
- **NEW**: Monitoring system README with comprehensive documentation
  - Feature overview and menu structure explanation
  - Configuration guide and prerequisites
  - Integration details and output file formats
  - Support information and troubleshooting guide

#### Automation & CI/CD Support
- **ENHANCED**: All monitoring scripts support automation
  - Command-line arguments for full automation
  - Proper exit codes for CI/CD pipeline integration
  - JSON output for programmatic consumption
  - Batch monitoring with configuration file support
  - Silent operation modes with optional verbose output
  - Error handling with detailed exit status reporting

### 🔐 SSL Certificate and DNS Management

#### Complete SSL/DNS Lifecycle Management
- **NEW**: `setup-ssl-dns` command for comprehensive SSL and DNS management
  - Self-signed certificate generation for development environments
  - AWS Certificate Manager (ACM) integration for production
  - Automatic DNS validation and certificate provisioning
  - Route 53 hosted zone creation and management
  - DNS record creation and validation for applications

#### Nginx Integration
- **NEW**: Production-ready nginx configuration with SSL support
  - SSL/TLS termination with modern security protocols
  - Security headers (HSTS, CSP, X-Frame-Options, etc.)
  - Rate limiting and DDoS protection
  - Reverse proxy configuration for containerized applications
  - Generic configuration template for any application domain

#### Enhanced Docker Integration
- **ENHANCED**: Docker builds now support SSL certificate generation
  - Build-time certificate generation with configurable domains
  - Environment variable support for `APP_DOMAIN` and `APP_ORGANIZATION`
  - SSL-enabled production images with nginx
  - Integration with existing build workflows

#### CLI Enhancements
- **ADDED**: "Setup SSL & DNS" as primary menu option
- **ENHANCED**: Build system with SSL/DNS build arguments:
  - `--enable-ssl` flag for Docker builds
  - `--app-domain` and `--app-org` configuration options
  - `--use-acm` and `--generate-self-signed` certificate modes
  - Environment-aware certificate selection (dev uses self-signed, prod uses ACM)

#### Configuration Updates
- **ADDED**: New environment variables for SSL/DNS:
  - `APP_DOMAIN` - Application domain name
  - `APP_ORGANIZATION` - Organization name for certificates
  - `ALB_CERTIFICATE_ARN` - ACM certificate ARN (auto-populated)
- **ENHANCED**: Certificate integration with Kubernetes manifest generation
- **IMPROVED**: Docker builds with SSL certificate support

### 🧪 Testing & Quality Assurance

#### Comprehensive SSL/DNS Testing
- **✅ TESTED**: Certificate generation script (`oriane-cert.sh`)
  - Custom domain, organization, and output path configurations
  - Certificate file permissions and security validation (private key 600, others 644)
  - Subject Alternative Names and OpenSSL configuration verification
  - AWS import command generation and validation
  - Cross-platform compatibility and path resolution

- **✅ TESTED**: SSL/DNS setup orchestration (`setup-ssl-dns.sh`)
  - Self-signed certificate generation for development environments
  - Environment file integration with automatic .env updates
  - Non-interactive mode with custom parameters and paths
  - Certificate renaming to generic application names (app-certificate.pem)
  - Project root path resolution from any directory structure

- **✅ TESTED**: Main CLI integration
  - Interactive menu integration as primary option
  - Non-interactive command execution: `oriane-aws-cli.sh setup-ssl-dns --generate-self-signed --domain demo.localhost --cert-path /tmp/test`
  - Script-specific parameter passing and argument validation
  - End-to-end workflow from menu selection to certificate generation

### 🔍 Monitoring & System Status

#### Comprehensive Database Monitoring Framework
- **NEW**: Complete Aurora SQL monitoring implementation (`monitors/aurora_sql/aurora_sql_monitor.py`)
  - **Aurora MySQL/PostgreSQL clusters**: Monitor across all AWS regions with engine-specific configurations
  - **Instance class extraction**: Detailed instance specifications, storage configurations, and IOPS settings
  - **CloudWatch metrics integration**: CPU utilization, database connections, IOPS, and Aurora-specific metrics (replica lag, volume IOPS)
  - **Cluster performance tracking**: Writer/reader roles, promotion tiers, and scaling configurations
  - **Storage and backup monitoring**: Encryption status, backup retention, maintenance windows, Performance Insights
  - **Network configuration**: VPC security groups, endpoints, availability zones, and custom endpoints
  - **Tag-based filtering**: Filter clusters by custom tags and comprehensive metadata extraction
- **NEW**: Complete Aurora NoSQL (DocumentDB) monitoring implementation (`monitors/aurora_nosql/aurora_nosql_monitor.py`)
  - **DocumentDB cluster monitoring**: MongoDB-compatible cluster monitoring across supported AWS regions
  - **Document throughput metrics**: Documents returned/inserted per minute with latency tracking
  - **Performance optimization**: Buffer cache hit ratio, read/write latency in milliseconds
  - **Instance role tracking**: Primary/replica roles with promotion tier configurations
  - **Regional availability**: Automatic detection of DocumentDB-supported regions
  - **Storage encryption**: KMS key management and backup configuration monitoring
- **NEW**: Complete DynamoDB monitoring implementation (`monitors/dynamodb/dynamodb_monitor.py`)
  - **Multi-region table monitoring**: Comprehensive DynamoDB table monitoring across all AWS regions
  - **Capacity management**: Read/write capacity units, billing mode (provisioned vs on-demand), consumed capacity tracking
  - **Index monitoring**: Global Secondary Indexes (GSI) and Local Secondary Indexes (LSI) with capacity and projection details
  - **Performance metrics**: Throttle events, system/user errors, request latency, and capacity utilization
  - **Streams integration**: DynamoDB Streams configuration, view types, and stream ARNs
  - **Global Tables**: Multi-region replication status and replica-specific configurations
  - **Storage analytics**: Table size, item count, table class (Standard vs Infrequent Access)
  - **Advanced features**: Server-side encryption, deletion protection, backup/restore summaries
- **NEW**: Comprehensive documentation for all database monitors with usage examples and IAM permissions
- **ENHANCED**: Requirements.txt updated to support database monitoring dependencies

#### Comprehensive EC2 Monitoring Framework
- **NEW**: Complete EC2 monitoring implementation (`monitors/ec2/ec2_monitor.py`)
  - **Multi-region support**: Monitor EC2 instances across all AWS regions or specific regions
  - **Instance specifications**: Automatic extraction of vCPU, memory, storage, and network performance specs
  - **CloudWatch metrics integration**: CPU utilization, network I/O, and disk I/O monitoring
  - **EBS volume monitoring**: Detailed volume information, encryption status, IOPS, throughput
  - **Smart filtering**: Filter by instance IDs, tags, or combine multiple filters
  - **Performance metrics**: Real-time metrics with human-readable formatting
  - **Uptime calculation**: Automatic uptime tracking for running instances
- **NEW**: Bash script runner (`run_ec2_monitor.sh`) with full CLI interface
  - Command-line arguments for regions, instance IDs, tag filtering
  - Optional metrics and volume information skipping for faster execution
  - JSON and CSV output formats with optional file output
  - AWS profile support and comprehensive error handling
- **NEW**: Complete documentation (`monitors/ec2/README.md`) with usage examples
- **FIXED**: Import issues in base_monitor.py for both absolute and relative imports

#### Enhanced AWS System Status Monitoring
- **ENHANCED**: `check-system-status` command with comprehensive AWS resource monitoring
  - **NEW**: EKS cluster monitoring with version and endpoint information
  - **IMPROVED**: EC2 instance monitoring with launch time and detailed formatting
  - **ENHANCED**: ECS service monitoring with running/pending/desired counts across all clusters
  - **ADDED**: AWS CLI validation and credential checking before operations
  - **IMPROVED**: User-friendly logging with color-coded status messages
  - **ENHANCED**: Automatic region detection and display
  - **ADDED**: Graceful handling of missing resources or insufficient permissions
- **ADDED**: "Check System Status" as primary menu option in AWS CLI
- **ENHANCED**: System status script supports selective monitoring:
  - `ec2` - Monitor EC2 instances with detailed status and launch times
  - `eks` - Monitor EKS clusters with comprehensive cluster information
  - `ecs` - Monitor ECS services with detailed service metrics
  - `all` - Comprehensive monitoring of all AWS services
- **INTEGRATED**: Non-interactive mode support with CLI flag filtering
- **ADDED**: Comprehensive test suite (`test_monitoring.sh`) for validation of all monitoring functions
- **IMPROVED**: Error handling with specific messages for common AWS access issues

### 🐛 Bug Fixes & Improvements

#### Path Resolution Fixes
- **FIXED**: SSL/DNS scripts now work correctly from any computer or directory structure
- **RESOLVED**: Project root path calculation issues that prevented certificate script discovery
- **IMPROVED**: Portable path resolution using relative directory calculations

#### CLI Integration Fixes
- **FIXED**: Main CLI argument parsing to properly pass script-specific arguments to child scripts
- **RESOLVED**: Unknown option errors when using SSL/DNS specific flags (--generate-self-signed, --cert-path, etc.)
- **ENHANCED**: Argument pass-through mechanism for seamless script integration

#### Certificate Generation Improvements
- **FIXED**: Certificate script path resolution in SSL/DNS setup orchestration
- **IMPROVED**: SSL_PROJECT_ROOT variable usage to avoid readonly variable conflicts
- **ENHANCED**: Robust error handling and debugging information during path resolution

## [1.1.0] - 2025-01-20

### 🚀 Major Features

#### Complete Kubernetes Manifest Generation
- **NEW**: `generate-k8s-config` command now generates 7 production-ready Kubernetes manifests:
  - `deployment-cpu.yaml` - API deployment with RBAC and security contexts
  - `service.yaml` - LoadBalancer service configuration
  - `configmap.yaml` - Non-sensitive application configuration
  - `secret.yaml` - Sensitive data template (requires customization)
  - `ingress.yaml` - ALB ingress with SSL/TLS support
  - `hpa.yaml` - Horizontal Pod Autoscaler for auto-scaling
  - `namespace.yaml` - Namespace definition for isolation

#### CLI Extension Removal
- **BREAKING**: Removed `.sh` extension requirement from CLI commands
- **NEW**: Global CLI access without extensions:
  - `oriane-devops-cli` (main CLI with cloud selection)
  - `oriane-aws-cli` (direct AWS operations)
- **NEW**: `install-global.sh` script for system-wide installation
- **MAINTAINED**: Backward compatibility with `.sh` versions

### 🔐 Security Enhancements

#### Production-Grade Security Features
- **RBAC Implementation**: Service accounts, cluster roles, and role bindings
- **Security Contexts**: Non-root user execution (UID: 1000)
- **Resource Limits**: CPU and memory constraints for all deployments
- **Health Checks**: Comprehensive liveness and readiness probes
- **SSL/TLS Termination**: HTTPS support at ALB level
- **Network Policies**: Anti-affinity rules for proper node scheduling

### 🛠️ Configuration Improvements

#### Safe Environment Variable Parsing
- **FIXED**: `.env` file parsing now safely handles:
  - Values with spaces (e.g., `PROJECT_NAME="My Application"`)
  - Single and double quoted values
  - Comments and empty lines
  - Leading/trailing whitespace
- **ENHANCED**: Error handling for malformed `.env` files
- **ADDED**: Support for complex configuration values

#### New Environment Variables
- **ADDED**: EKS deployment configuration:
  - `CLUSTER_NAME` - EKS cluster name
  - `EKS_VERSION` - Kubernetes version (default: 1.28)
  - `K8S_NAMESPACE` - Target namespace
  - `AWS_ACCOUNT_ID` - AWS account identifier

### 📚 Documentation Overhaul

#### Comprehensive README Updates
- **UPDATED**: Main README with complete feature documentation
- **ADDED**: Generated Kubernetes manifests section
- **ENHANCED**: Installation guide with global installer
- **EXPANDED**: Usage examples for all new features
- **DOCUMENTED**: Security features and best practices

#### AWS-Specific Documentation
- **UPDATED**: AWS README with new Kubernetes config generation
- **ADDED**: Complete operation examples
- **ENHANCED**: Environment configuration guide
- **EXPANDED**: Troubleshooting section

### 🏗️ Infrastructure Improvements

#### Enhanced Deployment Scripts
- **IMPROVED**: `deploy-eks.sh` with safer environment parsing
- **FIXED**: Path resolution for global CLI installations
- **ENHANCED**: Error handling and validation
- **ADDED**: Dry-run capabilities for deployment preview

#### Directory Structure Updates
- **ADDED**: Non-extension CLI versions alongside `.sh` versions
- **MAINTAINED**: Backward compatibility with existing structure
- **ORGANIZED**: Clear separation between legacy and modern approaches

### 🐛 Bug Fixes

#### Environment Parsing Fixes
- **FIXED**: Crashes when `.env` files contain spaces in values
- **RESOLVED**: Command not found errors with special characters
- **CORRECTED**: Quote handling in environment variable parsing

#### Path Resolution Issues
- **FIXED**: Global CLI installation path resolution
- **RESOLVED**: Script dependency loading when installed system-wide
- **CORRECTED**: Relative path issues in deployment scripts

### 🎨 User Experience Improvements

#### Enhanced CLI Interface
- **IMPROVED**: Menu system with better navigation
- **ADDED**: Progress indicators during operations
- **ENHANCED**: Color-coded output for better readability
- **STANDARDIZED**: Consistent messaging across all operations

#### Better Error Messages
- **IMPROVED**: More descriptive error messages
- **ADDED**: Contextual help and suggestions
- **ENHANCED**: Recovery guidance for common issues

### 🧹 Code Quality

#### Terminology Updates
- **CHANGED**: "Professional" → "Production-grade" throughout codebase
- **STANDARDIZED**: Consistent naming conventions
- **IMPROVED**: Code documentation and comments

#### Script Reliability
- **ENHANCED**: Error handling with proper exit codes
- **IMPROVED**: Input validation and sanitization
- **ADDED**: Comprehensive logging with debug modes

---

## [1.0.0] - 2025-01-19

### 🎉 Initial Release

#### Core Features
- **Interactive DevOps CLI**: Menu-driven interface for AWS operations
- **Docker Image Building**: Multi-stage builds with dev/prod targets
- **ECR Integration**: Seamless push and management of Docker images
- **App Runner Deployment**: One-click serverless container deployment
- **EKS Deployment**: Basic Kubernetes deployment capabilities
- **Resource Management**: AWS resource lifecycle management

#### AWS Operations
- Build Docker images
- Push to Amazon ECR
- Deploy to AWS App Runner
- Deploy to Amazon EKS
- Resource cleanup and management

#### Configuration Management
- `.env` file support for configuration
- AWS profile integration
- Multi-environment support

#### User Interface
- Interactive menu with fzf/whiptail fallbacks
- Non-interactive mode for automation
- Comprehensive logging and debug modes

---

## Version Comparison

### 🔄 Upgrading from 1.0.0 to 1.1.0

#### Breaking Changes
- CLI commands no longer require `.sh` extension
- New environment variables required for EKS deployment
- Enhanced security contexts may require privilege adjustments

#### Migration Guide
1. **Install globally**: Run `bash install-global.sh`
2. **Update `.env` files**: Add new EKS configuration variables
3. **Review security settings**: Check generated manifests for security contexts
4. **Test deployments**: Use `--dry-run` flag to preview changes

#### New Capabilities
- Complete Kubernetes manifest generation
- Production-grade security features
- Enhanced configuration parsing
- Global CLI access

---

## Contributing

For information about contributing to this project, please see our contribution guidelines.

## License

This project is licensed under the MIT License - see the LICENSE file for details.


---

*Built with the philosophy: "Less that works is more than a lot that doesn't work"*
