# DynamoDB Monitor

Comprehensive monitoring for Amazon DynamoDB tables across AWS regions.

## Features

- **Multi-Region Support**: Monitor DynamoDB tables across all AWS regions
- **Table Details**: Extract read/write capacity, billing mode, table class, and storage information
- **Index Monitoring**: Global Secondary Indexes (GSI) and Local Secondary Indexes (LSI) details
- **Capacity Management**: Track provisioned and consumed capacity units
- **CloudWatch Metrics**: Consumed capacity, throttle events, errors, and request latency
- **Streams Integration**: DynamoDB Streams configuration and status
- **Global Tables**: Multi-region replication information
- **Storage Analytics**: Table size, item count, and storage optimization
- **Tag-based Filtering**: Filter tables by custom tags

## Usage

### Basic Usage

```bash
# Monitor all DynamoDB tables in all regions
python3 dynamodb_monitor.py

# Monitor specific tables
python3 dynamodb_monitor.py --table-names my-table-1 my-table-2

# Monitor specific regions only
python3 dynamodb_monitor.py --regions us-east-1 eu-west-1

# Filter by tags
python3 dynamodb_monitor.py --tag-key Environment --tag-value Production
```

### Advanced Options

```bash
# Skip CloudWatch metrics for faster execution
python3 dynamodb_monitor.py --no-metrics

# Skip GSI/LSI details
python3 dynamodb_monitor.py --no-indexes

# Skip DynamoDB Streams details
python3 dynamodb_monitor.py --no-streams

# Use specific AWS profile
python3 dynamodb_monitor.py --profile my-aws-profile
```

## Output Structure

The monitor outputs comprehensive information including:

### Table Information
- Basic details (name, ARN, region, status, creation time)
- Billing configuration (provisioned vs on-demand)
- Capacity settings (read/write capacity units)
- Storage metrics (table size, item count)
- Key schema and attribute definitions
- Table class (Standard vs Infrequent Access)

### Index Details
- Global Secondary Indexes with capacity and projection settings
- Local Secondary Indexes with key schema and projections
- Index size and item counts
- Provisioned throughput for each GSI

### CloudWatch Metrics
- Consumed read/write capacity units
- Throttle events (read/write)
- System and user errors
- Request latency

### Streams Configuration
- DynamoDB Streams enablement status
- Stream view type and ARN
- Stream labels and specifications

### Example Output

```json
{
  "timestamp": "2024-01-15T10:30:00Z",
  "service": "DynamoDB",
  "summary": {
    "total_tables": 8,
    "active_tables": 7,
    "all_billing_modes": ["PROVISIONED", "PAY_PER_REQUEST"],
    "regions_with_tables": ["us-east-1", "us-west-2"]
  },
  "tables": [
    {
      "table_name": "my-dynamodb-table",
      "table_status": "ACTIVE",
      "billing_mode": "PROVISIONED",
      "provisioned_throughput": {
        "read_capacity_units": 100,
        "write_capacity_units": 50
      },
      "table_size": {
        "table_size_bytes": 1048576,
        "table_size_human": "1.0 MB",
        "item_count": 1250
      },
      "indexes": {
        "global_secondary_indexes": [
          {
            "index_name": "GSI-1",
            "index_status": "ACTIVE",
            "provisioned_throughput": {
              "read_capacity_units": 50,
              "write_capacity_units": 25
            },
            "key_schema": [
              {
                "attribute_name": "GSI1PK",
                "key_type": "HASH"
              }
            ]
          }
        ]
      },
      "metrics": {
        "consumed_capacity": {
          "read_capacity_units_average": 45.2,
          "write_capacity_units_average": 12.8
        },
        "throttle_events": {
          "total_throttle_events": 0
        },
        "errors": {
          "total_errors": 0
        }
      },
      "streams": {
        "stream_enabled": true,
        "stream_specification": {
          "stream_view_type": "NEW_AND_OLD_IMAGES"
        }
      }
    }
  ]
}
```

## Prerequisites

- Python 3.6+
- boto3
- AWS credentials configured
- Appropriate IAM permissions for DynamoDB and CloudWatch

## Required IAM Permissions

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "dynamodb:ListTables",
        "dynamodb:DescribeTable",
        "dynamodb:ListTagsOfResource",
        "ec2:DescribeRegions",
        "cloudwatch:GetMetricStatistics"
      ],
      "Resource": "*"
    }
  ]
}
```

## DynamoDB-Specific Features

This monitor provides detailed insights into:

### Billing Modes
- **Provisioned**: Fixed capacity with RCU/WCU settings
- **On-Demand**: Pay-per-request pricing model

### Table Classes
- **Standard**: Default storage class for frequently accessed data
- **Infrequent Access**: Cost-optimized for infrequently accessed data

### Index Types
- **Global Secondary Indexes**: Alternative partition and sort keys
- **Local Secondary Indexes**: Alternative sort key with same partition key

### Capacity Metrics
- Provisioned vs consumed capacity units
- Throttling events and error rates
- Capacity utilization patterns

### Global Tables
- Multi-region replication status
- Replica-specific configurations
- Cross-region consistency settings

## Performance Considerations

- The monitor can process hundreds of tables across multiple regions
- CloudWatch metrics collection can take additional time
- Use `--no-metrics` for faster execution when metrics aren't needed
- Regional filtering helps reduce execution time for targeted monitoring

## Integration

This monitor integrates seamlessly with:
- AWS CloudWatch for metrics collection
- Infrastructure monitoring systems
- Cost optimization tools
- Capacity planning solutions

It follows the same patterns as other monitors in the AWS Service Monitor suite.
