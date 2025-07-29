# AWS Service Monitor - Bash Scripts Usage Examples

This document provides practical examples of how to use the four main bash scripts in the AWS Service Monitor project.

## 1. Setup Script Examples

### Basic Setup
```bash
# Standard setup with virtual environment and dependencies
./setup.sh
```

### Custom Virtual Environment
```bash
# Use a custom virtual environment name
./setup.sh --venv-name production-monitor-env
```

### Skip Virtual Environment
```bash
# Skip virtual environment creation (use system Python)
./setup.sh --skip-venv
```

### Force Reinstallation
```bash
# Force reinstallation of all dependencies
./setup.sh --force
```

### Custom Python Command
```bash
# Use a different Python executable
./setup.sh --python-cmd python3.9
```

## 2. Run Monitor Script Examples

### Basic Monitoring
```bash
# Run all monitors with default settings
./run_monitor.sh all

# Run specific service monitor
./run_monitor.sh service lambda

# Run multiple services
./run_monitor.sh service "lambda,ec2,vpc"
```

### Regional Monitoring
```bash
# Monitor specific regions
./run_monitor.sh all --regions us-east-1,eu-west-1

# Quick monitoring in specific region
./run_monitor.sh quick --regions us-west-2
```

### Output Configuration
```bash
# Generate HTML reports only
./run_monitor.sh all --format html

# Custom output directory
./run_monitor.sh all --output-dir /tmp/aws-reports

# Full monitoring with all metrics
./run_monitor.sh full --format json
```

### Execution Modes
```bash
# Sequential execution
./run_monitor.sh all --sequential

# Dry run to see what would be executed
./run_monitor.sh all --dry-run

# Debug level logging
./run_monitor.sh all --log-level DEBUG
```

## 3. Run All Monitors Script Examples

### Comprehensive Monitoring
```bash
# Default - all monitors, all regions
./run_all_monitors.sh

# Specific services with multiple regions
./run_all_monitors.sh --services lambda,ec2,rds --regions us-east-1,eu-west-1

# Production monitoring profile
./run_all_monitors.sh --profile production --output-format html
```

### Performance Optimization
```bash
# Sequential execution for stability
./run_all_monitors.sh --sequential

# Skip metrics for faster execution
./run_all_monitors.sh --no-metrics

# Quiet mode for automated scripts
./run_all_monitors.sh --quiet --output-format json
```

### Testing and Validation
```bash
# Test configuration without execution
./run_all_monitors.sh --dry-run

# Monitor specific services for testing
./run_all_monitors.sh --services lambda --regions us-east-1 --dry-run
```

## 4. Generate Reports Script Examples

### Basic Report Generation
```bash
# Generate reports from latest monitoring data
./generate_report.sh

# Generate specific format
./generate_report.sh --format html

# Open HTML report in browser automatically
./generate_report.sh --format html --open
```

### Fresh Monitoring with Reports
```bash
# Run fresh monitoring and generate reports
./generate_report.sh fresh

# Fresh monitoring for specific services
./generate_report.sh fresh --services lambda,ec2

# Fresh monitoring with custom regions and profile
./generate_report.sh fresh --regions us-east-1 --profile dev
```

### Custom Report Templates
```bash
# Executive summary template
./generate_report.sh --template summary --title "Weekly AWS Health Report"

# Detailed template with chart placeholders
./generate_report.sh --template detailed --title "Technical Deep Dive"

# Custom title and template
./generate_report.sh --template default --title "Production Environment Status"
```

### Advanced Report Processing
```bash
# Convert existing JSON to all formats
./generate_report.sh convert --input-file reports/aws_monitor_report_20240101_120000.json

# Process reports from specific directory
./generate_report.sh --input-dir old-reports --format csv

# Generate and open detailed HTML report
./generate_report.sh --format html --template detailed --open --title "Monthly Report"
```

## 5. Workflow Examples

### Daily Monitoring Workflow
```bash
# 1. Setup (run once)
./setup.sh

# 2. Daily comprehensive monitoring
./run_all_monitors.sh --profile production --output-format all

# 3. Generate executive summary
./generate_report.sh --template summary --title "Daily Health Check" --open
```

### Development Workflow
```bash
# 1. Quick setup for development
./setup.sh --venv-name dev-env

# 2. Test specific services
./run_monitor.sh service lambda --regions us-east-1 --dry-run

# 3. Run actual monitoring
./run_monitor.sh service lambda --regions us-east-1

# 4. Generate development report
./generate_report.sh --format html --template default --title "Dev Environment"
```

### CI/CD Pipeline Integration
```bash
#!/bin/bash
# CI/CD monitoring script

set -e

# Setup monitoring environment
./setup.sh --skip-venv

# Run comprehensive monitoring
./run_all_monitors.sh --profile ci-cd --quiet --output-format json

# Generate reports for artifacts
./generate_report.sh --format html --template summary --quiet

# Check if reports were generated successfully
if [ -d "reports" ] && [ "$(ls -A reports)" ]; then
    echo "Monitoring completed successfully"
    exit 0
else
    echo "Monitoring failed - no reports generated"
    exit 1
fi
```

### Emergency Response Workflow
```bash
# Quick health check across all critical services
./run_monitor.sh quick --regions us-east-1,eu-west-1 --format json

# If issues found, run detailed monitoring
./run_all_monitors.sh --services lambda,ec2,rds --no-metrics --sequential

# Generate emergency report
./generate_report.sh --format html --template detailed --title "Emergency Response Report" --open
```

## 6. Script Integration with Other Tools

### Integration with Cron
```bash
# Add to crontab for daily monitoring at 6 AM
# 0 6 * * * cd /path/to/aws-service-monitor && ./run_all_monitors.sh --quiet --profile production

# Weekly comprehensive report on Sundays at 8 AM
# 0 8 * * 0 cd /path/to/aws-service-monitor && ./generate_report.sh fresh --template detailed --title "Weekly Report"
```

### Integration with Slack/Teams
```bash
#!/bin/bash
# Monitoring with notification

./run_all_monitors.sh --quiet --output-format json

if [ $? -eq 0 ]; then
    # Success - send to Slack
    curl -X POST -H 'Content-type: application/json' \
         --data '{"text":"AWS monitoring completed successfully"}' \
         $SLACK_WEBHOOK_URL
else
    # Failure - send alert
    curl -X POST -H 'Content-type: application/json' \
         --data '{"text":"AWS monitoring failed - check logs"}' \
         $SLACK_WEBHOOK_URL
fi
```

### Integration with AWS SNS
```bash
#!/bin/bash
# Monitoring with SNS alerts

REPORT_FILE="reports/latest_report.json"

./run_all_monitors.sh --quiet --output-format json

if [ -f "$REPORT_FILE" ]; then
    SUCCESS_RATE=$(jq -r '.summary.success_rate' "$REPORT_FILE" 2>/dev/null || echo "0")
    
    if (( $(echo "$SUCCESS_RATE < 100" | bc -l) )); then
        aws sns publish \
            --topic-arn "$SNS_TOPIC_ARN" \
            --subject "AWS Monitoring Alert" \
            --message "Monitoring success rate: ${SUCCESS_RATE}%. Check reports for details."
    fi
fi
```

## 7. Troubleshooting Common Issues

### Permission Issues
```bash
# Make all scripts executable
chmod +x setup.sh run_monitor.sh run_all_monitors.sh generate_report.sh

# Fix AWS CLI permissions
aws sts get-caller-identity
```

### Python Environment Issues
```bash
# Recreate virtual environment
./setup.sh --force --venv-name fresh-env

# Check Python version
python3 --version

# Verify boto3 installation
python3 -c "import boto3; print(boto3.__version__)"
```

### AWS Configuration Issues
```bash
# Test AWS connectivity
aws sts get-caller-identity --profile default

# Update AWS credentials in config/.env
# Then test with dry run
./run_monitor.sh all --dry-run
```

These examples demonstrate the flexibility and power of the bash scripts for various monitoring scenarios and integration patterns.
