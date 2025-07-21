# AWS Service Monitor

A comprehensive monitoring solution for AWS services including EC2, RDS, S3, Lambda, and more.

## Features

- Real-time monitoring of AWS services
- Customizable alerts and notifications
- Support for multiple output formats (JSON, CSV)
- Configurable monitoring intervals
- Integration with CloudWatch metrics
- Base monitoring class for easy extension
- Environment-based configuration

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

## Setup

Run the setup script to install dependencies and configure the monitoring environment:

```bash
./setup.sh
```

Ensure you have Python 3 and the required dependencies installed:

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

## Usage

Each service has its own monitoring script in the respective directories:

- `monitors/ec2/` - EC2 instance monitoring
- `monitors/rds/` - RDS database monitoring
- `monitors/s3/` - S3 bucket monitoring
- `monitors/lambda/` - Lambda function monitoring
- And more...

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

## Error Handling

The base monitor includes comprehensive error handling:
- AWS client errors are caught and formatted
- Retry logic with exponential backoff
- Detailed logging for debugging
- Graceful degradation on service failures

## Logs

Logs are stored in the `logs/` directory and can be configured via environment variables.

## Contributors

Alex Colls
