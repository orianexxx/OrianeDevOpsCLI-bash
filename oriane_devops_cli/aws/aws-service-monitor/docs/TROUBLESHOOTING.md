# AWS Service Monitor - Troubleshooting Guide

This guide helps you diagnose and resolve common issues with the AWS Service Monitor.

## Table of Contents

- [Quick Diagnostics](#quick-diagnostics)
- [Common Issues](#common-issues)
  - [Authentication and Permissions](#authentication-and-permissions)
  - [Network and Connectivity](#network-and-connectivity)
  - [Configuration Issues](#configuration-issues)
  - [Performance Issues](#performance-issues)
  - [Output and Formatting Issues](#output-and-formatting-issues)
- [Error Reference](#error-reference)
- [Debug Mode](#debug-mode)
- [Best Practices](#best-practices)
- [Getting Help](#getting-help)

## Quick Diagnostics

### Health Check Script

First, run the built-in health check to identify immediate issues:

```bash
# Quick system check
./scripts/health_check.sh

# Or run the diagnostic monitor
python3 -c "
from utils import test_aws_connectivity
from config import config
print('AWS Connectivity Test:')
test_aws_connectivity()
print(f'Current Configuration: {dict(config)}')
"
```

### Basic Connectivity Test

```bash
# Test AWS credentials
aws sts get-caller-identity

# Test specific service access
aws lambda list-functions --max-items 1
aws ec2 describe-regions --region-names us-east-1
```

### Environment Check

```bash
# Check Python version (requires 3.7+)
python3 --version

# Check installed packages
pip3 list | grep -E "(boto3|botocore)"

# Check environment variables
env | grep -E "(AWS_|OUTPUT_|LOG_)"
```

## Common Issues

### Authentication and Permissions

#### Issue: "Access Denied" or "UnauthorizedOperation"

**Symptoms:**
```
ERROR: UnauthorizedOperation: You are not authorized to perform this operation
ERROR: AccessDenied: User: arn:aws:iam::123456789012:user/monitoring is not authorized to perform: lambda:ListFunctions
```

**Solutions:**

1. **Check AWS Credentials:**
   ```bash
   # Verify credentials are configured
   aws configure list
   
   # Test basic access
   aws sts get-caller-identity
   
   # Check if specific profile works
   aws sts get-caller-identity --profile your-profile-name
   ```

2. **IAM Policy Requirements:**
   
   Create an IAM policy with the following permissions:
   ```json
   {
     "Version": "2012-10-17",
     "Statement": [
       {
         "Effect": "Allow",
         "Action": [
           "lambda:ListFunctions",
           "lambda:GetFunction",
           "lambda:ListTags",
           "ec2:DescribeInstances",
           "ec2:DescribeRegions",
           "ecs:ListClusters",
           "ecs:DescribeClusters",
           "ecs:ListServices",
           "dynamodb:ListTables",
           "dynamodb:DescribeTable",
           "sqs:ListQueues",
           "sqs:GetQueueAttributes",
           "vpc:DescribeVpcs",
           "vpc:DescribeSubnets",
           "route53:ListHostedZones",
           "amplify:ListApps",
           "batch:DescribeJobQueues",
           "cloudwatch:GetMetricStatistics"
         ],
         "Resource": "*"
       }
     ]
   }
   ```

3. **Profile Configuration:**
   ```bash
   # Set profile in environment
   export AWS_PROFILE=monitoring-profile
   
   # Or configure in .env file
   echo "AWS_PROFILE=monitoring-profile" >> .env
   ```

#### Issue: "Profile Not Found"

**Symptoms:**
```
ERROR: ProfileNotFound: The config profile (monitoring) could not be found
```

**Solutions:**
```bash
# List available profiles
aws configure list-profiles

# Create a new profile
aws configure --profile monitoring

# Or copy existing credentials
cp ~/.aws/credentials ~/.aws/credentials.backup
```

### Network and Connectivity

#### Issue: Connection Timeouts or Network Errors

**Symptoms:**
```
ERROR: ConnectTimeoutError: Connect timeout on endpoint URL
ERROR: EndpointConnectionError: Could not connect to the endpoint URL
```

**Solutions:**

1. **Check Network Connectivity:**
   ```bash
   # Test basic connectivity
   curl -I https://aws.amazon.com
   
   # Test specific AWS endpoint
   curl -I https://lambda.us-east-1.amazonaws.com
   
   # Check DNS resolution
   nslookup lambda.us-east-1.amazonaws.com
   ```

2. **Corporate Firewall/Proxy:**
   ```bash
   # Configure proxy in environment
   export HTTPS_PROXY=http://proxy.company.com:8080
   export HTTP_PROXY=http://proxy.company.com:8080
   
   # Or configure in boto3
   pip3 install requests[security]
   ```

3. **VPC/Security Group Issues:**
   - Ensure outbound HTTPS (443) traffic is allowed
   - Check if running in private subnet with NAT gateway
   - Verify VPC endpoints are configured correctly

#### Issue: SSL Certificate Errors

**Symptoms:**
```
ERROR: SSLError: [SSL: CERTIFICATE_VERIFY_FAILED] certificate verify failed
```

**Solutions:**
```bash
# Update certificates
pip3 install --upgrade certifi requests

# For corporate environments, add CA certificate
export SSL_CERT_FILE=/path/to/ca-bundle.crt

# Temporary workaround (not recommended for production)
export PYTHONHTTPSVERIFY=0
```

### Configuration Issues

#### Issue: "Module Not Found" or Import Errors

**Symptoms:**
```
ImportError: No module named 'boto3'
ModuleNotFoundError: No module named 'monitors.lambda.lambda_monitor'
```

**Solutions:**

1. **Install Dependencies:**
   ```bash
   # Run setup script
   ./setup.sh
   
   # Or manually install
   pip3 install -r requirements.txt
   
   # Check virtual environment
   which python3
   pip3 list
   ```

2. **Python Path Issues:**
   ```bash
   # Add project root to PYTHONPATH
   export PYTHONPATH="${PYTHONPATH}:$(pwd)"
   
   # Or use absolute imports
   python3 -c "import sys; sys.path.insert(0, '.'); import main"
   ```

#### Issue: Configuration Not Loading

**Symptoms:**
```
WARNING: Configuration file not found, using defaults
ERROR: Required configuration AWS_REGION not found
```

**Solutions:**

1. **Check .env File:**
   ```bash
   # Copy example configuration
   cp .env.example .env
   
   # Edit configuration
   nano .env
   
   # Verify file is readable
   cat .env | grep -v "^#" | grep -v "^$"
   ```

2. **Environment Variables:**
   ```bash
   # Set required variables
   export AWS_REGION=us-east-1
   export AWS_PROFILE=default
   export OUTPUT_FORMAT=json
   
   # Check all environment variables
   env | grep AWS_
   ```

### Performance Issues

#### Issue: Slow Monitoring Performance

**Symptoms:**
- Monitoring takes several minutes to complete
- High memory usage
- API rate limiting errors

**Solutions:**

1. **Enable Parallel Processing:**
   ```bash
   # Use parallel mode (default)
   python3 main.py --parallel
   
   # Adjust thread count in .env
   echo "MAX_THREADS=10" >> .env
   ```

2. **Optimize Regions:**
   ```bash
   # Monitor specific regions only
   python3 main.py --regions us-east-1,us-west-2
   
   # Skip regions without resources
   echo "SKIP_EMPTY_REGIONS=true" >> .env
   ```

3. **Reduce Metrics Collection:**
   ```bash
   # Disable metrics for faster execution
   python3 main.py --no-metrics
   
   # Reduce metrics timeframe
   python3 main.py --metrics-days 1
   ```

#### Issue: Memory Usage Too High

**Solutions:**
```bash
# Use streaming output
echo "STREAM_OUTPUT=true" >> .env

# Process services individually
for service in lambda ec2 ecs; do
    python3 main.py --service $service
done

# Enable garbage collection
python3 -c "import gc; gc.enable(); exec(open('main.py').read())"
```

#### Issue: API Rate Limiting

**Symptoms:**
```
ERROR: ThrottlingException: Rate exceeded
ERROR: RequestLimitExceeded: Request limit exceeded
```

**Solutions:**
```bash
# Increase retry configuration
echo "MAX_RETRIES=5" >> .env
echo "RETRY_DELAY=2" >> .env

# Use sequential processing to reduce API calls
python3 main.py --sequential

# Add delays between operations
echo "API_DELAY=1" >> .env
```

### Output and Formatting Issues

#### Issue: Empty or No Output

**Symptoms:**
- No output generated
- Empty JSON/CSV files
- Silent failures

**Solutions:**

1. **Check Output Configuration:**
   ```bash
   # Verify output format
   echo "OUTPUT_FORMAT=json" >> .env
   
   # Check output directory permissions
   mkdir -p ./reports
   ls -la ./reports
   
   # Test output manually
   python3 -c "
   from main import AWSServiceOrchestrator
   orch = AWSServiceOrchestrator()
   print('Available monitors:', list(orch.available_monitors.keys()))
   "
   ```

2. **Enable Verbose Logging:**
   ```bash
   # Set debug level
   export LOG_LEVEL=DEBUG
   
   # Or run with verbose flag
   python3 main.py --log-level DEBUG
   ```

#### Issue: Malformed JSON Output

**Symptoms:**
```
ERROR: json.decoder.JSONDecodeError: Expecting value: line 1 column 1 (char 0)
```

**Solutions:**
```bash
# Validate JSON output
python3 -c "
import json
with open('output.json') as f:
    try:
        json.load(f)
        print('JSON is valid')
    except json.JSONDecodeError as e:
        print(f'JSON error: {e}')
"

# Check for mixed output formats
grep -n "^{" output.json  # Should only be JSON
```

#### Issue: CSV Format Issues

**Solutions:**
```bash
# Verify CSV format
head -5 output.csv
wc -l output.csv

# Check for proper escaping
python3 -c "
import csv
with open('output.csv') as f:
    reader = csv.reader(f)
    for i, row in enumerate(reader):
        if i > 5: break
        print(f'Row {i}: {len(row)} columns')
"
```

## Error Reference

### AWS Error Codes

| Error Code | Cause | Solution |
|------------|-------|----------|
| `AccessDenied` | Missing IAM permissions | Add required permissions to IAM policy |
| `UnauthorizedOperation` | Insufficient permissions for operation | Grant specific operation permission |
| `InvalidParameterValue` | Invalid API parameter | Check parameter format and values |
| `ThrottlingException` | API rate limit exceeded | Implement exponential backoff |
| `ServiceUnavailable` | AWS service temporarily unavailable | Retry after delay |
| `EndpointConnectionError` | Network connectivity issue | Check network, proxy, DNS |
| `ProfileNotFound` | AWS profile doesn't exist | Configure AWS profile or check name |
| `NoCredentialsError` | No AWS credentials configured | Run `aws configure` |
| `TokenRefreshError` | Temporary credentials expired | Refresh AWS credentials |
| `InvalidUserID.NotFound` | IAM user doesn't exist | Verify IAM user exists |

### Python Error Codes

| Error | Cause | Solution |
|-------|-------|----------|
| `ModuleNotFoundError` | Missing Python package | Install with `pip3 install` |
| `FileNotFoundError` | Missing configuration file | Create `.env` file |
| `PermissionError` | File permission issues | Check file/directory permissions |
| `KeyError` | Missing configuration key | Add key to `.env` file |
| `ValueError` | Invalid configuration value | Check value format |
| `TypeError` | Incorrect data type | Verify parameter types |

## Debug Mode

### Enable Debug Logging

```bash
# Set debug environment
export DEBUG=true
export LOG_LEVEL=DEBUG
export VERBOSE=true

# Run with debug output
python3 main.py --log-level DEBUG 2>&1 | tee debug.log
```

### Debug Script

Create a debug script to collect diagnostics:

```bash
#!/bin/bash
# debug_info.sh

echo "=== AWS Service Monitor Debug Information ==="
echo "Date: $(date)"
echo "System: $(uname -a)"
echo ""

echo "=== Python Environment ==="
python3 --version
pip3 list | grep -E "(boto3|botocore)"
echo ""

echo "=== AWS Configuration ==="
aws configure list
aws sts get-caller-identity 2>&1
echo ""

echo "=== Environment Variables ==="
env | grep -E "(AWS_|OUTPUT_|LOG_|DEBUG|VERBOSE)" | sort
echo ""

echo "=== Network Connectivity ==="
curl -Is https://aws.amazon.com | head -1
nslookup lambda.us-east-1.amazonaws.com >/dev/null 2>&1 && echo "DNS OK" || echo "DNS Failed"
echo ""

echo "=== File Permissions ==="
ls -la .env* 2>/dev/null || echo "No .env files found"
ls -la main.py
echo ""

echo "=== Available Monitors ==="
python3 -c "
try:
    from main import AWSServiceOrchestrator
    orch = AWSServiceOrchestrator()
    print('Available:', list(orch.available_monitors.keys()))
except Exception as e:
    print(f'Error: {e}')
"
```

Run it with:
```bash
chmod +x debug_info.sh
./debug_info.sh > debug_report.txt
```

### Log Analysis

```bash
# Filter for errors
grep -i error debug.log

# Show warnings
grep -i warning debug.log

# Monitor API calls
grep -i "making api call" debug.log

# Check timing
grep -E "started|completed|finished" debug.log
```

## Best Practices

### Prevention

1. **Regular Updates:**
   ```bash
   # Update dependencies monthly
   pip3 install --upgrade boto3 botocore
   
   # Check for security updates
   pip3 audit
   ```

2. **Configuration Management:**
   ```bash
   # Keep configuration in version control (without secrets)
   cp .env .env.template
   sed 's/=.*/=/' .env.template  # Remove values
   
   # Use proper secrets management
   echo "AWS_PROFILE=monitoring" >> .env  # Instead of hardcoding keys
   ```

3. **Monitoring and Alerting:**
   ```bash
   # Set up monitoring script
   cat > monitor_health.sh << 'EOF'
   #!/bin/bash
   if ! python3 main.py --service lambda --dry-run >/dev/null 2>&1; then
       echo "Monitor health check failed" | mail -s "AWS Monitor Alert" admin@company.com
   fi
   EOF
   
   # Add to crontab
   echo "0 */6 * * * /path/to/monitor_health.sh" | crontab -
   ```

### Recovery Procedures

1. **Reset to Known Good State:**
   ```bash
   # Backup current configuration
   cp .env .env.backup
   
   # Reset to defaults
   cp .env.example .env
   
   # Reinstall dependencies
   pip3 uninstall boto3 botocore -y
   pip3 install -r requirements.txt
   ```

2. **Partial Recovery:**
   ```bash
   # Test individual components
   python3 -c "from base_monitor import BaseMonitor; print('Base monitor OK')"
   python3 -c "from utils import setup_logging; print('Utils OK')"
   python3 -c "from config import config; print('Config OK')"
   
   # Test specific service
   python3 main.py --service lambda --dry-run
   ```

## Getting Help

### Documentation

- [README.md](../README.md) - Main documentation
- [OUTPUT_FORMATS.md](OUTPUT_FORMATS.md) - Output format reference
- [SCRIPT_EXAMPLES.md](../SCRIPT_EXAMPLES.md) - Usage examples

### Log Collection

When reporting issues, collect the following:

```bash
# Generate comprehensive debug report
./debug_info.sh > issue_report.txt

# Add recent logs
tail -100 ~/.aws/config ~/.aws/credentials 2>/dev/null >> issue_report.txt

# Include error output
python3 main.py --log-level DEBUG 2>&1 | tail -50 >> issue_report.txt
```

### Common Support Scenarios

1. **"Monitor returns empty results"**
   - Check IAM permissions for the specific service
   - Verify resources exist in the monitored regions
   - Enable debug logging to see API calls

2. **"Getting intermittent errors"**
   - Check network stability
   - Look for API rate limiting
   - Verify credential validity

3. **"Performance is very slow"**
   - Enable parallel processing
   - Reduce number of regions
   - Disable metrics collection temporarily

4. **"Can't install dependencies"**
   - Check Python version (3.7+ required)
   - Verify pip3 is available
   - Check network connectivity to PyPI

### Contact and Resources

- **AWS Documentation**: https://docs.aws.amazon.com/
- **Boto3 Documentation**: https://boto3.amazonaws.com/v1/documentation/api/latest/index.html
- **AWS Service Quotas**: https://docs.aws.amazon.com/general/latest/gr/aws-service-information.html

Remember to sanitize any logs or debug output before sharing - remove sensitive information like account IDs, credentials, or private resource names.
