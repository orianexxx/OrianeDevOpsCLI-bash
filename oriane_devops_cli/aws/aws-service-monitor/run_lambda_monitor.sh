#!/bin/bash

# AWS Lambda Monitor Runner Script
# Provides easy execution of Lambda monitoring with common configurations

set -e

# Script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MONITOR_SCRIPT="$SCRIPT_DIR/monitors/lambda/lambda_monitor.py"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default values
REGIONS=""
FUNCTIONS=""
PROFILE=""
NO_METRICS=false
NO_CONFIG=false
METRICS_DAYS=7
OUTPUT_FILE=""

# Help function
show_help() {
    echo -e "${BLUE}AWS Lambda Monitor Runner${NC}"
    echo ""
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  -r, --regions REGIONS        Comma-separated list of AWS regions (default: all regions)"
    echo "  -f, --functions FUNCTIONS    Comma-separated list of function names"
    echo "  -p, --profile PROFILE        AWS profile to use"
    echo "  --no-metrics                 Skip CloudWatch metrics collection"
    echo "  --no-config                  Skip detailed configuration collection"
    echo "  -d, --days DAYS             Number of days of metrics (default: 7)"
    echo "  -o, --output FILE           Output file path"
    echo "  --preset PRESET             Use predefined configuration preset"
    echo "  -h, --help                  Show this help message"
    echo ""
    echo "Presets:"
    echo "  quick          - Fast scan without metrics or detailed config"
    echo "  production     - Production monitoring with 7 days of metrics"
    echo "  deep-analysis  - Comprehensive analysis with 30 days of metrics"
    echo "  cost-analysis  - Focus on resource allocation and usage patterns"
    echo ""
    echo "Examples:"
    echo "  $0                                    # Monitor all Lambda functions"
    echo "  $0 --preset quick                    # Quick scan without metrics"
    echo "  $0 -r us-east-1,us-west-2           # Monitor specific regions"
    echo "  $0 -f my-function,other-function     # Monitor specific functions"
    echo "  $0 --preset production -p my-profile # Production monitoring with profile"
    echo "  $0 -d 30 -o lambda-report.json      # 30 days of metrics, save to file"
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -r|--regions)
            REGIONS="$2"
            shift 2
            ;;
        -f|--functions)
            FUNCTIONS="$2"
            shift 2
            ;;
        -p|--profile)
            PROFILE="$2"
            shift 2
            ;;
        --no-metrics)
            NO_METRICS=true
            shift
            ;;
        --no-config)
            NO_CONFIG=true
            shift
            ;;
        -d|--days)
            METRICS_DAYS="$2"
            shift 2
            ;;
        -o|--output)
            OUTPUT_FILE="$2"
            shift 2
            ;;
        --preset)
            PRESET="$2"
            shift 2
            ;;
        -h|--help)
            show_help
            exit 0
            ;;
        *)
            echo -e "${RED}Error: Unknown option $1${NC}" >&2
            show_help
            exit 1
            ;;
    esac
done

# Apply preset configurations
case "$PRESET" in
    quick)
        echo -e "${YELLOW}Using 'quick' preset: Fast scan without metrics or detailed config${NC}"
        NO_METRICS=true
        NO_CONFIG=true
        ;;
    production)
        echo -e "${YELLOW}Using 'production' preset: Standard monitoring with 7 days of metrics${NC}"
        METRICS_DAYS=7
        ;;
    deep-analysis)
        echo -e "${YELLOW}Using 'deep-analysis' preset: Comprehensive analysis with 30 days of metrics${NC}"
        METRICS_DAYS=30
        ;;
    cost-analysis)
        echo -e "${YELLOW}Using 'cost-analysis' preset: Focus on resource allocation patterns${NC}"
        METRICS_DAYS=14
        ;;
    "")
        # No preset specified, use defaults
        ;;
    *)
        echo -e "${RED}Error: Unknown preset '$PRESET'${NC}" >&2
        show_help
        exit 1
        ;;
esac

# Check if Python script exists
if [[ ! -f "$MONITOR_SCRIPT" ]]; then
    echo -e "${RED}Error: Lambda monitor script not found at $MONITOR_SCRIPT${NC}" >&2
    exit 1
fi

# Build command arguments
CMD_ARGS=()

if [[ -n "$REGIONS" ]]; then
    IFS=',' read -ra REGION_ARRAY <<< "$REGIONS"
    CMD_ARGS+=(--regions "${REGION_ARRAY[@]}")
fi

if [[ -n "$FUNCTIONS" ]]; then
    IFS=',' read -ra FUNCTION_ARRAY <<< "$FUNCTIONS"
    CMD_ARGS+=(--functions "${FUNCTION_ARRAY[@]}")
fi

if [[ -n "$PROFILE" ]]; then
    CMD_ARGS+=(--profile "$PROFILE")
fi

if [[ "$NO_METRICS" == true ]]; then
    CMD_ARGS+=(--no-metrics)
fi

if [[ "$NO_CONFIG" == true ]]; then
    CMD_ARGS+=(--no-config)
fi

if [[ -n "$METRICS_DAYS" ]]; then
    CMD_ARGS+=(--metrics-days "$METRICS_DAYS")
fi

# Set up output handling
if [[ -n "$OUTPUT_FILE" ]]; then
    # Ensure output directory exists
    OUTPUT_DIR=$(dirname "$OUTPUT_FILE")
    if [[ ! -d "$OUTPUT_DIR" ]]; then
        echo -e "${BLUE}Creating output directory: $OUTPUT_DIR${NC}"
        mkdir -p "$OUTPUT_DIR"
    fi
fi

# Print configuration summary
echo -e "${BLUE}AWS Lambda Monitor Configuration:${NC}"
echo -e "  Script: ${MONITOR_SCRIPT}"
if [[ -n "$REGIONS" ]]; then
    echo -e "  Regions: ${REGIONS}"
else
    echo -e "  Regions: ${YELLOW}All regions${NC}"
fi

if [[ -n "$FUNCTIONS" ]]; then
    echo -e "  Functions: ${FUNCTIONS}"
else
    echo -e "  Functions: ${YELLOW}All functions${NC}"
fi

if [[ -n "$PROFILE" ]]; then
    echo -e "  AWS Profile: ${PROFILE}"
fi

echo -e "  Metrics: $([[ "$NO_METRICS" == true ]] && echo "${RED}Disabled${NC}" || echo "${GREEN}Enabled${NC} (${METRICS_DAYS} days)")"
echo -e "  Detailed Config: $([[ "$NO_CONFIG" == true ]] && echo "${RED}Disabled${NC}" || echo "${GREEN}Enabled${NC}")"

if [[ -n "$OUTPUT_FILE" ]]; then
    echo -e "  Output: ${OUTPUT_FILE}"
fi

echo ""

# Execute the monitoring script
echo -e "${BLUE}Starting Lambda monitoring...${NC}"
echo ""

# Set environment variables for configuration if needed
if [[ -f "$SCRIPT_DIR/config/.env" ]]; then
    export $(grep -v '^#' "$SCRIPT_DIR/config/.env" | xargs)
fi

# Change to script directory to ensure proper imports
cd "$SCRIPT_DIR"

# Run the monitor
if [[ -n "$OUTPUT_FILE" ]]; then
    if python3 "$MONITOR_SCRIPT" "${CMD_ARGS[@]}" > "$OUTPUT_FILE"; then
        echo -e "${GREEN}✓ Lambda monitoring completed successfully${NC}"
        echo -e "  Results saved to: ${OUTPUT_FILE}"
        
        # Show file size and basic statistics
        if command -v jq >/dev/null 2>&1; then
            TOTAL_FUNCTIONS=$(jq -r '.summary.total_functions // 0' "$OUTPUT_FILE" 2>/dev/null || echo "N/A")
            TOTAL_REGIONS=$(jq -r '.summary.total_regions // 0' "$OUTPUT_FILE" 2>/dev/null || echo "N/A")
            echo -e "  Functions monitored: ${TOTAL_FUNCTIONS}"
            echo -e "  Regions scanned: ${TOTAL_REGIONS}"
        fi
        
        FILE_SIZE=$(ls -lh "$OUTPUT_FILE" | awk '{print $5}')
        echo -e "  Output file size: ${FILE_SIZE}"
    else
        echo -e "${RED}✗ Lambda monitoring failed${NC}" >&2
        exit 1
    fi
else
    if python3 "$MONITOR_SCRIPT" "${CMD_ARGS[@]}"; then
        echo ""
        echo -e "${GREEN}✓ Lambda monitoring completed successfully${NC}"
    else
        echo -e "${RED}✗ Lambda monitoring failed${NC}" >&2
        exit 1
    fi
fi

# Provide next steps
echo ""
echo -e "${BLUE}Next steps:${NC}"
if [[ -n "$OUTPUT_FILE" ]]; then
    echo -e "  • Review the results in: ${OUTPUT_FILE}"
    if command -v jq >/dev/null 2>&1; then
        echo -e "  • Extract function summary: jq '.summary' ${OUTPUT_FILE}"
        echo -e "  • List high-memory functions: jq '.functions[] | select(.memory_size > 1024) | .function_name' ${OUTPUT_FILE}"
        echo -e "  • Check error rates: jq '.functions[] | select(.metrics.error_rate > 1) | {name: .function_name, error_rate: .metrics.error_rate}' ${OUTPUT_FILE}"
    fi
else
    echo -e "  • Use ${YELLOW}-o filename.json${NC} to save results to a file for analysis"
fi

echo -e "  • Set up CloudWatch alarms for critical functions"
echo -e "  • Review resource allocation for cost optimization"
echo -e "  • Consider using ${YELLOW}--preset cost-analysis${NC} for cost-focused monitoring"
