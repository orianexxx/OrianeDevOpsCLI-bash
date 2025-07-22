# AWS Service Monitor - Automation Guide

This guide covers the non-interactive mode features for automated execution, CI/CD integration, and programmatic consumption of monitoring results.

## Overview

All monitoring scripts now support comprehensive non-interactive mode for automation with the following features:

- **Command-line arguments** for automated execution
- **Proper exit codes** for CI/CD integration
- **JSON output mode** for programmatic consumption
- **Batch monitoring** of multiple services
- **Integration with existing `--non-interactive` flag pattern**

## Scripts Enhanced

- `run_monitor.sh` - Main monitoring orchestrator
- `run_all_monitors.sh` - Comprehensive monitoring of all services
- `generate_report.sh` - Report generation with automation support

## Command-Line Arguments

### Common Arguments

All enhanced scripts support these common arguments:

```bash
--non-interactive        # Run in non-interactive mode for automation
--json-output            # Output results in JSON format for programmatic consumption
--exit-codes             # Enable proper exit codes for CI/CD integration
--quiet                  # Suppress non-essential output
--batch-config FILE      # Configuration file for batch monitoring (JSON format)
```

### Monitoring-Specific Arguments

```bash
--regions REGIONS        # Comma-separated list of AWS regions
--profile PROFILE        # AWS profile to use
--services SERVICES      # Specific services to monitor (comma-separated)
--output-dir DIR         # Output directory for reports
--output-format FORMAT   # Output format: json, csv, html, or all
--parallel              # Run monitors in parallel (default)
--sequential            # Run monitors sequentially
--include-metrics       # Include CloudWatch metrics
--log-level LEVEL       # Log level: DEBUG, INFO, WARNING, ERROR, CRITICAL
```

## Exit Codes for CI/CD Integration

When `--exit-codes` is enabled, scripts return standardized exit codes:

- **0** - Success
- **1** - Success with warnings
- **2** - General error
- **3** - Monitoring failure
- **130** - Interrupted by user

### Example CI/CD Usage

```bash
#!/bin/bash
# CI/CD Pipeline Step

./run_all_monitors.sh --non-interactive --exit-codes --json-output \
    --services "lambda,ec2,ecs" \
    --regions "us-east-1,us-west-2" \
    --quiet

exit_code=$?

case $exit_code in
    0)
        echo "✅ All services healthy"
        ;;
    1)
        echo "⚠️  Some warnings detected"
        # Continue pipeline but notify team
        ;;
    2|3)
        echo "❌ Monitoring failed"
        exit 1  # Fail the pipeline
        ;;
    *)
        echo "❓ Unexpected exit code: $exit_code"
        exit 1
        ;;
esac
```

## JSON Output Mode

When `--json-output` is enabled, all log messages are formatted as JSON:

```json
{
  "level": "info",
  "message": "Starting AWS Service Monitoring",
  "timestamp": "2024-01-15T10:30:00Z"
}
```

### Parsing JSON Output

```bash
# Extract success/failure information
./run_monitor.sh all --non-interactive --json-output 2>&1 | \
    jq -r 'select(.level == "error") | .message'

# Monitor for specific events
./run_all_monitors.sh --non-interactive --json-output 2>&1 | \
    jq -r 'select(.level == "success" and (.message | contains("completed"))) | .timestamp'
```

## Batch Monitoring

### Batch Configuration File

Create a JSON configuration file for batch monitoring:

```json
{
  "services": "lambda,ec2,ecs,rds",
  "regions": "us-east-1,us-west-2,eu-west-1",
  "profile": "production",
  "output_dir": "reports/batch",
  "output_format": "json",
  "parallel": true,
  "include_metrics": true,
  "description": "Production monitoring configuration"
}
```

### Batch Execution

```bash
# Using batch configuration
./run_all_monitors.sh --batch-config config/monitoring-batch.json --non-interactive

# Batch monitoring with command-line override
./run_monitor.sh batch --services "lambda,ec2" --non-interactive --exit-codes
```

## Integration Examples

### GitHub Actions

```yaml
name: AWS Infrastructure Monitoring

on:
  schedule:
    - cron: '0 */6 * * *'  # Every 6 hours
  workflow_dispatch:

jobs:
  monitor:
    runs-on: ubuntu-latest
    steps:
    - uses: actions/checkout@v3
    
    - name: Configure AWS credentials
      uses: aws-actions/configure-aws-credentials@v2
      with:
        aws-access-key-id: ${{ secrets.AWS_ACCESS_KEY_ID }}
        aws-secret-access-key: ${{ secrets.AWS_SECRET_ACCESS_KEY }}
        aws-region: us-east-1
    
    - name: Run Monitoring
      run: |
        chmod +x aws-service-monitor/run_all_monitors.sh
        ./aws-service-monitor/run_all_monitors.sh \
          --non-interactive \
          --exit-codes \
          --json-output \
          --services "lambda,ec2,ecs" \
          --regions "us-east-1,us-west-2" \
          --quiet
    
    - name: Upload Reports
      uses: actions/upload-artifact@v3
      if: always()
      with:
        name: monitoring-reports
        path: aws-service-monitor/reports/
```

### Jenkins Pipeline

```groovy
pipeline {
    agent any
    
    triggers {
        cron('H */4 * * *')  // Every 4 hours
    }
    
    stages {
        stage('Monitor AWS Infrastructure') {
            steps {
                script {
                    sh '''
                        cd aws-service-monitor
                        ./run_all_monitors.sh \
                            --non-interactive \
                            --exit-codes \
                            --json-output \
                            --batch-config config/monitoring-batch.json \
                            --quiet
                    '''
                }
            }
        }
        
        stage('Process Results') {
            steps {
                script {
                    // Archive reports
                    archiveArtifacts artifacts: 'aws-service-monitor/reports/*', fingerprint: true
                    
                    // Parse results for notifications
                    def exitCode = sh(
                        script: 'echo $?',
                        returnStdout: true
                    ).trim() as Integer
                    
                    if (exitCode == 1) {
                        currentBuild.result = 'UNSTABLE'
                        slackSend channel: '#infrastructure', 
                                 color: 'warning', 
                                 message: "AWS monitoring completed with warnings"
                    } else if (exitCode > 1) {
                        currentBuild.result = 'FAILURE'
                        slackSend channel: '#infrastructure', 
                                 color: 'danger', 
                                 message: "AWS monitoring failed"
                    }
                }
            }
        }
    }
}
```

### Docker Integration

```bash
# Create Docker container for monitoring
docker run -it \
  -v $(pwd)/aws-service-monitor:/app \
  -v ~/.aws:/root/.aws:ro \
  -e AWS_PROFILE=production \
  ubuntu:22.04 \
  bash -c "
    cd /app && 
    ./run_all_monitors.sh \
      --non-interactive \
      --exit-codes \
      --json-output \
      --services lambda,ec2 \
      --quiet
  "
```

### Cron Job

```bash
# Add to crontab for regular monitoring
# 0 6,12,18 * * * cd /path/to/aws-service-monitor && ./run_all_monitors.sh --non-interactive --quiet --exit-codes

# More comprehensive cron with logging
0 6 * * * cd /path/to/aws-service-monitor && \
  ./run_all_monitors.sh \
    --non-interactive \
    --exit-codes \
    --json-output \
    --batch-config config/monitoring-batch.json \
    --quiet \
  >> /var/log/aws-monitoring.log 2>&1 || \
  echo "AWS Monitoring failed at $(date)" | mail -s "AWS Monitoring Alert" admin@company.com
```

## Monitoring Multiple Environments

### Environment-Specific Configurations

```bash
# Production environment
./run_all_monitors.sh \
  --batch-config config/production.json \
  --non-interactive \
  --exit-codes

# Staging environment
./run_all_monitors.sh \
  --batch-config config/staging.json \
  --non-interactive \
  --exit-codes

# Development environment
./run_all_monitors.sh \
  --batch-config config/development.json \
  --non-interactive \
  --exit-codes
```

### Multi-Environment Script

```bash
#!/bin/bash
# monitor_all_environments.sh

set -euo pipefail

ENVIRONMENTS=("production" "staging" "development")
FAILED_ENVS=()

for env in "${ENVIRONMENTS[@]}"; do
    echo "Monitoring $env environment..."
    
    if ./run_all_monitors.sh \
        --batch-config "config/${env}.json" \
        --non-interactive \
        --exit-codes \
        --quiet; then
        echo "✅ $env monitoring successful"
    else
        echo "❌ $env monitoring failed"
        FAILED_ENVS+=("$env")
    fi
done

if [ ${#FAILED_ENVS[@]} -gt 0 ]; then
    echo "Failed environments: ${FAILED_ENVS[*]}"
    exit 1
else
    echo "All environments monitored successfully"
    exit 0
fi
```

## Report Generation Automation

### Automated Report Generation

```bash
# Generate reports from existing monitoring data
./generate_report.sh \
  --non-interactive \
  --format html \
  --template summary \
  --title "Daily Infrastructure Report" \
  --quiet

# Fresh monitoring with immediate report generation  
./generate_report.sh fresh \
  --services "lambda,ec2" \
  --regions "us-east-1" \
  --non-interactive \
  --format all \
  --quiet
```

### Scheduled Reports

```bash
#!/bin/bash
# daily_report.sh

# Generate comprehensive daily report
./generate_report.sh fresh \
  --non-interactive \
  --exit-codes \
  --format html \
  --template detailed \
  --title "Daily Infrastructure Report - $(date +%Y-%m-%d)" \
  --output-dir "reports/daily" \
  --services "lambda,ec2,ecs,rds" \
  --regions "us-east-1,us-west-2" \
  --quiet

if [ $? -eq 0 ]; then
    echo "Daily report generated successfully"
    # Send email notification with report
    # aws ses send-email ...
else
    echo "Daily report generation failed"
    exit 1
fi
```

## Error Handling and Logging

### Log Aggregation

```bash
# Structured logging for analysis
./run_all_monitors.sh \
  --non-interactive \
  --json-output \
  --quiet \
  2>&1 | tee monitoring.json | \
  jq -r 'select(.level == "error")'
```

### Monitoring Script Health

```bash
#!/bin/bash
# health_check.sh

# Test monitoring system itself
if timeout 300 ./run_monitor.sh quick \
    --non-interactive \
    --exit-codes \
    --quiet; then
    echo "Monitoring system healthy"
    exit 0
else
    echo "Monitoring system unhealthy"
    # Alert operations team
    exit 1
fi
```

## Best Practices

1. **Use batch configuration files** for consistent monitoring across environments
2. **Enable exit codes** in CI/CD pipelines for proper error handling
3. **Combine quiet and json-output** for clean programmatic consumption
4. **Set appropriate timeouts** to prevent hanging in automation
5. **Archive reports** with timestamps for historical analysis
6. **Monitor the monitoring** - ensure scripts themselves are healthy
7. **Use environment-specific configurations** for different deployment stages
8. **Implement proper error handling** and alerting mechanisms

## Troubleshooting

### Common Issues

1. **Permissions**: Ensure AWS credentials have required permissions
2. **Timeouts**: Increase timeout values for large-scale monitoring
3. **Dependencies**: Verify Python3, jq, and AWS CLI are installed
4. **Network**: Check connectivity to AWS APIs
5. **Configuration**: Validate JSON configuration file syntax

### Debug Mode

```bash
# Enable debug logging for troubleshooting
DEBUG=true ./run_all_monitors.sh \
  --non-interactive \
  --json-output \
  --log-level DEBUG
```

This automation guide provides comprehensive coverage for implementing AWS service monitoring in automated environments with proper CI/CD integration and programmatic result consumption.
