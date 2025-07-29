# ECR Monitor

Comprehensive monitoring for Amazon ECR (Elastic Container Registry) repositories and container images.

## Features

- **Multi-region monitoring**: Monitor ECR repositories across all AWS regions
- **Repository analysis**: Get detailed information about repositories and configurations
- **Image tracking**: Monitor container images, sizes, and tags
- **Storage utilization**: Track repository sizes and storage costs
- **Vulnerability scanning**: Monitor image vulnerability scan results
- **Policy monitoring**: Check repository and lifecycle policies
- **CloudWatch metrics**: Repository size and image count metrics
- **Security analysis**: Image scanning configurations and results

## Usage

### Basic Usage

```bash
# Monitor all ECR repositories across all regions
python3 ecr_monitor.py

# Monitor specific regions
python3 ecr_monitor.py --regions us-east-1 us-west-2

# Monitor specific repositories
python3 ecr_monitor.py --repositories my-app web-frontend api-backend
```

### Advanced Options

```bash
# Skip detailed image information (faster execution)
python3 ecr_monitor.py --no-images

# Skip vulnerability scan results
python3 ecr_monitor.py --no-vulnerabilities

# Skip CloudWatch metrics
python3 ecr_monitor.py --no-metrics

# Use specific AWS profile
python3 ecr_monitor.py --profile production

# Monitor specific repositories with full details
python3 ecr_monitor.py --repositories prod-app --regions us-east-1
```

## Output Information

### Repository Details
- Repository name, ARN, and URI
- Registry ID and region
- Creation timestamp
- Image tag mutability settings
- Encryption configuration
- Image scanning configuration

### Image Information
- Image digest and tags
- Image size in bytes and human-readable format
- Push timestamp and manifest media type
- Artifact media type
- Registry information

### Storage Utilization
- Total repository size in bytes/GB/TB
- Image count per repository
- Average image size calculations
- Storage growth trends

### Vulnerability Scanning
- Scan status and completion time
- Findings count by severity (CRITICAL, HIGH, MEDIUM, LOW)
- Total vulnerability count
- Enhanced findings information
- Scan-on-push configuration

### Policy Information
- Repository access policies
- Lifecycle policy rules
- Policy evaluation timestamps
- Policy compliance status

### CloudWatch Metrics
- Repository size over time
- Image count trends
- 7-day historical data
- Growth rate analysis

## Image Size Tracking

The monitor provides comprehensive image size information:

### Repository Level
- Total repository size across all images
- Number of images in repository
- Average image size calculations
- Size estimates for large repositories

### Image Level
- Individual image sizes in bytes
- Human-readable size formatting (KB/MB/GB)
- Size comparisons between image versions
- Storage optimization opportunities

### Regional Analysis
- Total storage usage per region
- Repository distribution across regions
- Cost estimation data
- Storage consolidation insights

## Security Monitoring

### Vulnerability Scanning
- Automated scan results tracking
- Severity-based vulnerability counts
- Scan status monitoring (IN_PROGRESS, COMPLETE, FAILED)
- Enhanced vulnerability findings
- Scan configuration validation

### Policy Compliance
- Repository policy presence and content
- Lifecycle policy configurations
- Access control validation
- Policy best practices checking

## Integration

Can be imported and used programmatically:

```python
from monitors.ecr.ecr_monitor import ECRMonitor

# Initialize monitor
monitor = ECRMonitor(regions=['us-east-1'], profile='dev')

# Run monitoring
monitor.run(\n    repository_names=['my-app'],\n    include_images=True,\n    include_vulnerabilities=True\n)
```

## Performance Considerations

- **Image Sampling**: For repositories with many images, samples first 50 images to avoid API limits
- **Size Estimation**: For large repositories, estimates total size based on sample data
- **Batch Processing**: Efficient API calls with batch image describe operations
- **Configurable Depth**: Optional detailed scanning for faster execution

## Output Formats

Supports JSON output (default) and can be configured through the base monitoring framework for different output formats and destinations.

## Error Handling

- Graceful handling of missing permissions
- Repository-specific error isolation
- Fallback for unavailable vulnerability scans
- PolicyNotFoundException handling
- Comprehensive error logging

## Use Cases

- **Storage Cost Management**: Track repository sizes and growth
- **Security Compliance**: Monitor vulnerability scan results
- **Image Lifecycle Management**: Track image versions and cleanup opportunities
- **Policy Compliance**: Ensure proper repository and lifecycle policies
- **Multi-region Analysis**: Compare repository distribution across regions
