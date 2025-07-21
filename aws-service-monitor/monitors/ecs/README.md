# ECS Monitor

Comprehensive monitoring for Amazon ECS (Elastic Container Service) clusters, services, and tasks.

## Features

- **Multi-region monitoring**: Monitor ECS resources across all AWS regions
- **Cluster analysis**: Get detailed information about ECS clusters and their configurations  
- **Service monitoring**: Monitor ECS services with task definitions and deployment status
- **Task tracking**: Track running and pending tasks with container details
- **Resource utilization**: Extract CPU and memory allocations and usage metrics
- **Container instances**: Monitor EC2 instances in ECS clusters
- **CloudWatch metrics**: CPU and memory utilization from CloudWatch
- **Deployment tracking**: Monitor service deployments and configurations

## Usage

### Basic Usage

```bash
# Monitor all ECS clusters across all regions
python3 ecs_monitor.py

# Monitor specific regions
python3 ecs_monitor.py --regions us-east-1 us-west-2

# Monitor specific clusters
python3 ecs_monitor.py --clusters my-cluster another-cluster

# Monitor specific services
python3 ecs_monitor.py --services my-service web-service
```

### Advanced Options

```bash
# Skip CloudWatch metrics (faster execution)
python3 ecs_monitor.py --no-metrics

# Skip detailed task information
python3 ecs_monitor.py --no-task-details

# Use specific AWS profile
python3 ecs_monitor.py --profile production

# Monitor specific cluster and services with metrics
python3 ecs_monitor.py --clusters prod-cluster --services web-app api-service --regions us-east-1
```

## Output Information

### Cluster Details
- Cluster name, ARN, and status
- Running and pending task counts
- Active services count
- Registered container instances count
- Capacity providers and strategy
- Configuration settings

### Service Information
- Service name, ARN, and status
- Task definition details with CPU/memory allocations
- Desired vs running task counts
- Launch type (EC2/Fargate) and platform version
- Deployment configuration and health checks
- Load balancer configurations
- CloudWatch metrics (CPU/Memory utilization)

### Task Details
- Task ARN and definition
- Task status and health
- CPU and memory allocations
- Container information and status
- Network bindings and configurations
- Uptime for running tasks

### Container Instance Monitoring
- EC2 instance details
- Resource capacity and utilization
- CPU and memory usage percentages
- Running tasks per instance
- ECS agent status

### CloudWatch Metrics
- CPU utilization (latest, hourly average/maximum)
- Memory utilization statistics
- Metrics collection period information

## CPU and Memory Allocation Tracking

The monitor provides detailed CPU and memory information at multiple levels:

### Task Level
- Task-level CPU and memory reservations
- Total allocated resources across all containers
- CPU units and memory in MB/GB

### Container Level  
- Per-container CPU and memory allocations
- Essential vs non-essential containers
- Memory reservations vs hard limits

### Service Level
- Desired vs running capacity
- Resource requirements per service
- CloudWatch utilization metrics

### Instance Level (EC2 Launch Type)
- Total instance resources (CPU/Memory)
- Used vs remaining resources
- Utilization percentages

## Integration

Can be imported and used programmatically:

```python
from monitors.ecs.ecs_monitor import ECSMonitor

# Initialize monitor
monitor = ECSMonitor(regions=['us-east-1'], profile='dev')

# Run monitoring
monitor.run(
    cluster_names=['my-cluster'],
    include_metrics=True,
    include_task_details=True
)
```

## Output Formats

Supports JSON output (default) and can be configured through the base monitoring framework for different output formats and destinations.

## Error Handling

- Graceful handling of missing permissions
- Region-specific error isolation
- Fallback for unavailable CloudWatch metrics
- Comprehensive error logging

## Performance Considerations

- Parallel region processing
- Efficient API calls with batch operations
- Optional metrics collection for faster execution
- Configurable detail levels
