# Aurora NoSQL (DocumentDB) Monitor

Comprehensive monitoring for Amazon DocumentDB clusters across AWS regions.

## Features

- **Multi-Region Support**: Monitor DocumentDB clusters across supported AWS regions
- **Cluster Details**: Extract instance classes, storage configurations, and backup settings
- **Engine Information**: Track DocumentDB engine versions and configurations
- **Instance Monitoring**: Get detailed information about cluster instances including primary/replica roles
- **CloudWatch Metrics**: CPU utilization, database connections, document throughput, and DocumentDB-specific metrics
- **Network Configuration**: VPC security groups, endpoints, and availability zones
- **Backup & Maintenance**: Backup retention, preferred windows, and latest restorable time
- **Performance Metrics**: Document throughput, read/write latency, buffer cache hit ratio
- **Tag-based Filtering**: Filter clusters by custom tags

## Usage

### Basic Usage

```bash
# Monitor all DocumentDB clusters in all regions
python3 aurora_nosql_monitor.py

# Monitor specific clusters
python3 aurora_nosql_monitor.py --cluster-ids my-docdb-cluster-1 my-docdb-cluster-2

# Monitor specific regions only
python3 aurora_nosql_monitor.py --regions us-east-1 eu-west-1

# Filter by tags
python3 aurora_nosql_monitor.py --tag-key Environment --tag-value Production
```

### Advanced Options

```bash
# Skip CloudWatch metrics for faster execution
python3 aurora_nosql_monitor.py --no-metrics

# Skip cluster instances details
python3 aurora_nosql_monitor.py --no-instances

# Use specific AWS profile
python3 aurora_nosql_monitor.py --profile my-aws-profile
```

## Output Structure

The monitor outputs comprehensive information including:

### Cluster Information
- Basic details (ID, ARN, region, engine version, status)
- Storage configuration (encryption, backup settings)
- Network settings (VPC, security groups, endpoints)
- DocumentDB-specific configuration (parameter groups, log exports)
- Backup and maintenance windows
- Security settings (deletion protection)

### Instance Details
- Instance classes and specifications
- Primary/replica roles and promotion tiers
- Network endpoints and security groups
- Performance Insights configuration
- Maintenance and backup configurations

### CloudWatch Metrics
- CPU utilization (average and maximum)
- Database connections
- Document throughput (reads/writes per minute)
- Read/write latency in milliseconds
- Buffer cache hit ratio

### Example Output

```json
{
  "timestamp": "2024-01-15T10:30:00Z",
  "service": "DocumentDB",
  "summary": {
    "total_clusters": 3,
    "available_clusters": 3,
    "all_engine_versions": ["4.0.0"],
    "regions_with_clusters": ["us-east-1", "eu-west-1"]
  },
  "clusters": [
    {
      "cluster_id": "my-docdb-cluster",
      "engine": "docdb",
      "engine_version": "4.0.0",
      "status": "available",
      "port": 27017,
      "storage": {
        "storage_encrypted": true,
        "backup_retention_period": 7
      },
      "instances": [
        {
          "instance_id": "my-docdb-instance-1",
          "instance_class": "db.r5.large",
          "is_cluster_writer": true,
          "promotion_tier": 1
        }
      ],
      "metrics": {
        "cpu_utilization": {
          "latest_average": 25.3,
          "hour_average": 22.1
        },
        "document_throughput": {
          "documents_returned_per_minute": 1250.5,
          "documents_inserted_per_minute": 340.2
        },
        "read_latency": {
          "average_ms": 2.1
        },
        "buffer_cache_hit_ratio": {
          "average_percentage": 95.8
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
- Appropriate IAM permissions for DocumentDB and CloudWatch

## Required IAM Permissions

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "docdb:DescribeDBClusters",
        "docdb:DescribeDBInstances",
        "docdb:ListTagsForResource",
        "ec2:DescribeRegions",
        "cloudwatch:GetMetricStatistics"
      ],
      "Resource": "*"
    }
  ]
}
```

## DocumentDB-Specific Metrics

This monitor tracks DocumentDB-specific metrics including:

- **Document Throughput**: Documents returned and inserted per time period
- **Read/Write Latency**: Average latency for read and write operations
- **Buffer Cache Hit Ratio**: Percentage of reads served from buffer cache
- **Database Connections**: Number of active connections to the cluster

## Regional Availability

DocumentDB is not available in all AWS regions. The monitor automatically detects supported regions and only attempts to query regions where DocumentDB is available.

## Integration

This monitor can be integrated into larger monitoring systems or used standalone. It follows the same patterns as other monitors in the AWS Service Monitor suite and is specifically designed for MongoDB-compatible workloads running on DocumentDB.
