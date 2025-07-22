# EC2 Monitor

Comprehensive monitoring tool for Amazon EC2 instances across all AWS regions.

## Features

✅ **Multi-Region Support**: Monitor EC2 instances across all AWS regions or specific regions  
✅ **Instance Details**: Get comprehensive instance information including type, state, launch time  
✅ **Hardware Specifications**: Extract CPU, RAM, and storage configurations  
✅ **Performance Metrics**: Monitor CPU utilization, network I/O, and disk I/O from CloudWatch  
✅ **EBS Volume Monitoring**: Check EBS volumes, attachments, and configurations  
✅ **Tags and Metadata**: Include all instance tags and metadata  
✅ **Flexible Filtering**: Filter by instance IDs, tags, or regions  
✅ **Multiple Output Formats**: JSON and CSV output support  

## Quick Start

### Basic Usage

```bash
# Monitor all instances in all regions
./run_ec2_monitor.sh

# Monitor instances in specific regions
./run_ec2_monitor.sh --regions us-east-1,us-west-2

# Monitor specific instances
./run_ec2_monitor.sh --instance-ids i-1234567890abcdef0,i-0987654321fedcba0
```

### Advanced Usage

```bash
# Monitor instances with specific tags
./run_ec2_monitor.sh --tag-key Environment --tag-value Production

# Quick scan without metrics (faster execution)
./run_ec2_monitor.sh --skip-metrics --skip-volumes

# Export to CSV file
./run_ec2_monitor.sh --output-format csv --output-file ec2-instances.csv

# Use specific AWS profile
./run_ec2_monitor.sh --profile production
```

## Python Module Usage

```python
from monitors.ec2.ec2_monitor import EC2Monitor

# Initialize monitor
monitor = EC2Monitor(regions=['us-east-1', 'us-west-2'])

# Monitor all instances
monitor.run()

# Monitor with filters
monitor.run(
    instance_ids=['i-1234567890abcdef0'],
    tag_filters={'Environment': 'Production'},
    include_metrics=True,
    include_volumes=True
)

# Get specific instance
instance = monitor.get_instance_by_id('i-1234567890abcdef0')

# Get instances by tag
instances = monitor.get_instances_by_tag('Environment', 'Production')
```

## Output Structure

The monitor provides comprehensive output including:

### Instance Information
- Basic details (ID, type, state, launch time, region, AZ)
- Network configuration (IPs, DNS, security groups, VPC)
- Hardware specifications (vCPUs, memory, storage)
- Configuration details (AMI, key pair, IAM role)
- Tags and metadata

### Performance Metrics (CloudWatch)
- CPU utilization (average, maximum, hourly trends)
- Network I/O (bytes in/out, human-readable formats)
- Disk I/O (read/write bytes, human-readable formats)

### EBS Volumes
- Volume details (ID, size, type, state, encryption)
- Performance specifications (IOPS, throughput)
- Attachment information
- Volume tags

### Example Output Structure

```json
{
  "timestamp": "2024-07-21T16:00:00+00:00",
  "service": "EC2",
  "monitoring_scope": {
    "regions_monitored": ["us-east-1", "us-west-2"],
    "instance_filters": {...},
    "include_metrics": true,
    "include_volumes": true
  },
  "summary": {
    "total_instances": 5,
    "total_regions": 2,
    "running_instances": 3,
    "stopped_instances": 2,
    "all_instance_types": ["t3.micro", "t3.medium"],
    "regions_with_instances": ["us-east-1"]
  },
  "region_summaries": {
    "us-east-1": {
      "total_instances": 3,
      "running_instances": 2,
      "stopped_instances": 1,
      "instance_types": ["t3.micro", "t3.medium"],
      "availability_zones": ["us-east-1a", "us-east-1b"]
    }
  },
  "instances": [
    {
      "instance_id": "i-1234567890abcdef0",
      "region": "us-east-1",
      "instance_type": "t3.medium",
      "state": "running",
      "launch_time": "2024-07-20T10:30:00+00:00",
      "name": "WebServer-01",
      "availability_zone": "us-east-1a",
      "specifications": {
        "vcpu_count": 2,
        "memory_gb": 4,
        "network_performance": "Up to 5 Gigabit"
      },
      "network": {
        "public_ip": "54.123.45.67",
        "private_ip": "10.0.1.100"
      },
      "metrics": {
        "cpu_utilization": {
          "latest_average": 25.4,
          "hour_maximum": 45.2
        },
        "network_io": {
          "network_in_human": "1.2 MB",
          "network_out_human": "856.3 KB"
        }
      },
      "ebs_volumes": [
        {
          "volume_id": "vol-0123456789abcdef0",
          "device_name": "/dev/sda1",
          "size_gb": 20,
          "volume_type": "gp3",
          "encrypted": true
        }
      ],
      "tags": {
        "Name": "WebServer-01",
        "Environment": "Production",
        "Team": "Backend"
      }
    }
  ]
}
```

## Prerequisites

- Python 3.6 or higher
- boto3 library (`pip install boto3`)
- AWS credentials configured (AWS CLI, environment variables, or IAM role)
- Required AWS permissions:
  - `ec2:DescribeInstances`
  - `ec2:DescribeInstanceTypes`
  - `ec2:DescribeVolumes`
  - `ec2:DescribeRegions`
  - `cloudwatch:GetMetricStatistics`

## Configuration

The monitor respects the following environment variables:

```bash
# AWS Configuration
export AWS_REGION=us-east-1
export AWS_PROFILE=production

# Output Configuration  
export OUTPUT_FORMAT=json
export OUTPUT_FILE=ec2-report.json

# Logging
export LOG_LEVEL=INFO
```

You can also use a `.env` file in the project root for configuration.

## Performance Considerations

- **Metrics Collection**: CloudWatch metrics collection adds execution time. Use `--skip-metrics` for faster scans.
- **Volume Information**: EBS volume details require additional API calls. Use `--skip-volumes` if not needed.
- **Regional Scanning**: Monitoring all regions takes longer. Specify specific regions when possible.
- **Instance Filtering**: Use tag filters or instance IDs to reduce the scope when monitoring large environments.

## Troubleshooting

### Common Issues

1. **Permission Denied**: Ensure your AWS credentials have the required permissions listed above.

2. **Region Access Issues**: Some regions may not be enabled for your account.

3. **Rate Limiting**: AWS APIs have rate limits. The monitor includes retry logic, but very large environments may hit limits.

4. **CloudWatch Metrics Not Available**: Metrics are only available for running instances with monitoring enabled.

### Error Handling

The monitor provides detailed error information in the output:

```json
{
  "error": {
    "timestamp": "2024-07-21T16:00:00+00:00",
    "service": "EC2",
    "operation": "describe_instances",
    "error_code": "UnauthorizedOperation",
    "error_message": "You are not authorized to perform this operation"
  }
}
```

## Integration Examples

### CI/CD Pipeline
```bash
# Generate EC2 inventory report
./run_ec2_monitor.sh --output-file reports/ec2-inventory.json

# Monitor only production instances
./run_ec2_monitor.sh --tag-key Environment --tag-value Production --output-file reports/prod-instances.json
```

### Monitoring Script
```bash
#!/bin/bash
# Daily EC2 monitoring report
./run_ec2_monitor.sh --output-file "reports/ec2-$(date +%Y%m%d).json"
```

### Cost Optimization
```bash
# Find stopped instances for cleanup
./run_ec2_monitor.sh --skip-metrics --skip-volumes | jq '.instances[] | select(.state == "stopped")'
```

## Contributing

When extending the EC2 monitor:

1. Follow the existing code structure and patterns
2. Add comprehensive error handling
3. Include logging for debugging
4. Update documentation and examples
5. Test with multiple regions and instance types
