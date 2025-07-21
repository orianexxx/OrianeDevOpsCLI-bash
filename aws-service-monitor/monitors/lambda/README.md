# AWS Lambda Monitor

Comprehensive monitoring for AWS Lambda functions across regions.

## Features

- **Multi-region support**: Monitor Lambda functions across all AWS regions
- **Comprehensive function details**: Runtime, memory, timeout, triggers, configurations
- **Performance metrics**: Execution metrics, errors, throttles, cold starts
- **Resource tracking**: Memory usage, timeout patterns, allocation statistics
- **Event source mappings**: Monitor function triggers and integrations
- **VPC configuration**: Network and security group monitoring
- **Environment variables**: Track configuration without exposing sensitive values
- **Dead letter queues**: Monitor error handling configurations
- **Cost insights**: Track resource allocations and usage patterns

## Usage

### Command Line Interface

```bash
# Monitor all Lambda functions in all regions
python3 lambda_monitor.py

# Monitor specific functions
python3 lambda_monitor.py --functions my-function-1 my-function-2

# Monitor specific regions only
python3 lambda_monitor.py --regions us-east-1 us-west-2

# Skip metrics for faster execution
python3 lambda_monitor.py --no-metrics

# Skip detailed configuration
python3 lambda_monitor.py --no-config

# Get 30 days of metrics
python3 lambda_monitor.py --metrics-days 30

# Use specific AWS profile
python3 lambda_monitor.py --profile my-aws-profile
```

### Programmatic Usage

```python
from lambda_monitor import LambdaMonitor

# Initialize monitor
monitor = LambdaMonitor(
    regions=['us-east-1', 'eu-west-1'],
    profile='my-profile'
)

# Run comprehensive monitoring
monitor.run(
    function_names=['my-function'],
    include_metrics=True,
    include_configuration=True,
    metrics_days=7
)
```

## Output Structure

The monitor provides comprehensive JSON output with the following structure:

### Summary Information
- Total functions across all regions
- Runtime distribution (Python, Node.js, Java, etc.)
- Memory allocation statistics
- Timeout configuration analysis
- Error and performance metrics

### Function Details
- Basic configuration (name, ARN, runtime, memory, timeout)
- VPC configuration and networking
- Environment variables (keys only for security)
- Layers and dependencies
- Dead letter queue configuration
- Event source mappings and triggers
- Execution role and permissions

### CloudWatch Metrics
- Invocation counts and patterns
- Error rates and throttling
- Duration statistics (average, maximum)
- Concurrent executions
- Cold start analysis
- Resource utilization trends

### Regional Analysis
- Functions per region
- Regional configuration patterns
- Resource distribution
- Performance comparison across regions

## Key Metrics Monitored

### Performance Metrics
- **Invocations**: Total function executions
- **Duration**: Execution time statistics
- **Errors**: Failed executions and error rates
- **Throttles**: Rate-limited executions
- **Concurrent Executions**: Parallel execution tracking
- **Cold Starts**: Initialization performance impact

### Resource Metrics
- **Memory Usage**: Allocated vs. utilized memory
- **Timeout Analysis**: Function timeout configurations
- **Code Size**: Deployment package sizes
- **Layer Usage**: Shared code dependencies

### Configuration Insights
- **Runtime Distribution**: Language and version analysis
- **VPC Usage**: Network configuration patterns
- **Event Sources**: Trigger type analysis
- **Dead Letter Queues**: Error handling setup

## Use Cases

### Performance Optimization
- Identify over-provisioned functions (high memory, low utilization)
- Find functions with high error rates or frequent throttling
- Analyze cold start impact and optimization opportunities
- Track resource utilization trends over time

### Cost Management
- Find functions with excessive memory allocation
- Identify unused or rarely invoked functions
- Analyze regional distribution for cost optimization
- Track timeout settings for billing optimization

### Operational Monitoring
- Monitor function health and performance
- Track configuration drift across environments
- Identify security configuration issues
- Analyze event source mapping health

### Compliance and Governance
- Ensure consistent configuration patterns
- Track encryption and VPC usage
- Monitor IAM role assignments
- Validate dead letter queue configurations

## Best Practices

### Monitoring Strategy
1. **Regular Monitoring**: Run daily for production environments
2. **Baseline Establishment**: Track normal performance patterns
3. **Alert Configuration**: Set up alerts for critical metrics
4. **Cost Optimization**: Regular review of resource allocations

### Performance Optimization
1. **Memory Right-sizing**: Use metrics to optimize memory allocation
2. **Timeout Tuning**: Adjust timeouts based on actual execution times
3. **Cold Start Reduction**: Monitor and optimize initialization times
4. **Error Handling**: Ensure proper dead letter queue configuration

### Security Considerations
1. **Environment Variables**: Monitor for sensitive data exposure
2. **VPC Configuration**: Validate network security settings
3. **IAM Roles**: Regular review of function permissions
4. **Encryption**: Ensure data encryption is properly configured

## Integration

The Lambda monitor integrates with the broader AWS Service Monitor framework:

- **Consistent Output Format**: JSON structure compatible with other monitors
- **Shared Utilities**: Common functions for AWS operations and formatting
- **Error Handling**: Standardized error reporting and retry logic
- **Configuration**: Uses shared configuration for AWS credentials and regions

## Troubleshooting

### Common Issues
1. **Permission Errors**: Ensure IAM permissions for Lambda and CloudWatch
2. **Rate Limiting**: Monitor throttles when scanning many functions
3. **Large Deployments**: Use region filtering for focused monitoring
4. **Metrics Delays**: CloudWatch metrics may have up to 15-minute delays

### Performance Considerations
- Use `--no-metrics` for faster execution when metrics aren't needed
- Limit regions for large AWS accounts
- Consider function name filtering for targeted monitoring
- CloudWatch API calls are the primary performance bottleneck

## Requirements

- Python 3.7+
- boto3 library
- AWS credentials configured
- IAM permissions for Lambda and CloudWatch APIs

## IAM Permissions Required

```json
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Effect": "Allow",
            "Action": [
                "lambda:ListFunctions",
                "lambda:GetFunction",
                "lambda:GetFunctionConfiguration",
                "lambda:ListEventSourceMappings",
                "lambda:ListTags",
                "cloudwatch:GetMetricStatistics",
                "ec2:DescribeRegions"
            ],
            "Resource": "*"
        }
    ]
}
```
