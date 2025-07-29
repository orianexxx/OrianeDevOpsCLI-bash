# App Runner Monitor

Comprehensive monitoring for AWS App Runner services and applications.

## Features

- **Multi-region monitoring**: Monitor App Runner services across supported AWS regions
- **Service analysis**: Get detailed information about service configurations and status
- **Resource utilization**: Extract CPU and memory allocations and usage metrics
- **Source tracking**: Monitor code and image repository configurations
- **Auto-scaling monitoring**: Track auto-scaling configurations and policies
- **Operations history**: Monitor service deployments and operations
- **CloudWatch metrics**: CPU, memory, request count, and response time metrics
- **Health monitoring**: Service health checks and observability configuration

## Supported Regions

App Runner is available in selected AWS regions. The monitor automatically detects and uses supported regions:
- US East (N. Virginia, Ohio)
- US West (Oregon)
- Europe (Ireland, London, Paris, Frankfurt)
- Asia Pacific (Singapore, Sydney, Tokyo, Seoul, Mumbai)

## Usage

### Basic Usage

```bash
# Monitor all App Runner services across supported regions
python3 apprunner_monitor.py

# Monitor specific regions
python3 apprunner_monitor.py --regions us-east-1 us-west-2

# Monitor specific services
python3 apprunner_monitor.py --services my-web-app api-service
```

### Advanced Options

```bash
# Skip service operations history (faster execution)
python3 apprunner_monitor.py --no-operations

# Skip custom domain configurations
python3 apprunner_monitor.py --no-custom-domains

# Skip CloudWatch metrics
python3 apprunner_monitor.py --no-metrics

# Use specific AWS profile
python3 apprunner_monitor.py --profile production

# Monitor specific services with full details
python3 apprunner_monitor.py --services prod-web-app --regions us-east-1
```

## Output Information

### Service Details
- Service name, ARN, and ID
- Service URL and status (RUNNING, PAUSED, etc.)
- Creation and update timestamps
- Service uptime for running services

### Source Configuration
- Code repository settings (GitHub, CodeCommit)
- Image repository settings (ECR, Docker Hub)
- Auto-deployment configuration
- Build and runtime settings

### Instance Configuration & Resource Allocation
- **CPU Allocation**: vCPU count and CPU units
  - Supports 0.25, 0.5, 1, 2 vCPUs
  - Converted to CPU units (256-2048)
- **Memory Allocation**: Memory in GB and MB
  - Supports 0.5GB to 12GB configurations
  - Automatic conversion between units
- Instance role ARN

### Auto-Scaling Configuration
- Auto-scaling configuration ARN and name
- Minimum and maximum instance counts
- Maximum concurrency per instance
- Scaling policies and thresholds

### Health Check Configuration
- Health check protocol and path
- Interval and timeout settings
- Healthy/unhealthy thresholds
- Health monitoring status

### Network Configuration
- Egress configuration (VPC connectivity)
- Ingress configuration (traffic settings)
- Custom domain associations
- SSL certificate management

### Operations History
- Deployment operations
- Configuration updates
- Operation status and timestamps
- Operation success/failure tracking

### CloudWatch Metrics
- **CPU Utilization**: Latest, hourly average/maximum
- **Memory Utilization**: Memory usage statistics
- **Request Count**: Total requests per hour
- **Response Time**: Average and maximum response times
- Metrics collection period information

## CPU and Memory Allocation Tracking

The monitor provides detailed resource allocation information:

### CPU Tracking
- **vCPU Values**: 0.25, 0.5, 1.0, 2.0 vCPUs
- **CPU Units**: Converted to 256-2048 CPU units
- **Utilization**: CloudWatch CPU utilization metrics
- **Scaling**: CPU-based auto-scaling triggers

### Memory Tracking
- **Memory Configurations**: 0.5GB to 12GB
- **Unit Conversion**: GB and MB representations
- **Utilization**: Memory usage from CloudWatch
- **Optimization**: Memory allocation recommendations

### Resource Optimization
- Resource allocation vs utilization analysis
- Right-sizing recommendations
- Cost optimization insights
- Performance tuning suggestions

## Service Monitoring

### Status Tracking
- Service lifecycle states
- Deployment status monitoring
- Health check results
- Error condition detection

### Performance Monitoring
- Request throughput analysis
- Response time trends
- Error rate monitoring
- Capacity utilization

### Cost Analysis
- Resource allocation costs
- Auto-scaling cost impact
- Regional cost comparisons
- Optimization opportunities

## Integration

Can be imported and used programmatically:

```python
from monitors.apprunner.apprunner_monitor import AppRunnerMonitor

# Initialize monitor
monitor = AppRunnerMonitor(regions=['us-east-1'], profile='dev')

# Run monitoring
monitor.run(\n    service_names=['my-web-app'],\n    include_metrics=True,\n    include_operations=True\n)
```

## Output Formats

Supports JSON output (default) and can be configured through the base monitoring framework for different output formats and destinations.

## Error Handling

- Graceful handling of unsupported regions
- Service-specific error isolation
- Fallback for unavailable CloudWatch metrics
- Operation history retrieval failures
- Comprehensive error logging

## Performance Considerations

- **Region Filtering**: Automatically filters to supported App Runner regions
- **Selective Monitoring**: Optional operations and metrics collection
- **Efficient API Usage**: Optimized API calls for service details
- **Parallel Processing**: Concurrent region monitoring

## Use Cases

- **Resource Management**: Track CPU and memory allocations
- **Performance Monitoring**: Monitor application performance metrics
- **Cost Optimization**: Analyze resource utilization for cost savings
- **Deployment Tracking**: Monitor service deployments and operations
- **Auto-scaling Analysis**: Track scaling events and configurations
- **Health Monitoring**: Monitor service health and availability
