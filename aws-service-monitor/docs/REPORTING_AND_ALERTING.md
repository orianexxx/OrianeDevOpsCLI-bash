# AWS Service Monitor - Reporting and Alerting Features

## Overview

The AWS Service Monitor now includes comprehensive reporting and alerting capabilities that provide advanced analytics, beautiful visualizations, multi-format exports, threshold-based alerting, and historical trend analysis.

## Features

### 🎨 Interactive HTML Dashboards
- **Beautiful, responsive design** with modern CSS and interactive JavaScript
- **Real-time charts and graphs** using Chart.js
- **Cost analysis visualizations** with breakdown by service
- **System health indicators** with color-coded status
- **Service-specific metrics** with expandable details
- **Multiple dashboard templates**: comprehensive, summary, detailed

### 📊 Multi-Format Export System
- **Supported formats**: JSON, CSV, Excel, PDF, XML, YAML, Markdown
- **Batch export capabilities** to multiple formats simultaneously
- **Configurable export options** with metadata inclusion
- **Password-protected exports** for sensitive data
- **Compressed outputs** for large datasets
- **Custom templates** for different report types

### 🚨 Threshold-Based Alerting
- **Multiple notification channels**: Email, Slack, Microsoft Teams, SNS
- **Configurable thresholds** for various metrics
- **Service-specific alerts** for Lambda, EC2, DynamoDB, etc.
- **Cost threshold monitoring** with budget alerts
- **Smart alert aggregation** to prevent spam
- **Rich HTML email templates** with actionable insights

### 📈 Historical Data Analysis
- **SQLite database storage** for efficient querying
- **Trend analysis** with statistical significance
- **Period comparisons** (week-over-week, month-over-month)
- **Service reliability tracking** over time
- **Performance degradation detection**
- **Automated insights generation**
- **Data retention management**

### ⏰ Scheduled Monitoring
- **Cron integration** for automated execution
- **Flexible scheduling** with standard cron expressions
- **Automated cleanup** of old reports and logs
- **Error handling and retry logic**
- **Failure notifications** when monitoring fails
- **Resource usage optimization**

## Quick Start

### 1. Generate Comprehensive Reports

Run the comprehensive reporting script to generate all types of reports:

```bash
# Generate reports from latest monitoring data
./scripts/generate_comprehensive_reports.sh

# Generate fresh monitoring data and create reports
./scripts/generate_comprehensive_reports.sh --generate-fresh

# Open dashboard in browser after generation
./scripts/generate_comprehensive_reports.sh --open-dashboard

# Generate specific formats only
./scripts/generate_comprehensive_reports.sh --formats html,pdf

# Include notifications
./scripts/generate_comprehensive_reports.sh --send-notifications
```

### 2. Set Up Scheduled Monitoring

Configure automated monitoring with cron:

```bash
# Set up monitoring every 15 minutes
./scripts/schedule_monitoring.sh setup --schedule "*/15 * * * *"

# Set up hourly monitoring with specific services
./scripts/schedule_monitoring.sh setup \
  --schedule "0 * * * *" \
  --services "lambda,ec2,dynamodb" \
  --regions "us-east-1,eu-west-1"

# Check scheduling status
./scripts/schedule_monitoring.sh status

# View recent logs
./scripts/schedule_monitoring.sh logs

# Remove scheduled monitoring
./scripts/schedule_monitoring.sh remove
```

### 3. Configure Alerting

Set up alerting in your `.env` file:

```bash
# Alert thresholds
ALERT_THRESHOLD=80.0
ALERT_EXECUTION_TIME_THRESHOLD=300
ALERT_FAILED_SERVICES_THRESHOLD=1
ALERT_COST_THRESHOLD=1000.0

# Email notifications
ALERT_EMAIL=admin@example.com
SMTP_SERVER=smtp.gmail.com
SMTP_PORT=587
SMTP_USERNAME=your-email@gmail.com
SMTP_PASSWORD=your-app-password

# Slack notifications
SLACK_WEBHOOK_URL=https://hooks.slack.com/services/YOUR/SLACK/WEBHOOK

# SNS notifications
ALERT_SNS_TOPIC=arn:aws:sns:us-east-1:123456789012:aws-monitor-alerts

# Teams notifications
TEAMS_WEBHOOK_URL=https://outlook.office.com/webhook/YOUR/TEAMS/WEBHOOK
```

## Components

### Dashboard Generator (`reporting/dashboard_generator.py`)

Creates interactive HTML dashboards with:
- Modern, responsive design
- Interactive charts and visualizations
- Cost analysis with service breakdown
- Real-time health indicators
- Service-specific metrics
- Multiple template options

**Usage:**
```python
from reporting.dashboard_generator import DashboardGenerator

generator = DashboardGenerator("output/directory")
dashboard_path = generator.generate_dashboard(
    data=monitoring_data,
    template_type="comprehensive",
    include_cost_analysis=True,
    include_charts=True
)
```

### Export Manager (`reporting/export_manager.py`)

Handles multi-format export capabilities:
- JSON, CSV, Excel, PDF, XML, YAML, Markdown
- Batch export to multiple formats
- Configurable export options
- Password protection and compression
- Custom templates and styling

**Usage:**
```python
from reporting.export_manager import ExportManager, ExportOptions

manager = ExportManager("exports/directory")
options = ExportOptions(
    include_metadata=True,
    compress_output=True,
    custom_title="Custom Report Title"
)

# Single format export
file_path = manager.export_data(data, "pdf", options=options)

# Batch export
results = manager.batch_export(data, ["json", "csv", "excel"], options=options)
```

### Alerting System (`reporting/alerting.py`)

Provides threshold-based alerting:
- Multiple notification channels
- Configurable thresholds
- Service-specific alerts
- Smart alert aggregation
- Rich notification templates

**Usage:**
```python
from reporting.alerting import AlertingSystem

alerting = AlertingSystem()
alerts = alerting.analyze_and_alert(monitoring_data)

# Test notification channels
results = alerting.test_notification_channels()
```

### Historical Analyzer (`reporting/historical_analyzer.py`)

Manages historical data and trend analysis:
- SQLite database for efficient storage
- Trend analysis with statistical methods
- Period comparisons
- Service reliability tracking
- Automated insights generation

**Usage:**
```python
from reporting.historical_analyzer import HistoricalAnalyzer

analyzer = HistoricalAnalyzer("historical_data")

# Store monitoring data
record_id = analyzer.store_monitoring_data(data)

# Get trend analysis
trend = analyzer.get_trend_analysis("success_rate", days=30)

# Generate historical report
report = analyzer.generate_historical_report(days=30)
```

## Configuration

### Environment Variables

Configure alerting and reporting in your `.env` file:

```bash
# Alerting Configuration
ALERT_THRESHOLD=80.0
ALERT_EXECUTION_TIME_THRESHOLD=300.0
ALERT_FAILED_SERVICES_THRESHOLD=1
ALERT_COST_THRESHOLD=1000.0

# Email Configuration
ALERT_EMAIL=admin@example.com
SMTP_SERVER=smtp.gmail.com
SMTP_PORT=587
SMTP_USERNAME=your-email@gmail.com
SMTP_PASSWORD=your-app-password
SMTP_USE_TLS=true

# Slack Configuration
SLACK_WEBHOOK_URL=https://hooks.slack.com/services/YOUR/SLACK/WEBHOOK

# SNS Configuration
ALERT_SNS_TOPIC=arn:aws:sns:region:account:topic-name

# Teams Configuration
TEAMS_WEBHOOK_URL=https://outlook.office.com/webhook/YOUR/TEAMS/WEBHOOK

# Output Configuration
OUTPUT_FORMAT=json
OUTPUT_DIR=./reports

# Historical Data Configuration
LOG_RETENTION_DAYS=30
REPORT_RETENTION_DAYS=90

# Performance Configuration
MAX_CONCURRENT_REGIONS=5
PARALLEL_EXECUTION=true
```

### Threshold Configuration

Customize alert thresholds for different metrics:

```bash
# System-wide thresholds
ALERT_THRESHOLD=80.0                    # Success rate threshold
ALERT_EXECUTION_TIME_THRESHOLD=300.0    # Execution time in seconds
ALERT_FAILED_SERVICES_THRESHOLD=1       # Number of failed services
ALERT_COST_THRESHOLD=1000.0            # Monthly cost threshold

# Service-specific thresholds
LAMBDA_ERROR_RATE_THRESHOLD=5.0         # Lambda error rate %
LAMBDA_MEMORY_THRESHOLD=90.0            # Memory usage %
EC2_CPU_THRESHOLD=85.0                  # CPU utilization %
DYNAMODB_THROTTLING_THRESHOLD=0         # Throttled requests count
```

## Output Files

The reporting system generates various types of output files:

### Dashboard Files
- `aws_dashboard_YYYYMMDD_HHMMSS.html` - Interactive HTML dashboard
- Includes embedded CSS, JavaScript, and charts
- Self-contained file that works offline

### Export Files
- `aws_monitor_comprehensive_YYYYMMDD_HHMMSS.json` - Complete JSON export
- `aws_monitor_comprehensive_YYYYMMDD_HHMMSS.csv` - CSV summary
- `aws_monitor_comprehensive_YYYYMMDD_HHMMSS.xlsx` - Excel workbook with multiple sheets
- `aws_monitor_comprehensive_YYYYMMDD_HHMMSS.pdf` - Formatted PDF report
- `aws_monitor_comprehensive_YYYYMMDD_HHMMSS.md` - Markdown documentation

### Historical Files
- `historical_analysis_YYYYMMDD_HHMMSS.json` - Historical trend analysis
- `monitoring_history.db` - SQLite database with historical metrics
- `historical_data_YYYYMMDD_HHMMSS.csv` - Exported historical data

### Log Files
- `monitoring_YYYYMMDD_HHMMSS.log` - Detailed execution logs
- `monitoring_errors.log` - Error-specific logs
- `cron.log` - Scheduled execution logs

## Scheduled Monitoring

### Setup

Configure automated monitoring with the scheduling script:

```bash
# Basic setup (every 15 minutes)
./scripts/schedule_monitoring.sh setup

# Custom schedule (every 2 hours)
./scripts/schedule_monitoring.sh setup --schedule "0 */2 * * *"

# Specific services and regions
./scripts/schedule_monitoring.sh setup \
  --schedule "*/30 * * * *" \
  --services "lambda,ec2,rds" \
  --regions "us-east-1,eu-west-1" \
  --enable-alerts \
  --enable-dashboard
```

### Management

```bash
# Check status
./scripts/schedule_monitoring.sh status

# View recent logs
./scripts/schedule_monitoring.sh logs

# Run manually (for testing)
./scripts/schedule_monitoring.sh run

# Remove scheduling
./scripts/schedule_monitoring.sh remove
```

### Schedule Examples

```bash
# Every 15 minutes
"*/15 * * * *"

# Every hour
"0 * * * *"

# Every 2 hours during business hours (9 AM - 5 PM)
"0 9-17/2 * * 1-5"

# Daily at midnight
"0 0 * * *"

# Weekly on Sunday at 2 AM
"0 2 * * 0"

# Monthly on the 1st at 3 AM
"0 3 1 * *"
```

## Alert Types

### System-Level Alerts
- **Success Rate Below Threshold**: When overall success rate drops
- **High Execution Time**: When monitoring takes too long
- **Multiple Service Failures**: When several services fail simultaneously
- **Cost Threshold Exceeded**: When estimated costs exceed limits

### Service-Specific Alerts
- **Lambda High Error Rate**: Functions with >5% error rate
- **Lambda High Memory Usage**: Functions using >90% memory
- **EC2 High CPU**: Instances with >85% CPU utilization
- **DynamoDB Throttling**: Tables experiencing throttled requests
- **Underutilized Resources**: Resources with very low usage

## Dashboard Features

### Interactive Elements
- **Expandable service details** with raw data viewing
- **Clickable charts** for detailed analysis
- **Responsive design** that works on mobile devices
- **Auto-refresh option** for real-time monitoring
- **Keyboard shortcuts** for power users

### Visualization Types
- **Doughnut charts** for success/failure ratios
- **Bar charts** for service distribution
- **Progress bars** for utilization metrics
- **Heat maps** for multi-dimensional data
- **Time series** for historical trends

### Cost Analysis
- **Service cost breakdown** with detailed estimates
- **Monthly projections** based on current usage
- **Optimization recommendations** for cost reduction
- **Budget threshold warnings**
- **Cost trend analysis** over time

## API Integration

### Slack Integration

Configure Slack notifications with incoming webhooks:

1. Create a Slack App in your workspace
2. Enable Incoming Webhooks
3. Create a webhook URL for your channel
4. Add the URL to your `.env` file:
   ```bash
   SLACK_WEBHOOK_URL=https://hooks.slack.com/services/T00000000/B00000000/XXXXXXXXXXXXXXXXXXXXXXXX
   ```

### Microsoft Teams Integration

Configure Teams notifications:

1. Add the Incoming Webhook connector to your Teams channel
2. Create a webhook URL
3. Add the URL to your `.env` file:
   ```bash
   TEAMS_WEBHOOK_URL=https://outlook.office.com/webhook/XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX@XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX/IncomingWebhook/XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX/XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX
   ```

### SNS Integration

Configure AWS SNS notifications:

1. Create an SNS topic in your AWS account
2. Subscribe email addresses or other endpoints
3. Add the topic ARN to your `.env` file:
   ```bash
   ALERT_SNS_TOPIC=arn:aws:sns:us-east-1:123456789012:aws-monitor-alerts
   ```

## Troubleshooting

### Common Issues

#### Missing Python Dependencies
Install optional dependencies for advanced features:
```bash
pip install openpyxl pandas matplotlib seaborn reportlab PyYAML
```

#### Dashboard Not Opening
- Check that the HTML file was generated successfully
- Verify browser permissions for local file access
- Try opening the file manually in your browser

#### Alerts Not Sending
- Verify notification channel configuration in `.env`
- Test notification channels individually
- Check firewall/network restrictions
- Validate webhook URLs and credentials

#### Historical Data Issues
- Ensure SQLite database has write permissions
- Check disk space for database growth
- Verify database file location and permissions

#### Scheduled Monitoring Not Running
- Check cron service is running: `systemctl status cron`
- Verify cron job syntax: `crontab -l`
- Check log files for error messages
- Ensure Python and dependencies are in PATH

### Performance Optimization

#### Large Datasets
- Use data compression for exports
- Limit historical data retention period
- Enable parallel processing for monitoring
- Use database indexing for queries

#### Memory Usage
- Adjust export options to exclude raw data
- Limit concurrent region processing
- Use streaming exports for large datasets
- Regular cleanup of old files

#### Network Optimization
- Run monitoring from within AWS for better latency
- Use regional endpoints when possible
- Implement request rate limiting
- Cache frequently accessed data

## Development

### Adding New Export Formats

To add a new export format:

1. Extend the `ExportManager` class
2. Add format-specific export method
3. Update `get_supported_formats()` method
4. Add format to batch export capabilities

Example:
```python
def _export_custom_format(self, data: Dict[str, Any], output_path: Path, options: ExportOptions) -> str:
    # Implement custom export logic
    export_data = self._prepare_export_data(data, options)
    
    # Process and save data
    with open(output_path, 'w') as f:
        # Write custom format
        pass
    
    return str(output_path)
```

### Adding New Alert Types

To add custom alert conditions:

1. Extend the `AlertingSystem` class
2. Add new threshold checking methods
3. Update alert analysis logic
4. Add threshold configuration options

Example:
```python
def _check_custom_threshold(self, data: Dict[str, Any]) -> List[Dict[str, Any]]:
    alerts = []
    # Implement custom alert logic
    return alerts
```

### Custom Dashboard Templates

Create new dashboard templates:

1. Add template type to `DashboardGenerator`
2. Implement template-specific HTML generation
3. Add CSS/JavaScript for template features
4. Update template selection logic

## Best Practices

### Configuration Management
- Use environment-specific `.env` files
- Keep sensitive credentials secure
- Regularly rotate API keys and passwords
- Use IAM roles instead of credentials when possible

### Monitoring Strategy
- Start with basic monitoring and expand gradually
- Focus on critical services first
- Set appropriate alert thresholds to avoid noise
- Regular review and adjustment of thresholds

### Data Management
- Implement proper retention policies
- Regular backup of historical data
- Monitor disk usage for logs and databases
- Archive old reports to long-term storage

### Performance
- Use parallel execution for multiple regions
- Implement caching for frequently accessed data
- Monitor the monitoring system itself
- Regular cleanup and optimization

## Support

For issues, questions, or feature requests:
- Check the troubleshooting section above
- Review log files for error details
- Ensure all dependencies are properly installed
- Verify AWS credentials and permissions

## Contributors

Alex Colls
