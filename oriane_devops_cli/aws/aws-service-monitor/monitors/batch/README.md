# AWS Batch Monitor

Comprehensive monitoring for AWS Batch compute environments, job queues, and jobs across regions.

## Features

- **Multi-region support**: Monitor Batch resources across all AWS regions
- **Compute environments**: Monitor EC2, Fargate, and EKS compute environments
- **Job queues**: Track queue states, priorities, and configurations
- **Job definitions**: Monitor container configurations and revisions
- **Active jobs**: Track running, pending, and completed jobs
- **Resource allocation**: Monitor vCPU capacity, scaling, and utilization
- **Performance metrics**: Job throughput, queue depth, execution times
- **Cost insights**: Track resource usage patterns and optimization opportunities

## Usage

### Command Line Interface

```bash
# Monitor all Batch resources in all regions
python3 batch_monitor.py

# Monitor specific compute environments
python3 batch_monitor.py --compute-environments my-compute-env-1 my-compute-env-2

# Monitor specific job queues
python3 batch_monitor.py --job-queues my-queue-1 my-queue-2

# Monitor specific regions only
python3 batch_monitor.py --regions us-east-1 us-west-2

# Skip CloudWatch metrics for faster execution
python3 batch_monitor.py --no-metrics

# Skip job information to focus on infrastructure
python3 batch_monitor.py --no-jobs

# Get 30 days of metrics
python3 batch_monitor.py --metrics-days 30

# Limit job processing for large environments
python3 batch_monitor.py --max-jobs 50

# Use specific AWS profile
python3 batch_monitor.py --profile my-aws-profile
```

### Programmatic Usage

```python
from batch_monitor import BatchMonitor

# Initialize monitor
monitor = BatchMonitor(
    regions=['us-east-1', 'eu-west-1'],
    profile='my-profile'
)

# Run comprehensive monitoring
monitor.run(
    compute_environment_names=['my-compute-env'],
    job_queue_names=['my-queue'],
    include_metrics=True,
    include_jobs=True,
    metrics_days=7,
    max_jobs_per_queue=100
)
```

## Output Structure

The monitor provides comprehensive JSON output with the following structure:

### Summary Information
- Total compute environments, job queues, job definitions, and jobs
- Resource capacity and utilization statistics
- Job status breakdown across all regions
- Scaling and performance insights

### Compute Environment Details
- Basic configuration (name, ARN, type, state)
- vCPU capacity (min, max, desired)
- Instance types and allocation strategies
- VPC and security group configurations
- EKS integration details (if applicable)
- Spot instance configurations

### Job Queue Details
- Queue state and status
- Priority configuration
- Associated compute environments
- Scheduling policies
- Job throughput metrics

### Job Definition Details
- Container properties and configurations
- Resource requirements (vCPU, memory)
- Job parameters and retry strategies
- Platform capabilities (EC2, Fargate)
- Container images and execution roles

### Active Jobs
- Job status and lifecycle information
- Execution timing and duration
- Resource allocation and usage
- Job definition associations
- Error information and retry attempts

## Key Metrics Monitored

### Capacity Metrics
- **Running Capacity**: Current vCPU utilization
- **Scaling Events**: Compute environment scaling activity
- **Instance Health**: EC2 instance status in compute environments
- **Queue Depth**: Pending jobs per queue

### Performance Metrics
- **Job Throughput**: Jobs submitted, running, and completed
- **Execution Times**: Job duration statistics
- **Queue Wait Times**: Time from submission to execution
- **Success/Failure Rates**: Job completion statistics

### Resource Metrics
- **vCPU Utilization**: Actual vs. allocated capacity
- **Memory Usage**: Container memory allocation patterns
- **Spot Instance Usage**: Cost optimization through spot instances
- **Network Performance**: VPC and subnet utilization

## Use Cases

### Capacity Planning
- Monitor compute environment scaling patterns
- Analyze resource utilization trends
- Plan for peak workload periods
- Optimize compute environment configurations

### Performance Optimization
- Identify job bottlenecks and queue congestion
- Analyze job execution patterns
- Optimize job definitions and resource requests
- Monitor spot instance interruption rates

### Cost Management
- Track spot vs. on-demand usage
- Identify over-provisioned compute environments
- Analyze regional cost differences
- Optimize instance type selections

### Operational Monitoring
- Monitor job queue health and throughput
- Track job failure patterns and retry logic
- Ensure compute environment availability
- Monitor EKS integration health

### Compliance and Governance
- Track resource allocation policies
- Monitor VPC and security configurations
- Ensure proper IAM role assignments
- Validate job definition standards

## Best Practices

### Monitoring Strategy
1. **Regular Monitoring**: Schedule monitoring for production environments
2. **Capacity Alerts**: Set up alerts for queue depth and capacity utilization
3. **Performance Baselines**: Establish normal operation patterns
4. **Cost Tracking**: Regular review of resource costs and optimization opportunities

### Performance Optimization
1. **Right-sizing**: Use metrics to optimize vCPU and memory allocations
2. **Queue Configuration**: Balance queue priorities and compute environments
3. **Job Definition Tuning**: Optimize container configurations
4. **Scaling Policies**: Configure appropriate min/max vCPU limits

### Cost Management
1. **Spot Instance Usage**: Maximize spot instance utilization where appropriate
2. **Instance Type Optimization**: Use diverse instance types for cost efficiency
3. **Regional Analysis**: Consider regional pricing differences
4. **Idle Resource Management**: Monitor and eliminate unused compute environments

## Integration

The Batch monitor integrates with the broader AWS Service Monitor framework:

- **Consistent Output Format**: JSON structure compatible with other monitors
- **Shared Utilities**: Common functions for AWS operations and formatting
- **Error Handling**: Standardized error reporting and retry logic
- **Configuration**: Uses shared configuration for AWS credentials and regions

## Compute Environment Types

### EC2 Compute Environments
- **Managed**: AWS manages the compute resources
- **Unmanaged**: User manages EC2 instances
- **Instance Types**: Support for diverse EC2 instance families
- **Spot Integration**: Cost-optimized spot instance usage
- **Auto Scaling**: Dynamic scaling based on job demand

### Fargate Compute Environments
- **Serverless**: No EC2 instance management required
- **Resource Allocation**: Direct vCPU and memory specification
- **Network Isolation**: Enhanced security through Fargate
- **Cost Model**: Pay-per-use serverless pricing

### EKS Compute Environments
- **Kubernetes Integration**: Run Batch jobs on EKS clusters
- **Pod-based Execution**: Jobs run as Kubernetes pods
- **Cluster Management**: Integration with existing EKS infrastructure
- **Advanced Scheduling**: Kubernetes-native scheduling capabilities

## Job States and Lifecycle

### Job States
- **SUBMITTED**: Job submitted to queue
- **PENDING**: Waiting for compute resources
- **RUNNABLE**: Ready to execute
- **STARTING**: Compute resources being allocated
- **RUNNING**: Job is executing
- **SUCCEEDED**: Job completed successfully
- **FAILED**: Job execution failed

### Monitoring Points
- **Submission Rate**: Jobs entering the system
- **Queue Time**: Time spent in PENDING state
- **Execution Time**: Duration in RUNNING state
- **Failure Analysis**: Reasons for job failures
- **Retry Patterns**: Job retry behavior and success rates

## Troubleshooting

### Common Issues
1. **Permission Errors**: Ensure IAM permissions for Batch, EC2, and CloudWatch
2. **Compute Environment Issues**: Check VPC, subnets, and security groups
3. **Job Failures**: Analyze container configurations and resource requirements
4. **Scaling Problems**: Verify service-linked roles and capacity limits

### Performance Considerations
- Use `--no-jobs` for faster execution when job details aren't needed
- Limit `--max-jobs` for large Batch environments
- Region filtering helps focus on specific deployments
- CloudWatch metrics may have delays for recent job activity

## Requirements

- Python 3.7+
- boto3 library
- AWS credentials configured
- IAM permissions for Batch, EC2, and CloudWatch APIs

## IAM Permissions Required

```json
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Effect": "Allow",
            "Action": [
                "batch:DescribeComputeEnvironments",
                "batch:DescribeJobQueues",
                "batch:DescribeJobDefinitions",
                "batch:ListJobs",
                "batch:DescribeJobs",
                "cloudwatch:GetMetricStatistics",
                "ec2:DescribeRegions",
                "ec2:DescribeInstances",
                "ec2:DescribeInstanceTypes"
            ],
            "Resource": "*"
        }
    ]
}
```
