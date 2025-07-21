# AWS Service Monitor

A comprehensive monitoring solution for AWS services including EC2, RDS, S3, Lambda, Batch, SQS, VPC, Route53, Amplify, and more.

## Features

### Core Monitoring Capabilities
- Real-time monitoring of AWS services
- Support for multiple output formats (JSON, CSV)
- Configurable monitoring intervals
- Integration with CloudWatch metrics
- Base monitoring class for easy extension
- Environment-based configuration

### 🚀 NEW: Advanced Reporting & Alerting
- **Interactive HTML Dashboards**: Beautiful, responsive dashboards with charts and cost analysis
- **Multi-Format Exports**: JSON, CSV, Excel, PDF, XML, YAML, Markdown support
- **Threshold-Based Alerting**: Email, Slack, Teams, SNS notifications with configurable thresholds
- **Historical Analysis**: Trend tracking, performance comparisons, and reliability metrics
- **Scheduled Monitoring**: Automated cron-based execution with cleanup and error handling
- **Cost Analysis**: Service cost breakdowns and optimization recommendations

## Base Monitor Architecture

This monitoring system is built around a base monitor class (`BaseMonitor`) that provides common functionality:

### Core Components

1. **BaseMonitor Class** (`base_monitor.py`)
   - AWS client initialization
   - Error handling and logging
   - Output formatting (JSON/CSV)
   - Common monitoring patterns

2. **Configuration Management** (`config.py`)
   - Environment variable loading from `.env` files
   - AWS credentials management
   - Default configuration values
   - Validation helpers

3. **Utility Functions** (`utils.py`)
   - Logging setup
   - AWS error handling
   - Data formatting and output
   - Session management
   - Pagination helpers

## Quick Start Scripts

This project includes four main bash scripts for easy execution:

### 1. Setup Script (`setup.sh`)

Installs dependencies and creates virtual environment:

```bash
./setup.sh                               # Standard setup
./setup.sh --venv-name my-env           # Custom virtual environment name
./setup.sh --skip-venv                  # Skip virtual environment setup
./setup.sh --force                      # Force reinstallation
./setup.sh --help                       # Show help
```

**Features:**
- Creates Python virtual environment
- Installs all required dependencies
- Validates AWS CLI installation
- Creates activation script
- Tests AWS connectivity
- Parameter validation and help text

### 2. Run Monitor Script (`run_monitor.sh`)

Executes monitoring with parameters:

```bash
./run_monitor.sh all                              # Run all monitors
./run_monitor.sh service lambda                   # Run specific service
./run_monitor.sh service "lambda,ec2"             # Multiple services
./run_monitor.sh quick --regions us-east-1        # Quick monitoring
./run_monitor.sh full --parallel --format html    # Full monitoring
./run_monitor.sh --dry-run                        # Show what would run
```

**Commands:**
- `all`: Run all monitors (default)
- `service SERVICE`: Run specific service monitor
- `quick`: Essential services only (lambda, ec2, rds)
- `full`: Full monitoring with metrics

### 3. Run All Monitors Script (`run_all_monitors.sh`)

Runs all service monitors with comprehensive options:

```bash
./run_all_monitors.sh                              # Default execution
./run_all_monitors.sh --regions us-east-1,eu-west-1  # Multiple regions
./run_all_monitors.sh --services lambda,ec2,ecs     # Specific services
./run_all_monitors.sh --sequential --no-metrics     # Sequential, no metrics
./run_all_monitors.sh --profile production --quiet  # Different profile
```

**Features:**
- Comprehensive parameter validation
- Environment validation
- Monitoring configuration summary
- Parallel/sequential execution modes
- Multiple output formats
- Progress tracking and reporting

### 4. Generate Reports Script (`generate_report.sh`)

Generates formatted reports:

```bash
./generate_report.sh                              # Generate from latest data
./generate_report.sh --format html --open         # HTML report, open in browser
./generate_report.sh fresh --services lambda,ec2  # Fresh monitoring + reports
./generate_report.sh --template detailed --title "Production Monitor"
```

**Modes:**
- `generate`: Generate reports from existing data (default)
- `fresh`: Run fresh monitoring and generate reports
- `convert`: Convert existing JSON to different formats

**Report Formats:**
- `json`: Raw data format
- `csv`: Tabular data format
- `html`: Web report with templates (default, detailed, summary)
- `all`: Generate all formats

**HTML Templates:**
- `default`: Standard report layout
- `detailed`: Comprehensive with chart placeholders
- `summary`: Executive summary format

## Setup

Run the setup script to automatically configure everything:

```bash
./setup.sh
```

Or manually install dependencies:

```bash
pip3 install -r requirements.txt
```

## Configuration

Configuration is managed through environment variables in the project root `.env` file:

```bash
# AWS Configuration
AWS_REGION=us-east-1
AWS_PROFILE=default

# Output Configuration
OUTPUT_FORMAT=json  # or csv
LOG_LEVEL=INFO

# Monitoring Configuration
MONITORING_INTERVAL=300
MAX_RETRIES=3
TIMEOUT=30
```

## Creating Custom Monitors

To create a new service monitor, extend the `BaseMonitor` class:

```python
from base_monitor import BaseMonitor
from utils import format_timestamp

class MyServiceMonitor(BaseMonitor):
    def __init__(self, region=None, profile=None):
        super().__init__('my-service', region=region, profile=profile)
    
    def run(self, **kwargs):
        try:
            # Your monitoring logic here
            data = self._collect_metrics()
            
            results = {
                'timestamp': format_timestamp(),
                'service': 'my-service',
                'data': data
            }
            
            self.output_result(results)
            
        except Exception as e:
            error_info = self.log_error(e, operation="monitor_service")
            self.output_result({'error': error_info})
    
    def _collect_metrics(self):
        # Implementation specific to your service
        return self.client.describe_something()
```

## Main Orchestrator

The central orchestrator (`main.py`) provides a unified CLI interface to run service monitors:

### Quick Start

```bash
# Run all available monitors
python3 main.py

# Or use the convenience script
./run_monitor.sh all

# Run specific service monitors
python3 main.py --service lambda,ec2
./run_monitor.sh service "lambda,ec2"

# Monitor specific regions
python3 main.py --regions us-east-1,eu-west-1

# Generate HTML report
python3 main.py --output-format html

# Run in parallel (default) or sequential mode
python3 main.py --parallel
python3 main.py --sequential
```

### 🎨 Generate Comprehensive Reports & Dashboards

```bash
# Generate interactive dashboards and reports
./scripts/generate_comprehensive_reports.sh

# Generate fresh data and create all report formats
./scripts/generate_comprehensive_reports.sh --generate-fresh --open-dashboard

# Set up automated monitoring (every 15 minutes)
./scripts/schedule_monitoring.sh setup

# Generate specific formats with custom options
./scripts/generate_comprehensive_reports.sh --formats html,pdf,excel --send-notifications
```

### Orchestrator Features

- **Centralized Control**: Single entry point for all monitors
- **Parallel Execution**: Run multiple monitors simultaneously for faster results
- **Error Handling**: Robust retry logic with exponential backoff
- **Multiple Report Formats**: JSON, CSV, and HTML reports
- **Comprehensive Logging**: Detailed logging with configurable levels
- **CLI Interface**: Rich command-line interface with help and examples
- **Configuration Management**: Uses .env files for consistent configuration

### Command Line Options

```bash
AWS Service Monitor Orchestrator

Options:
  --service SERVICE     Specific service(s) to monitor (comma-separated)
  --regions REGIONS     AWS regions to monitor (comma-separated)
  --profile PROFILE     AWS profile to use
  --parallel           Run monitors in parallel (default)
  --sequential         Run monitors sequentially
  --output-dir DIR     Output directory for reports (default: reports)
  --output-format FORMAT  Output format: json, csv, html, or all (default: all)
  --log-level LEVEL    Log level: DEBUG, INFO, WARNING, ERROR, CRITICAL
  --include-metrics    Include CloudWatch metrics in monitoring

Examples:
  python3 main.py                           # Run all monitors
  python3 main.py --service lambda          # Run only Lambda monitor
  python3 main.py --service ec2,ecs         # Run specific monitors
  python3 main.py --regions us-east-1       # Monitor specific region
  python3 main.py --parallel                # Run monitors in parallel
  python3 main.py --output-dir /tmp/reports # Custom output directory
```

### Convenience Script

The `run_monitor.sh` bash script provides additional convenience commands:

```bash
# Run all monitors
./run_monitor.sh all

# Run specific service
./run_monitor.sh service lambda

# Quick monitoring (essential services only)
./run_monitor.sh quick

# Full monitoring with all metrics
./run_monitor.sh full

# With additional options
./run_monitor.sh all --regions us-east-1 --format html

# Dry run to see what would be executed
./run_monitor.sh all --dry-run
```

### Report Generation

The orchestrator generates comprehensive reports in multiple formats:

#### HTML Report
- Interactive web-based report with styling
- Summary dashboard with metrics
- Service-specific details with success/failure indicators
- Easy to share and view in browsers

#### JSON Report
- Complete structured data export
- Programmatically accessible results
- Includes metadata and execution details

#### CSV Report
- Tabular summary of monitoring results
- Service status and basic metrics
- Easy import into spreadsheet applications

### Error Handling and Retry Logic

- **Automatic Retries**: Failed operations are retried with exponential backoff
- **Partial Success**: Orchestrator continues even if some monitors fail
- **Detailed Error Reporting**: Comprehensive error information in reports
- **Graceful Degradation**: Service failures don't stop the entire process

## Usage

The orchestrator is the recommended way to run monitors, but each service also has its own monitoring script in the respective directories:

### Infrastructure Services
- `monitors/ec2/` - EC2 instance monitoring
- `monitors/rds/` - RDS database monitoring
- `monitors/s3/` - S3 bucket monitoring
- `monitors/vpc/` - VPC and networking monitoring
- `monitors/route53/` - Route53 DNS monitoring
- `monitors/amplify/` - Amplify app monitoring
- `monitors/iam/` - IAM resource monitoring

### Serverless Services
- `monitors/lambda/` - Lambda function monitoring
- `monitors/batch/` - AWS Batch compute environment monitoring
- `monitors/sqs/` - SQS queue monitoring

### Container Services
- `monitors/ecs/` - ECS cluster monitoring
- `monitors/ecr/` - ECR repository monitoring
- `monitors/eks/` - EKS cluster monitoring

### Database Services
- `monitors/dynamodb/` - DynamoDB table monitoring
- `monitors/aurora_sql/` - Aurora MySQL/PostgreSQL monitoring
- `monitors/aurora_nosql/` - Aurora NoSQL monitoring

### Application Services
- `monitors/apprunner/` - App Runner service monitoring

### Example Usage

```python
from example_monitor import ExampleEC2Monitor

# Initialize monitor
monitor = ExampleEC2Monitor(region='us-east-1')

# Run monitoring
monitor.run()
```

## Output Formats

### JSON Output (default)
```json
{
  "timestamp": "2024-01-01T12:00:00+00:00",
  "service": "EC2",
  "region": "us-east-1",
  "data": [...]
}
```

### CSV Output
Set `OUTPUT_FORMAT=csv` in your `.env` file for tabular output.

## Serverless Monitoring Scripts

### Quick Start

Run all serverless monitors with default settings:
```bash
./run_serverless_monitors.sh
```

Run specific serverless service monitors:
```bash
# Lambda only
./run_lambda_monitor.sh

# Lambda with specific regions
./run_lambda_monitor.sh -r us-east-1,us-west-2

# All serverless services with quick preset
./run_serverless_monitors.sh --preset quick

# Production monitoring with 7 days of metrics
./run_serverless_monitors.sh --preset production
```

### Lambda Monitor
Comprehensive monitoring for Lambda functions across regions:
- Function configurations and resource allocations
- Performance metrics (invocations, errors, duration)
- Memory usage and timeout analysis
- Event source mappings and triggers
- VPC configuration and environment variables
- Cold start analysis and optimization insights

### Batch Monitor
Monitoring for AWS Batch compute environments and jobs:
- Compute environment capacity and scaling
- Job queue status and throughput
- Job definitions and container configurations
- Active job monitoring and execution metrics
- Resource utilization and cost optimization
- EKS and Fargate integration monitoring

### SQS Monitor
Comprehensive SQS queue monitoring:
- Message counts and processing metrics
- Dead letter queue analysis
- Queue configuration and retention policies
- Performance metrics and throughput analysis
- FIFO vs standard queue comparisons
- Polling efficiency and cost optimization

### Available Presets
- **quick**: Fast scan without metrics or detailed configuration
- **production**: Standard monitoring with 7 days of metrics
- **deep-analysis**: Comprehensive analysis with 30 days of metrics
- **cost-analysis**: Focus on resource allocation and usage patterns

## Infrastructure Monitoring

### Quick Start

Run all infrastructure monitors:
```bash
./scripts/monitor_aws.sh infrastructure
```

Run specific infrastructure monitors:
```bash
# VPC monitoring
./scripts/monitor_aws.sh vpc --regions us-east-1 us-west-2

# Route53 DNS monitoring
./scripts/monitor_aws.sh route53 --no-records

# Amplify application monitoring
./scripts/monitor_aws.sh amplify --regions us-east-1
```

### VPC Monitor
Comprehensive monitoring for VPC infrastructure:
- VPC configurations and CIDR blocks
- Subnet monitoring with availability zones
- Security group rules analysis
- Route table and routing configuration
- Network ACL monitoring
- NAT/Internet gateway status
- VPC endpoints and connectivity
- Network performance and optimization insights

### Route53 Monitor
DNS monitoring and management:
- Hosted zone configurations
- DNS record counts and types
- Record set configurations (A, CNAME, MX, etc.)
- Health check monitoring
- DNS query performance
- Domain registration status
- Route53 resolver configurations

### Amplify Monitor
Amplify application and deployment monitoring:
- Application status and configurations
- Branch monitoring and build status
- Custom domain and SSL certificate management
- Backend environment monitoring
- Build job history and performance
- Deployment metrics and rollback tracking
- Performance optimization insights

## Error Handling

The base monitor includes comprehensive error handling:
- AWS client errors are caught and formatted
- Retry logic with exponential backoff
- Detailed logging for debugging
- Graceful degradation on service failures

## Logs

Logs are stored in the `logs/` directory and can be configured via environment variables.

## Testing

### Running Tests

The project includes comprehensive unit and integration tests:

```bash
# Run all tests with coverage
./scripts/run_tests.sh

# Run only unit tests
./scripts/run_tests.sh --unit-only

# Run with verbose output
./scripts/run_tests.sh --verbose

# Clean and run tests in parallel
./scripts/run_tests.sh --clean --parallel
```

### Test Categories

- **Unit Tests**: Test individual components without AWS connectivity
- **Integration Tests**: Test orchestrator and multi-service interactions
- **Legacy Tests**: Existing test scripts for backward compatibility

### Test Structure

```
tests/
├── __init__.py
├── test_base_monitor.py      # BaseMonitor unit tests
├── test_lambda_monitor.py    # Lambda monitor unit tests
├── test_orchestrator_integration.py  # Integration tests
└── ...
```

### Coverage Reports

Test coverage reports are generated in multiple formats:
- HTML report: `coverage/html/index.html`
- XML report: `coverage/coverage.xml`
- Terminal summary during test execution

## Documentation

### Available Documentation

- **[Reporting & Alerting Guide](docs/REPORTING_AND_ALERTING.md)**: 🆕 Complete guide to advanced reporting features
- **[Output Formats](docs/OUTPUT_FORMATS.md)**: Detailed documentation of all service monitor output formats
- **[Troubleshooting Guide](docs/TROUBLESHOOTING.md)**: Common issues and solutions
- **[Script Examples](SCRIPT_EXAMPLES.md)**: Usage examples for all monitoring scripts
- **[Serverless Summary](SERVERLESS_MONITORS_SUMMARY.md)**: Overview of serverless service monitoring

### Service Monitor Output Formats

Each service monitor outputs structured data with consistent formatting:

```json
{
  "timestamp": "2024-01-01T12:00:00+00:00",
  "service": "lambda",
  "monitoring_scope": {
    "regions_monitored": ["us-east-1", "us-west-2"],
    "include_metrics": true,
    "include_configuration": true
  },
  "summary": {
    "total_resources": 42,
    "resource_statistics": {...}
  },
  "region_summaries": {...},
  "resources": [...]
}
```

See [Output Formats Documentation](docs/OUTPUT_FORMATS.md) for complete details.

## Troubleshooting

### Quick Diagnostics

```bash
# Test AWS connectivity
aws sts get-caller-identity

# Check Python environment
python3 --version
pip3 list | grep boto3

# Validate configuration
cat .env | grep -v "^#" | grep -v "^$"

# Test basic monitoring
python3 main.py --service lambda --dry-run
```

### Common Issues

1. **Access Denied Errors**
   - Check IAM permissions
   - Verify AWS credentials
   - Ensure correct AWS profile

2. **Network Connectivity**
   - Test HTTPS connectivity
   - Check proxy settings
   - Verify DNS resolution

3. **Module Import Errors**
   - Run `./setup.sh` to install dependencies
   - Check Python path configuration
   - Verify virtual environment activation

For detailed troubleshooting, see the [Troubleshooting Guide](docs/TROUBLESHOOTING.md).

## Configuration Reference

### Environment Variables

The monitoring system uses environment variables for configuration. Copy `.env.example` to `.env` and customize:

```bash
# Copy example configuration
cp .env.example .env

# Edit configuration
nano .env
```

### Key Configuration Options

| Variable | Description | Default |
|----------|-------------|---------|
| `AWS_REGION` | Primary AWS region | `us-east-1` |
| `AWS_PROFILE` | AWS credential profile | `default` |
| `OUTPUT_FORMAT` | Output format (json/csv/html/all) | `json` |
| `LOG_LEVEL` | Logging level | `INFO` |
| `PARALLEL_EXECUTION` | Enable parallel processing | `true` |
| `INCLUDE_METRICS` | Include CloudWatch metrics | `true` |
| `METRICS_DAYS` | Days of metrics to retrieve | `7` |

### IAM Permissions

Minimum IAM permissions required:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "lambda:ListFunctions",
        "lambda:GetFunction",
        "ec2:DescribeInstances",
        "ec2:DescribeRegions",
        "ecs:ListClusters",
        "dynamodb:ListTables",
        "sqs:ListQueues",
        "cloudwatch:GetMetricStatistics"
      ],
      "Resource": "*"
    }
  ]
}
```

## Development

### Setting Up Development Environment

```bash
# Clone repository
git clone <repository-url>
cd aws-service-monitor

# Setup development environment
./setup.sh --dev

# Install development dependencies
pip3 install pytest pytest-cov pytest-html

# Run tests
./scripts/run_tests.sh
```

### Adding New Service Monitors

1. **Create Monitor Class**:
   ```python
   from base_monitor import BaseMonitor
   
   class NewServiceMonitor(BaseMonitor):
       def __init__(self, region=None, profile=None):
           super().__init__('new-service', region=region, profile=profile)
       
       def run(self, **kwargs):
           # Implementation here
           pass
   ```

2. **Add to Orchestrator**:
   Update `main.py` to include the new monitor in `available_monitors`.

3. **Create Tests**:
   Add unit tests in `tests/test_new_service_monitor.py`.

4. **Documentation**:
   Update output format documentation in `docs/OUTPUT_FORMATS.md`.

### Code Style

- Follow PEP 8 Python style guidelines
- Use type hints where applicable
- Include comprehensive docstrings
- Write unit tests for all new functionality

## Performance Optimization

### Parallel Processing

```bash
# Enable parallel execution (default)
python3 main.py --parallel

# Control thread count
echo "MAX_THREADS=10" >> .env
```

### Region Optimization

```bash
# Monitor specific regions only
python3 main.py --regions us-east-1,us-west-2

# Skip empty regions
echo "SKIP_EMPTY_REGIONS=true" >> .env
```

### Metrics Configuration

```bash
# Disable metrics for faster execution
python3 main.py --no-metrics

# Reduce metrics timeframe
python3 main.py --metrics-days 1
```

## Security Considerations

### Credential Management

- Use AWS profiles instead of hardcoded credentials
- Rotate credentials regularly
- Use IAM roles when running in AWS environments
- Never commit credentials to version control

### Network Security

- Configure VPC endpoints for private subnet access
- Use HTTPS for all API calls
- Implement proper firewall rules
- Consider using AWS PrivateLink

### Data Handling

- Sanitize output before sharing
- Remove sensitive information from logs
- Implement data retention policies
- Consider encryption for stored reports

## API Rate Limits

### Managing API Calls

```bash
# Increase retry configuration
echo "MAX_RETRIES=5" >> .env
echo "RETRY_DELAY=2" >> .env

# Add delays between operations
echo "API_DELAY=1" >> .env
```

### Service Limits

| Service | Default Limit | Recommendation |
|---------|---------------|----------------|
| Lambda | 1000 TPS | Use pagination |
| EC2 | 100 TPS | Batch requests |
| CloudWatch | 400 TPS | Limit metrics |

## Deployment

### Container Deployment

```dockerfile
FROM python:3.9-slim

WORKDIR /app
COPY requirements.txt .
RUN pip install -r requirements.txt

COPY . .
CMD ["python3", "main.py"]
```

### Scheduled Execution

```bash
# Add to crontab for daily execution
echo "0 6 * * * /path/to/aws-service-monitor/run_all_monitors.sh" | crontab -

# Or use systemd timer
sudo systemctl enable aws-monitor.timer
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes with tests
4. Run the test suite
5. Submit a pull request

### Contribution Guidelines

- Follow existing code patterns
- Add tests for new functionality
- Update documentation
- Follow semantic versioning
- Write clear commit messages

## License

This project is available under the MIT License. See LICENSE file for details.

## Contributors

Alex Colls
