# Enhanced System Status Monitoring

## Overview

The `check_system_status.sh` script has been enhanced to integrate with the Python monitoring system while maintaining full backward compatibility with the existing basic monitoring functionality.

## Features

### Dual Mode Operation
- **Basic Mode**: Original functionality using AWS CLI (default)
- **Enhanced Mode**: Advanced monitoring using Python system with comprehensive reporting

### Enhanced Mode Features
- Support for 13+ AWS services (Lambda, EC2, ECS, DynamoDB, SQS, VPC, Route53, etc.)
- Multiple output formats: JSON, CSV, HTML, and comprehensive reports
- Multi-region monitoring support
- AWS profile selection
- Parallel and sequential execution modes
- CloudWatch metrics integration
- Advanced error handling and retry logic

## Usage

### Basic Mode (Backward Compatible)
```bash
# Monitor all basic services (EC2, EKS, ECS)
check_system_status.sh

# Monitor specific service
check_system_status.sh ec2
check_system_status.sh eks
check_system_status.sh ecs

# Non-interactive mode
check_system_status.sh --non-interactive
```

### Enhanced Mode (New)
```bash
# Enable enhanced monitoring for all services
check_system_status.sh enhanced

# Monitor specific services with enhanced features
check_system_status.sh enhanced --service lambda,ec2,dynamodb

# Multi-region monitoring
check_system_status.sh enhanced --regions us-east-1,us-west-2,eu-west-1

# Use specific AWS profile
check_system_status.sh enhanced --profile production

# Generate HTML reports
check_system_status.sh enhanced --format html --output-dir /tmp/reports

# Include CloudWatch metrics
check_system_status.sh enhanced --include-metrics

# Run sequentially instead of parallel
check_system_status.sh enhanced --sequential
```

## Command Line Options

### Services
- `ec2` - Monitor EC2 instances (basic mode)
- `eks` - Monitor EKS clusters (basic mode)
- `ecs` - Monitor ECS services (basic mode)
- `all` - Monitor all basic services (default)
- `enhanced` - Enable enhanced monitoring with Python system

### Enhanced Mode Options
- `--service SERVICE` - Specific service(s) for enhanced monitoring
- `--regions REGIONS` - Comma-separated list of AWS regions
- `--profile PROFILE` - AWS profile to use
- `--format FORMAT` - Output format: table, json, csv, html, all
- `--output-dir DIR` - Directory for report files
- `--parallel` - Run monitors in parallel (default)
- `--sequential` - Run monitors sequentially
- `--include-metrics` - Include CloudWatch metrics
- `--non-interactive` - Non-interactive mode

## Supported Services in Enhanced Mode

- **Compute**: EC2, Lambda, Batch, App Runner
- **Containers**: ECS, ECR, EKS
- **Database**: DynamoDB, Aurora SQL, Aurora NoSQL
- **Storage & CDN**: S3 (via Python system)
- **Networking**: VPC, Route53
- **Messaging**: SQS
- **Developer Tools**: Amplify

## Integration Details

The enhanced script:
1. Checks for Python monitoring system availability
2. Translates bash arguments to Python wrapper format
3. Executes the Python monitoring system via `aws-monitor-wrapper.sh`
4. Falls back to basic monitoring if Python system is unavailable
5. Handles both interactive and non-interactive modes
6. Passes through regions, profiles, and service selections

## Error Handling

- Graceful fallback from enhanced to basic mode
- Comprehensive error messages
- Proper exit codes for CI/CD integration
- Validation of command-line arguments

## Output Formats

### Basic Mode
- Table format (AWS CLI native)

### Enhanced Mode
- **table**: JSON format processed by Python system
- **json**: Structured JSON reports
- **csv**: CSV summary reports
- **html**: Interactive HTML reports with styling
- **all**: Generate all formats simultaneously

## Backward Compatibility

The script maintains 100% backward compatibility:
- All existing basic commands work unchanged
- Same CLI interface for basic services
- Same output format for basic mode
- No breaking changes to existing workflows

## Requirements

### Basic Mode
- AWS CLI installed and configured
- Valid AWS credentials

### Enhanced Mode
- All basic mode requirements
- Python 3.8+
- boto3 library
- Python monitoring system (`aws-service-monitor` directory)
- `aws-monitor-wrapper.sh` script

## Examples

### Basic Monitoring Examples
```bash
# Original functionality unchanged
./check_system_status.sh
./check_system_status.sh ec2
./check_system_status.sh all --non-interactive
```

### Enhanced Monitoring Examples
```bash
# All services with comprehensive monitoring
./check_system_status.sh enhanced

# Specific services with JSON output
./check_system_status.sh enhanced --service lambda,dynamodb --format json

# Multi-region production monitoring with metrics
./check_system_status.sh enhanced \
  --profile production \
  --regions us-east-1,us-west-2 \
  --include-metrics \
  --format html \
  --output-dir /var/reports/aws

# Sequential execution for resource-constrained environments
./check_system_status.sh enhanced --sequential --service ec2,ecs
```

## Integration with Existing Workflows

The enhanced script integrates seamlessly with existing DevOps workflows:

1. **CI/CD Pipelines**: Use `--non-interactive` flag for automated monitoring
2. **Monitoring Systems**: Parse JSON/CSV outputs for integration with monitoring tools
3. **Report Generation**: Generate HTML reports for stakeholder distribution
4. **Multi-Environment**: Use `--profile` for different AWS environments
5. **Regional Compliance**: Use `--regions` for region-specific monitoring

## Future Enhancements

The modular design allows for easy future enhancements:
- Additional service monitors
- Custom report templates
- Integration with alerting systems
- Performance optimization
- Extended metrics collection
