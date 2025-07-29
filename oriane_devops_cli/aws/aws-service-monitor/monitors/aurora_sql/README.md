# Aurora SQL Monitor

Comprehensive monitoring for Aurora MySQL/PostgreSQL clusters across AWS regions.

## Features

- **Multi-Region Support**: Monitor Aurora clusters across all AWS regions
- **Cluster Details**: Extract instance classes, storage configurations, IOPS settings
- **Engine Information**: Track engine versions (MySQL/PostgreSQL) and configurations
- **Instance Monitoring**: Get detailed information about cluster instances including writer/reader roles
- **CloudWatch Metrics**: CPU utilization, database connections, IOPS, and Aurora-specific metrics
- **Network Configuration**: VPC security groups, endpoints, and availability zones
- **Backup & Maintenance**: Backup retention, preferred windows, and latest restorable time
- **Performance Insights**: Track performance metrics and scaling configurations
- **Tag-based Filtering**: Filter clusters by custom tags

## Usage

### Basic Usage

```bash
# Monitor all Aurora SQL clusters in all regions
python3 aurora_sql_monitor.py

# Monitor specific clusters
python3 aurora_sql_monitor.py --cluster-ids my-aurora-cluster-1 my-aurora-cluster-2

# Monitor specific regions only
python3 aurora_sql_monitor.py --regions us-east-1 eu-west-1

# Filter by tags
python3 aurora_sql_monitor.py --tag-key Environment --tag-value Production
```

### Advanced Options

```bash
# Skip CloudWatch metrics for faster execution
python3 aurora_sql_monitor.py --no-metrics

# Skip cluster instances details
python3 aurora_sql_monitor.py --no-instances

# Use specific AWS profile
python3 aurora_sql_monitor.py --profile my-aws-profile
```

## Output Structure

The monitor outputs comprehensive information including:

### Cluster Information
- Basic details (ID, ARN, region, engine, status)
- Storage configuration (allocated storage, encryption, IOPS)
- Network settings (VPC, security groups, endpoints)
- Performance configuration (scaling, Performance Insights)
- Backup and maintenance windows
- Security settings (IAM auth, deletion protection)

### Instance Details
- Instance classes and specifications
- Writer/reader roles and promotion tiers
- Network endpoints and security groups
- Maintenance and backup configurations

### CloudWatch Metrics
- CPU utilization (average and maximum)
- Database connections
- Read/Write IOPS
- Aurora-specific metrics (replica lag, volume IOPS)

### Example Output

```json
{
  "timestamp": "2024-01-15T10:30:00Z",
  "service": "Aurora SQL",
  "summary": {
    "total_clusters": 5,
    "available_clusters": 4,
    "all_engines": ["aurora-mysql", "aurora-postgresql"],
    "regions_with_clusters": ["us-east-1", "eu-west-1"]
  },
  "clusters": [
    {
      "cluster_id": "my-aurora-cluster",
      "engine": "aurora-mysql",
      "engine_version": "8.0.mysql_aurora.3.02.0",
      "status": "available",
      "storage": {
        "storage_encrypted": true,
        "iops": 3000,
        "backup_retention_period": 7
      },
      "instances": [
        {
          "instance_id": "my-aurora-instance-1",
          "instance_class": "db.r5.large",
          "is_cluster_writer": true,
          "specifications": {
            "storage_type": "aurora",
            "iops": 3000
          }
        }
      ],
      "metrics": {
        "cpu_utilization": {
          "latest_average": 45.2,
          "hour_average": 42.8
        },
        "database_connections": {
          "latest_average": 15.0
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
- Appropriate IAM permissions for RDS and CloudWatch

## Required IAM Permissions

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "rds:DescribeDBClusters",
        "rds:DescribeDBInstances",
        "rds:ListTagsForResource",
        "ec2:DescribeRegions",
        "cloudwatch:GetMetricStatistics"
      ],
      "Resource": "*"
    }
  ]
}
```

## Integration

This monitor can be integrated into larger monitoring systems or used standalone. It follows the same patterns as other monitors in the AWS Service Monitor suite.
