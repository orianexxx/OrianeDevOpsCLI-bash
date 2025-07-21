# AWS SQS Monitor

Comprehensive monitoring for AWS SQS queues across regions, including message counts, throughput metrics, and dead letter queue analysis.

## Features

- **Multi-region support**: Monitor SQS queues across all AWS regions
- **Queue types**: Support for both standard and FIFO queues
- **Message tracking**: Monitor message counts, throughput, and processing metrics
- **Dead letter queue analysis**: Comprehensive DLQ monitoring and health checks
- **Configuration insights**: Visibility timeouts, retention periods, encryption status
- **Performance metrics**: Message processing rates, queue efficiency, throughput analysis
- **Cost optimization**: Identify polling inefficiencies and unused queues
- **Security monitoring**: Track encryption, VPC endpoints, and access patterns

## Usage

### Command Line Interface

```bash
# Monitor all SQS queues in all regions
python3 sqs_monitor.py

# Monitor specific queues
python3 sqs_monitor.py --queues my-queue-1 my-queue-2

# Monitor queues with specific prefix
python3 sqs_monitor.py --prefix prod-

# Monitor specific regions only
python3 sqs_monitor.py --regions us-east-1 us-west-2

# Skip CloudWatch metrics for faster execution
python3 sqs_monitor.py --no-metrics

# Skip dead letter queue analysis
python3 sqs_monitor.py --no-dlq-analysis

# Get 30 days of metrics
python3 sqs_monitor.py --metrics-days 30

# Limit queue processing for large accounts
python3 sqs_monitor.py --max-queues 500

# Use specific AWS profile
python3 sqs_monitor.py --profile my-aws-profile
```

### Programmatic Usage

```python
from sqs_monitor import SQSMonitor

# Initialize monitor
monitor = SQSMonitor(
    regions=['us-east-1', 'eu-west-1'],
    profile='my-profile'
)

# Run comprehensive monitoring
monitor.run(
    queue_names=['my-queue'],
    queue_name_prefix='prod-',
    include_metrics=True,
    include_dlq_analysis=True,
    metrics_days=7,
    max_queues_per_region=1000
)
```

## Output Structure

The monitor provides comprehensive JSON output with the following structure:

### Summary Information
- Total queues across all regions
- Queue type breakdown (standard vs. FIFO)
- Message statistics (visible, in-flight, delayed)
- Configuration analysis (timeouts, retention, encryption)
- Dead letter queue usage analysis

### Queue Details
- Basic configuration (name, URL, ARN, type)
- Message counts and states
- Retention and timeout settings
- Dead letter queue configuration
- Encryption and security settings
- FIFO-specific configurations
- Resource tags

### CloudWatch Metrics
- Message throughput (sent, received, deleted)
- Queue depth and message age
- Processing efficiency metrics
- Empty receive statistics
- Message size analytics

### Dead Letter Queue Analysis
- DLQ identification and health status
- Messages in dead letter queues
- DLQ configuration validation
- Problematic queue identification
- Max receive count analysis

## Key Metrics Monitored

### Message Metrics
- **Messages Sent**: Total messages published to queues
- **Messages Received**: Messages consumed from queues
- **Messages Deleted**: Successfully processed messages
- **Message Age**: Age of oldest message in queue
- **Queue Depth**: Current number of visible messages

### Performance Metrics
- **Processing Rate**: Message consumption vs. production rate
- **Receive Efficiency**: Successful vs. empty receives
- **Throughput Analysis**: Message volume trends over time
- **Queue Utilization**: Message backlog patterns

### Configuration Metrics
- **Visibility Timeouts**: Message processing time allowances
- **Message Retention**: How long messages are stored
- **Dead Letter Queues**: Error handling configuration
- **Polling Efficiency**: Long vs. short polling usage

## Use Cases

### Performance Monitoring
- Track message processing rates and queue backlogs
- Identify bottlenecks in message processing pipelines
- Monitor consumer scaling effectiveness
- Analyze message age and processing delays

### Cost Optimization
- Identify inefficient polling patterns (high empty receives)
- Find unused or low-traffic queues
- Optimize message retention periods
- Analyze cross-region message costs

### Operational Health
- Monitor dead letter queue accumulation
- Track queue configuration drift
- Ensure proper error handling setup
- Monitor encryption and security compliance

### Capacity Planning
- Analyze message volume trends
- Plan for peak traffic periods
- Monitor queue scaling requirements
- Track regional distribution patterns

## Queue Types

### Standard Queues
- **High Throughput**: Nearly unlimited transactions per second
- **At-Least-Once Delivery**: Messages may be delivered multiple times
- **Best-Effort Ordering**: No guaranteed message order
- **Cost Effective**: Lower cost per request

### FIFO Queues
- **Exactly-Once Processing**: Guaranteed message deduplication
- **Message Ordering**: Strict FIFO delivery within message groups
- **Limited Throughput**: Up to 3,000 messages per second
- **Higher Cost**: Premium pricing for ordering guarantees

### Dead Letter Queues
- **Error Handling**: Capture messages that fail processing
- **Debugging**: Analyze problematic messages
- **Alerting**: Monitor for processing failures
- **Retention**: Store failed messages for analysis

## Message States

### Visible Messages
- **Available**: Ready for consumption
- **Monitoring**: Track queue depth and age
- **Processing**: Messages being consumed

### In-Flight Messages
- **Reserved**: Messages received but not yet deleted
- **Timeout**: Visibility timeout period
- **Monitoring**: Track processing efficiency

### Delayed Messages
- **Scheduled**: Messages with delay seconds configured
- **Batch Processing**: Coordinated message delivery
- **Monitoring**: Track delayed message patterns

## Best Practices

### Monitoring Strategy
1. **Regular Monitoring**: Schedule frequent monitoring for production queues
2. **Alert Configuration**: Set up alerts for queue depth and DLQ accumulation
3. **Baseline Establishment**: Track normal message patterns
4. **Performance Tracking**: Monitor processing rates and consumer health

### Performance Optimization
1. **Visibility Timeout Tuning**: Optimize based on actual processing times
2. **Batch Size Optimization**: Use receive message batch operations
3. **Long Polling**: Reduce empty receives with long polling
4. **Consumer Scaling**: Scale consumers based on queue depth

### Cost Management
1. **Polling Efficiency**: Monitor empty receive ratios
2. **Message Retention**: Optimize retention periods for cost
3. **Regional Placement**: Consider cross-region transfer costs
4. **Queue Consolidation**: Eliminate unused queues

### Error Handling
1. **Dead Letter Queues**: Configure appropriate max receive counts
2. **DLQ Monitoring**: Regular monitoring of DLQ accumulation
3. **Error Analysis**: Investigate messages in DLQs
4. **Retry Strategies**: Implement proper retry logic

## Integration

The SQS monitor integrates with the broader AWS Service Monitor framework:

- **Consistent Output Format**: JSON structure compatible with other monitors
- **Shared Utilities**: Common functions for AWS operations and formatting
- **Error Handling**: Standardized error reporting and retry logic
- **Configuration**: Uses shared configuration for AWS credentials and regions

## Security Features

### Encryption Monitoring
- **KMS Integration**: Track server-side encryption usage
- **Key Management**: Monitor KMS key configurations
- **Data Key Reuse**: Validate encryption settings
- **Compliance**: Ensure encryption requirements are met

### Access Control
- **IAM Policy Monitoring**: Track queue access permissions
- **VPC Endpoints**: Monitor private queue access
- **Resource Tags**: Track security and compliance tags
- **Cross-Account Access**: Monitor queue sharing

## Troubleshooting

### Common Issues
1. **Permission Errors**: Ensure IAM permissions for SQS and CloudWatch
2. **Queue Not Found**: Verify queue names and regions
3. **High Empty Receives**: Consider long polling configuration
4. **DLQ Accumulation**: Investigate message processing failures

### Performance Considerations
- Use `--no-metrics` for faster execution when metrics aren't needed
- Filter by prefix to focus on specific queue groups
- Limit `--max-queues` for large AWS accounts
- Region filtering helps reduce API calls

### Metric Delays
- CloudWatch metrics may have up to 15-minute delays
- Message counts are approximate and eventually consistent
- Use real-time queue attributes for immediate accuracy

## Requirements

- Python 3.7+
- boto3 library
- AWS credentials configured
- IAM permissions for SQS and CloudWatch APIs

## IAM Permissions Required

```json
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Effect": "Allow",
            "Action": [
                "sqs:ListQueues",
                "sqs:GetQueueAttributes",
                "sqs:GetQueueUrl",
                "sqs:ListQueueTags",
                "cloudwatch:GetMetricStatistics",
                "ec2:DescribeRegions"
            ],
            "Resource": "*"
        }
    ]
}
```

## Configuration Examples

### High-Performance Standard Queue
- **Visibility Timeout**: 30 seconds (based on processing time)
- **Message Retention**: 4 days (balance cost and debugging)
- **Dead Letter Queue**: Configured with max receive count of 3
- **Long Polling**: Enabled (20 seconds wait time)

### FIFO Queue with Deduplication
- **Content-Based Deduplication**: Enabled
- **Message Group ID**: Required for ordering
- **Visibility Timeout**: Matched to processing requirements
- **Dead Letter Queue**: FIFO DLQ for failed messages

### Dead Letter Queue Setup
- **Max Receive Count**: 3-5 attempts before DLQ
- **DLQ Retention**: Longer than source queue
- **Monitoring**: CloudWatch alarms for DLQ depth
- **Processing**: Automated or manual DLQ message analysis
