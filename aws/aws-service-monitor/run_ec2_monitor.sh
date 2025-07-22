#!/bin/bash

# EC2 Monitor Runner Script
# 
# This script runs the EC2 monitoring tool with various configuration options.
# It provides comprehensive monitoring of EC2 instances across AWS regions.

set -e  # Exit on any error

# Script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
EC2_MONITOR_PATH="${SCRIPT_DIR}/monitors/ec2/ec2_monitor.py"

# Default values
REGIONS=""
INSTANCE_IDS=""
TAG_KEY=""
TAG_VALUE=""
PROFILE=""
OUTPUT_FORMAT="json"
OUTPUT_FILE=""
SKIP_METRICS="false"
SKIP_VOLUMES="false"
HELP="false"

# Function to display help
show_help() {
    cat << EOF
EC2 Monitor Runner Script

USAGE:
    $0 [OPTIONS]

DESCRIPTION:
    Comprehensive monitoring for EC2 instances across AWS regions.
    
    Features:
    - List all EC2 instances across regions
    - Get instance details: type, state, launch time  
    - Extract CPU, RAM, storage configurations
    - Monitor CPU utilization, network I/O
    - Check EBS volumes and attachments
    - Include instance tags and metadata

OPTIONS:
    --regions REGION1,REGION2    Comma-separated list of AWS regions to monitor
                                If not specified, monitors all available regions
    
    --instance-ids ID1,ID2       Comma-separated list of specific instance IDs to monitor
                                If not specified, monitors all instances
    
    --tag-key KEY               Tag key for filtering instances
    --tag-value VALUE           Tag value for filtering instances
                                (Both tag-key and tag-value must be specified together)
    
    --profile PROFILE           AWS profile to use (default: uses default profile)
    
    --output-format FORMAT      Output format: json or csv (default: json)
    --output-file FILE          Write output to file instead of stdout
    
    --skip-metrics              Skip CloudWatch metrics collection (faster execution)
    --skip-volumes              Skip EBS volume information collection
    
    --help                      Show this help message

ENVIRONMENT VARIABLES:
    AWS_REGION                  Default AWS region
    AWS_PROFILE                 Default AWS profile
    OUTPUT_FORMAT               Default output format
    OUTPUT_FILE                 Default output file

EXAMPLES:
    # Monitor all instances in all regions
    $0
    
    # Monitor instances in specific regions
    $0 --regions us-east-1,us-west-2
    
    # Monitor specific instances
    $0 --instance-ids i-1234567890abcdef0,i-0987654321fedcba0
    
    # Monitor instances with specific tags
    $0 --tag-key Environment --tag-value Production
    
    # Monitor with custom profile and output to file
    $0 --profile production --output-file ec2-report.json
    
    # Quick scan without metrics (faster)
    $0 --skip-metrics --skip-volumes
    
    # Monitor specific region with CSV output
    $0 --regions us-east-1 --output-format csv --output-file ec2-instances.csv

PREREQUISITES:
    - python3 with boto3 installed
    - AWS credentials configured (via AWS CLI, environment variables, or IAM role)
    - Required AWS permissions for EC2 and CloudWatch

EOF
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --regions)
            REGIONS="$2"
            shift 2
            ;;
        --instance-ids)
            INSTANCE_IDS="$2"
            shift 2
            ;;
        --tag-key)
            TAG_KEY="$2"
            shift 2
            ;;
        --tag-value)
            TAG_VALUE="$2"
            shift 2
            ;;
        --profile)
            PROFILE="$2"
            shift 2
            ;;
        --output-format)
            OUTPUT_FORMAT="$2"
            shift 2
            ;;
        --output-file)
            OUTPUT_FILE="$2"
            shift 2
            ;;
        --skip-metrics)
            SKIP_METRICS="true"
            shift
            ;;
        --skip-volumes)
            SKIP_VOLUMES="true"
            shift
            ;;
        --help)
            HELP="true"
            shift
            ;;
        *)
            echo "Unknown option: $1"
            echo "Use --help to see available options"
            exit 1
            ;;
    esac
done

# Show help if requested
if [[ "$HELP" == "true" ]]; then
    show_help
    exit 0
fi

# Validate prerequisites
if ! command -v python3 &> /dev/null; then
    echo "Error: python3 is not installed or not in PATH"
    exit 1
fi

if [[ ! -f "$EC2_MONITOR_PATH" ]]; then
    echo "Error: EC2 monitor script not found at $EC2_MONITOR_PATH"
    exit 1
fi

# Set environment variables
if [[ -n "$OUTPUT_FORMAT" ]]; then
    export OUTPUT_FORMAT="$OUTPUT_FORMAT"
fi

if [[ -n "$OUTPUT_FILE" ]]; then
    export OUTPUT_FILE="$OUTPUT_FILE"
fi

# Build python command arguments
PYTHON_ARGS=()

if [[ -n "$REGIONS" ]]; then
    IFS=',' read -ra REGION_ARRAY <<< "$REGIONS"
    PYTHON_ARGS+=(--regions "${REGION_ARRAY[@]}")
fi

if [[ -n "$INSTANCE_IDS" ]]; then
    IFS=',' read -ra ID_ARRAY <<< "$INSTANCE_IDS"
    PYTHON_ARGS+=(--instance-ids "${ID_ARRAY[@]}")
fi

if [[ -n "$TAG_KEY" && -n "$TAG_VALUE" ]]; then
    PYTHON_ARGS+=(--tag-key "$TAG_KEY" --tag-value "$TAG_VALUE")
elif [[ -n "$TAG_KEY" || -n "$TAG_VALUE" ]]; then
    echo "Error: Both --tag-key and --tag-value must be specified together"
    exit 1
fi

if [[ -n "$PROFILE" ]]; then
    PYTHON_ARGS+=(--profile "$PROFILE")
fi

if [[ "$SKIP_METRICS" == "true" ]]; then
    PYTHON_ARGS+=(--no-metrics)
fi

if [[ "$SKIP_VOLUMES" == "true" ]]; then
    PYTHON_ARGS+=(--no-volumes)
fi

# Display execution info
echo "========================================"
echo "       EC2 Monitor Execution"
echo "========================================"
echo "Timestamp: $(date)"
echo "Regions: ${REGIONS:-'All available regions'}"
echo "Instance IDs: ${INSTANCE_IDS:-'All instances'}"
echo "Tag Filter: ${TAG_KEY:+$TAG_KEY=$TAG_VALUE}"
echo "Profile: ${PROFILE:-'Default'}"
echo "Output Format: $OUTPUT_FORMAT"
echo "Output File: ${OUTPUT_FILE:-'stdout'}"
echo "Skip Metrics: $SKIP_METRICS"
echo "Skip Volumes: $SKIP_VOLUMES"
echo "========================================"
echo ""

# Execute the Python script
echo "Executing EC2 monitor..."
python3 "$EC2_MONITOR_PATH" "${PYTHON_ARGS[@]}"

# Check exit status
if [[ $? -eq 0 ]]; then
    echo ""
    echo "========================================"
    echo "EC2 monitoring completed successfully!"
    echo "========================================"
else
    echo ""
    echo "========================================"
    echo "EC2 monitoring failed!"
    echo "========================================"
    exit 1
fi
