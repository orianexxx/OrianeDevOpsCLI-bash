# Comprehensive AWS Monitoring Center

A unified interface for AWS service monitoring, reporting, scheduling, and alerting that integrates with the existing AWS monitoring infrastructure.

## Features

### 🎯 Service Monitoring
- **17+ AWS Services**: Monitor EC2, Lambda, RDS, S3, VPC, Route53, IAM, Amplify, Batch, SQS, ECS, ECR, EKS, DynamoDB, Aurora, and App Runner
- **Multi-Region Support**: Monitor services across multiple AWS regions simultaneously
- **Service Selection**: Choose specific services or use predefined sets (All Services, Quick Check, Custom)

### 📊 Report Generation
- **Multiple Formats**: HTML dashboards, CSV exports, JSON data, or all formats
- **Interactive Dashboards**: Comprehensive, executive, operational, and security-focused templates
- **Custom Reports**: Trend analysis, cost breakdown, alert summaries, resource inventories
- **Real-time Generation**: Generate reports on-demand with current data

### ⏰ Scheduled Monitoring
- **Automated Execution**: Set up cron-based scheduled monitoring
- **Predefined Templates**: Every 15 minutes, hourly, every 4 hours, daily, weekly
- **Custom Scheduling**: Define custom cron expressions for specific needs
- **Background Processing**: Automated report generation and alerting

### 🔔 Alerting System
- **Multiple Channels**: Email, Slack webhooks, AWS SNS notifications
- **Configurable Thresholds**: CPU, memory, disk usage, and error rate alerts
- **Alert Templates**: Basic, security, cost optimization, and performance templates
- **Test Functionality**: Verify notification systems before deployment

### 📈 Historical Analysis
- **Trend Tracking**: Analyze service usage patterns over time
- **Resource Growth**: Monitor scaling patterns and resource changes
- **Comparative Analysis**: Compare different time periods, regions, or services
- **Data Export**: Export trend data for external analysis

### 🎛️ Advanced Configuration
- **Performance Tuning**: Optimize monitoring execution and resource usage
- **Multi-Account Support**: Configure cross-account monitoring
- **Security Settings**: Enhanced security monitoring parameters
- **Integration Support**: Datadog, New Relic, Splunk, and custom webhooks

## Quick Start

1. **Launch the monitoring center:**
   ```bash
   ./comprehensive-monitor.sh
   ```

2. **Select services to monitor:**
   - Choose "Service Monitoring" from the main menu
   - Select AWS services (individual, all services, or quick check)

3. **Choose target regions:**
   - Select specific regions or use predefined sets (US only, EU only, etc.)

4. **Generate reports:**
   - Choose "Report Generation" 
   - Select format (HTML, CSV, JSON, or all)

## Usage Examples

### Basic Monitoring
```bash
# Interactive menu-driven interface
./comprehensive-monitor.sh

# Quick health check of essential services
# Service Monitoring → Quick Check → All Formats
```

### Scheduled Monitoring
```bash
# Set up daily scheduled reports
# Schedule Management → Setup → Daily template

# Configure hourly monitoring
# Schedule Management → Setup → Hourly template
```

### Alerting Setup
```bash
# Configure email notifications
# Alerting Configuration → Email Notifications

# Set up Slack integration
# Alerting Configuration → Slack Integration
```

### Historical Analysis
```bash
# Analyze cost trends
# Historical Analysis → Cost Trend Analysis

# Track resource growth
# Historical Analysis → Resource Growth
```

## Configuration

### Environment Variables
The script uses the project's `.env` file for configuration:

```bash
# AWS Configuration
AWS_REGION=us-east-1
AWS_PROFILE=default

# Alerting Configuration
ALERT_EMAIL=admin@example.com
ALERT_SNS_TOPIC=arn:aws:sns:region:account:topic
SLACK_WEBHOOK_URL=https://hooks.slack.com/services/...

# Performance Settings
PARALLEL_EXECUTION=true
ENABLE_METRICS=true
MAX_CONCURRENT_REGIONS=5
```

### Alert Thresholds
```bash
# Default Alert Thresholds
ALERT_CPU_THRESHOLD=80          # CPU usage %
ALERT_MEMORY_THRESHOLD=85       # Memory usage %
ALERT_DISK_THRESHOLD=90         # Disk usage %
ALERT_ERROR_THRESHOLD=5         # Error rate %
```

## Menu Structure

```
Main Menu
├── Service Monitoring
│   ├── AWS Service Selection (17+ services)
│   ├── Region Selection (15+ regions)
│   └── Execution Options
├── Report Generation
│   ├── HTML Dashboard
│   ├── CSV Export
│   ├── JSON Data
│   ├── Custom Dashboard
│   ├── Trend Report
│   ├── Cost Analysis
│   ├── Alert Report
│   ├── Resource Inventory
│   └── Quick Report
├── Schedule Management
│   ├── Setup Scheduling
│   ├── View Status
│   ├── Modify Schedule
│   ├── Test Schedule
│   └── View Logs
├── Alerting Configuration
│   ├── Configure Alerts
│   ├── Email Notifications
│   ├── Slack Integration
│   ├── SNS Notifications
│   ├── Alert Filters
│   ├── Test Notifications
│   └── Alert Templates
├── Historical Analysis
│   ├── Trend Analysis
│   ├── Cost Trends
│   ├── Resource Growth
│   ├── Performance Trends
│   ├── Comparative Analysis
│   └── Export Data
└── Advanced Options
    ├── Global Settings
    ├── Performance Tuning
    ├── Security Configuration
    ├── Multi-Account Setup
    ├── Custom Metrics
    ├── Integration Settings
    └── Debug Options
```

## Prerequisites

- AWS CLI installed and configured
- Python 3.8+ with required dependencies
- Monitoring wrapper script (`aws-monitor-wrapper.sh`)
- Access to AWS services for monitoring

## Integration

This script integrates with:
- **AWS Monitor Wrapper**: Executes the underlying Python monitoring system
- **Schedule Script**: Manages cron-based automation
- **Dashboard Generator**: Creates interactive HTML reports
- **Alerting System**: Handles notifications and alerts
- **Historical Analyzer**: Performs trend analysis

## Output Files

Generated reports are saved to the configured output directory:
- `aws_monitor_report_YYYYMMDD_HHMMSS.json` - JSON data
- `aws_monitor_report_YYYYMMDD_HHMMSS.csv` - CSV export
- `aws_dashboard_YYYYMMDD_HHMMSS.html` - HTML dashboard
- `trend_data_export_YYYYMMDD_HHMMSS.csv` - Historical trends
- `monitoring_config_export_YYYYMMDD_HHMMSS.json` - Configuration backup

## Support

- **System Status**: Check prerequisite availability and configuration
- **Help Documentation**: Built-in comprehensive help system
- **Debug Mode**: Enable detailed logging for troubleshooting
- **Dry Run**: Test configurations without execution

## Contributors

Alex Colls

---

*This comprehensive monitoring center provides enterprise-grade AWS monitoring capabilities with an intuitive menu-driven interface.*
