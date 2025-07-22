# AWS Service Monitor Output Formats

This document describes the output formats and data structures for each service monitor in the AWS Service Monitor suite.

## Table of Contents

- [General Output Structure](#general-output-structure)
- [Service-Specific Outputs](#service-specific-outputs)
  - [Lambda Monitor](#lambda-monitor)
  - [EC2 Monitor](#ec2-monitor)
  - [ECS Monitor](#ecs-monitor)
  - [DynamoDB Monitor](#dynamodb-monitor)
  - [SQS Monitor](#sqs-monitor)
  - [VPC Monitor](#vpc-monitor)
  - [Route53 Monitor](#route53-monitor)
  - [Amplify Monitor](#amplify-monitor)
  - [Batch Monitor](#batch-monitor)
  - [Aurora SQL Monitor](#aurora-sql-monitor)
  - [Aurora NoSQL Monitor](#aurora-nosql-monitor)
  - [ECR Monitor](#ecr-monitor)
  - [App Runner Monitor](#app-runner-monitor)
- [Output Format Types](#output-format-types)
- [Error Handling](#error-handling)

## General Output Structure

All service monitors follow a consistent output structure:

```json
{
  "timestamp": "2024-01-01T12:00:00+00:00",
  "service": "service_name",
  "monitoring_scope": {
    "regions_monitored": ["us-east-1", "us-west-2"],
    "include_metrics": true,
    "include_configuration": true,
    "filters": {...}
  },
  "summary": {
    "total_resources": 42,
    "resource_statistics": {...}
  },
  "region_summaries": {
    "us-east-1": {...},
    "us-west-2": {...}
  },
  "resources": [...],
  "metadata": {
    "execution_time_ms": 1234,
    "api_calls_made": 15,
    "regions_processed": 2
  }
}
```

### Common Fields

- **timestamp**: ISO 8601 formatted timestamp of when monitoring was performed
- **service**: Name of the AWS service being monitored
- **monitoring_scope**: Configuration and scope of the monitoring operation
- **summary**: High-level statistics and aggregated data
- **region_summaries**: Per-region breakdown of resources and metrics
- **resources**: Detailed list of monitored resources
- **metadata**: Execution metadata and performance statistics

## Service-Specific Outputs

### Lambda Monitor

**Service Name**: `lambda`

#### Summary Structure
```json
{
  "summary": {
    "total_functions": 25,
    "total_regions": 3,
    "unique_runtimes": ["python3.9", "nodejs18.x", "java11"],
    "memory_statistics": {
      "min_memory": 128,
      "max_memory": 3008,
      "avg_memory": 512,
      "total_allocated_memory": 12800
    },
    "timeout_statistics": {
      "min_timeout": 3,
      "max_timeout": 900,
      "avg_timeout": 30
    },
    "regions_with_functions": ["us-east-1", "eu-west-1"]
  }
}
```

#### Function Resource Structure
```json
{
  "FunctionName": "my-lambda-function",
  "FunctionArn": "arn:aws:lambda:us-east-1:123456789012:function:my-lambda-function",
  "Runtime": "python3.9",
  "Role": "arn:aws:iam::123456789012:role/lambda-execution-role",
  "Handler": "lambda_function.lambda_handler",
  "CodeSize": 1024,
  "Description": "My Lambda function",
  "Timeout": 30,
  "MemorySize": 512,
  "LastModified": "2024-01-01T12:00:00.000+0000",
  "CodeSha256": "abcd1234...",
  "Version": "$LATEST",
  "Environment": {
    "Variables": {
      "ENV": "production",
      "DEBUG": "false"
    }
  },
  "TracingConfig": {"Mode": "Active"},
  "State": "Active",
  "LastUpdateStatus": "Successful",
  "region": "us-east-1",
  "metrics": {
    "invocations": {
      "sum": 1500,
      "period_days": 7,
      "datapoints": [...]
    },
    "errors": {
      "sum": 5,
      "error_rate": 0.33
    },
    "duration": {
      "average": 2500,
      "unit": "milliseconds"
    }
  }
}
```

### EC2 Monitor

**Service Name**: `ec2`

#### Summary Structure
```json
{
  "summary": {
    "total_instances": 15,
    "instances_by_state": {
      "running": 12,
      "stopped": 2,
      "terminated": 1
    },
    "instance_types": ["t3.micro", "t3.small", "m5.large"],
    "total_vcpus": 48,
    "total_memory_gb": 192,
    "regions_with_instances": ["us-east-1", "us-west-2"]
  }
}
```

#### Instance Resource Structure
```json
{
  "InstanceId": "i-1234567890abcdef0",
  "ImageId": "ami-0abcdef1234567890",
  "State": {"Name": "running"},
  "InstanceType": "t3.micro",
  "KeyName": "my-key-pair",
  "LaunchTime": "2024-01-01T12:00:00+00:00",
  "Placement": {
    "AvailabilityZone": "us-east-1a",
    "Region": "us-east-1"
  },
  "SecurityGroups": [
    {"GroupId": "sg-12345678", "GroupName": "default"}
  ],
  "SubnetId": "subnet-12345678",
  "VpcId": "vpc-12345678",
  "PublicIpAddress": "1.2.3.4",
  "PrivateIpAddress": "10.0.1.100",
  "Tags": [
    {"Key": "Name", "Value": "WebServer"},
    {"Key": "Environment", "Value": "production"}
  ],
  "monitoring": {"State": "enabled"},
  "metrics": {
    "cpu_utilization": {
      "average": 25.5,
      "unit": "percent"
    },
    "network_in": {
      "sum": 1024000,
      "unit": "bytes"
    }
  }
}
```

### ECS Monitor

**Service Name**: `ecs`

#### Summary Structure
```json
{
  "summary": {
    "total_clusters": 3,
    "total_services": 8,
    "total_tasks": 25,
    "task_states": {
      "running": 20,
      "pending": 3,
      "stopped": 2
    },
    "capacity_providers": ["FARGATE", "EC2"],
    "regions_with_clusters": ["us-east-1", "eu-west-1"]
  }
}
```

### DynamoDB Monitor

**Service Name**: `dynamodb`

#### Summary Structure
```json
{
  "summary": {
    "total_tables": 12,
    "table_states": {
      "ACTIVE": 10,
      "CREATING": 1,
      "UPDATING": 1
    },
    "total_read_capacity": 500,
    "total_write_capacity": 300,
    "total_storage_gb": 1024,
    "global_tables": 3,
    "regions_with_tables": ["us-east-1", "eu-west-1", "ap-southeast-1"]
  }
}
```

#### Table Resource Structure
```json
{
  "TableName": "UserProfiles",
  "TableStatus": "ACTIVE",
  "CreationDateTime": "2024-01-01T12:00:00+00:00",
  "ProvisionedThroughput": {
    "ReadCapacityUnits": 100,
    "WriteCapacityUnits": 50
  },
  "BillingModeSummary": {
    "BillingMode": "PROVISIONED"
  },
  "GlobalSecondaryIndexes": [
    {
      "IndexName": "email-index",
      "IndexStatus": "ACTIVE",
      "ProvisionedThroughput": {
        "ReadCapacityUnits": 50,
        "WriteCapacityUnits": 25
      }
    }
  ],
  "TableSizeBytes": 1073741824,
  "ItemCount": 100000,
  "region": "us-east-1",
  "metrics": {
    "consumed_read_capacity": {
      "sum": 850,
      "unit": "Count"
    },
    "consumed_write_capacity": {
      "sum": 420,
      "unit": "Count"
    }
  }
}
```

### SQS Monitor

**Service Name**: `sqs`

#### Summary Structure
```json
{
  "summary": {
    "total_queues": 8,
    "queue_types": {
      "standard": 6,
      "fifo": 2
    },
    "total_messages": 15432,
    "total_dlq_messages": 23,
    "regions_with_queues": ["us-east-1", "us-west-2"]
  }
}
```

#### Queue Resource Structure
```json
{
  "QueueUrl": "https://sqs.us-east-1.amazonaws.com/123456789012/my-queue",
  "QueueName": "my-queue",
  "attributes": {
    "ApproximateNumberOfMessages": "150",
    "ApproximateNumberOfMessagesNotVisible": "10",
    "MessageRetentionPeriod": "1209600",
    "MaxReceiveCount": "3",
    "VisibilityTimeout": "30",
    "DelaySeconds": "0",
    "ReceiveMessageWaitTimeSeconds": "0"
  },
  "queue_type": "standard",
  "region": "us-east-1",
  "dead_letter_queue": {
    "target_arn": "arn:aws:sqs:us-east-1:123456789012:my-queue-dlq",
    "max_receive_count": 3
  },
  "metrics": {
    "messages_sent": {
      "sum": 1000,
      "unit": "Count"
    },
    "messages_received": {
      "sum": 950,
      "unit": "Count"
    }
  }
}
```

### VPC Monitor

**Service Name**: `vpc`

#### Summary Structure
```json
{
  "summary": {
    "total_vpcs": 3,
    "total_subnets": 12,
    "total_route_tables": 8,
    "total_security_groups": 25,
    "total_network_acls": 6,
    "internet_gateways": 2,
    "nat_gateways": 4,
    "regions_with_vpcs": ["us-east-1", "us-west-2"]
  }
}
```

### Route53 Monitor

**Service Name**: `route53`

#### Summary Structure
```json
{
  "summary": {
    "total_hosted_zones": 5,
    "total_record_sets": 150,
    "record_types": {
      "A": 50,
      "AAAA": 10,
      "CNAME": 40,
      "MX": 15,
      "TXT": 35
    },
    "health_checks": 8,
    "private_zones": 2,
    "public_zones": 3
  }
}
```

### Amplify Monitor

**Service Name**: `amplify`

#### Summary Structure
```json
{
  "summary": {
    "total_apps": 4,
    "app_states": {
      "ACTIVE": 3,
      "PENDING": 1
    },
    "total_branches": 12,
    "total_domains": 6,
    "regions_with_apps": ["us-east-1", "eu-west-1"]
  }
}
```

### Batch Monitor

**Service Name**: `batch`

#### Summary Structure
```json
{
  "summary": {
    "compute_environments": 3,
    "job_queues": 5,
    "job_definitions": 10,
    "active_jobs": 25,
    "job_states": {
      "SUBMITTED": 5,
      "PENDING": 3,
      "RUNNABLE": 2,
      "STARTING": 1,
      "RUNNING": 14
    },
    "regions_with_resources": ["us-east-1", "us-west-2"]
  }
}
```

## Output Format Types

### JSON Format (Default)

Standard JSON output with proper formatting and indentation:

```bash
export OUTPUT_FORMAT=json
python3 main.py --service lambda
```

### CSV Format

Flattened CSV output suitable for spreadsheet applications:

```bash
export OUTPUT_FORMAT=csv
python3 main.py --service lambda
```

CSV Headers for Lambda:
```
timestamp,service,region,function_name,runtime,memory_size,timeout,state,last_modified
```

### HTML Format

Web-friendly HTML report with styling and charts:

```bash
export OUTPUT_FORMAT=html
python3 main.py --service lambda --output-dir ./reports
```

Generates `aws_monitoring_report.html` with:
- Executive summary dashboard
- Service-specific details
- Interactive charts and graphs
- Responsive design for mobile/desktop

## Error Handling

### Error Response Structure

When a monitor encounters an error, the output follows this structure:

```json
{
  "error": "Access denied to AWS service",
  "service": "lambda",
  "operation": "list_functions",
  "timestamp": "2024-01-01T12:00:00+00:00",
  "aws_error_code": "AccessDenied",
  "aws_request_id": "12345678-1234-1234-1234-123456789012",
  "region": "us-east-1",
  "retry_attempts": 3,
  "last_retry_at": "2024-01-01T12:01:00+00:00"
}
```

### Common Error Codes

| Error Code | Description | Solution |
|------------|-------------|----------|
| `AccessDenied` | Insufficient permissions | Check IAM policies |
| `UnauthorizedOperation` | Missing specific permission | Add required permission to IAM role |
| `InvalidParameterValue` | Invalid input parameter | Verify parameter values |
| `ServiceUnavailable` | AWS service temporarily unavailable | Retry after delay |
| `ThrottlingException` | API rate limit exceeded | Implement exponential backoff |
| `NetworkingError` | Network connectivity issue | Check network configuration |

### Partial Success Handling

When monitoring multiple regions or resources, partial failures are handled gracefully:

```json
{
  "timestamp": "2024-01-01T12:00:00+00:00",
  "service": "lambda",
  "summary": {
    "total_functions": 10,
    "successful_regions": ["us-east-1"],
    "failed_regions": ["us-west-2"]
  },
  "region_summaries": {
    "us-east-1": {
      "total_functions": 10,
      "status": "success"
    },
    "us-west-2": {
      "error": "AccessDenied",
      "status": "failed"
    }
  },
  "functions": [...],  // Only functions from successful regions
  "errors": {
    "us-west-2": {
      "error": "Access denied",
      "aws_error_code": "AccessDenied"
    }
  }
}
```

## Best Practices

### Filtering Large Results

For services with many resources, use filtering to reduce output size:

```bash
# Filter Lambda functions by runtime
python3 main.py --service lambda --filter runtime=python3.9

# Filter EC2 instances by state
python3 main.py --service ec2 --filter state=running

# Filter DynamoDB tables by billing mode
python3 main.py --service dynamodb --filter billing-mode=on-demand
```

### Metrics Configuration

Control metrics collection to balance detail vs. performance:

```bash
# Include 7 days of metrics (default)
python3 main.py --service lambda --include-metrics --metrics-days 7

# Disable metrics for faster execution
python3 main.py --service lambda --no-metrics

# Include detailed configuration
python3 main.py --service lambda --include-configuration
```

### Output Organization

Organize output files by timestamp and service:

```bash
export OUTPUT_DIR="./reports/$(date +%Y-%m-%d)"
export OUTPUT_FORMAT=all  # Generate JSON, CSV, and HTML

python3 main.py --service lambda
```

This creates:
- `reports/2024-01-01/lambda_monitoring_report.json`
- `reports/2024-01-01/lambda_monitoring_report.csv`
- `reports/2024-01-01/lambda_monitoring_report.html`
