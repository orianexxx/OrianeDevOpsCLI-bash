#!/bin/bash

# AWS Serverless Services Monitor Runner Script
# Runs Lambda, Batch, and SQS monitors together for comprehensive serverless monitoring

set -e

# Script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Monitor scripts
LAMBDA_SCRIPT="$SCRIPT_DIR/monitors/lambda/lambda_monitor.py"
BATCH_SCRIPT="$SCRIPT_DIR/monitors/batch/batch_monitor.py"
SQS_SCRIPT="$SCRIPT_DIR/monitors/sqs/sqs_monitor.py"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Default values
REGIONS=""
PROFILE=""
NO_METRICS=false
METRICS_DAYS=7
OUTPUT_DIR=""
RUN_LAMBDA=true
RUN_BATCH=true
RUN_SQS=true

# Help function
show_help() {
    echo -e "${BLUE}AWS Serverless Services Monitor Runner${NC}"
    echo ""
    echo "Monitors Lambda functions, Batch environments, and SQS queues across regions."
    echo ""
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  -r, --regions REGIONS        Comma-separated list of AWS regions (default: all regions)"
    echo "  -p, --profile PROFILE        AWS profile to use"
    echo "  --no-metrics                 Skip CloudWatch metrics collection"
    echo "  -d, --days DAYS             Number of days of metrics (default: 7)"
    echo "  -o, --output-dir DIR        Output directory for results (default: ./serverless-reports)"
    echo "  --lambda-only               Run only Lambda monitor"
    echo "  --batch-only                Run only Batch monitor"
    echo "  --sqs-only                  Run only SQS monitor"
    echo "  --skip-lambda               Skip Lambda monitoring"
    echo "  --skip-batch                Skip Batch monitoring"
    echo "  --skip-sqs                  Skip SQS monitoring"
    echo "  --preset PRESET             Use predefined configuration preset"
    echo "  -h, --help                  Show this help message"
    echo ""
    echo "Presets:"
    echo "  quick          - Fast scan without metrics for all services"
    echo "  production     - Production monitoring with 7 days of metrics"
    echo "  deep-analysis  - Comprehensive analysis with 30 days of metrics"
    echo "  cost-analysis  - Focus on resource allocation and cost optimization"
    echo ""
    echo "Examples:"
    echo "  $0                                    # Monitor all serverless services"
    echo "  $0 --preset quick                    # Quick scan of all services"
    echo "  $0 -r us-east-1,us-west-2           # Monitor specific regions"
    echo "  $0 --lambda-only -d 30              # Monitor only Lambda with 30 days metrics"
    echo "  $0 --skip-batch -p my-profile       # Skip Batch, use specific profile"
    echo "  $0 -o /tmp/reports --preset production # Save to custom directory"
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -r|--regions)
            REGIONS="$2"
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
        -d|--days)
            METRICS_DAYS="$2"
            shift 2
            ;;
        -o|--output-dir)
            OUTPUT_DIR="$2"
            shift 2
            ;;
        --lambda-only)
            RUN_LAMBDA=true
            RUN_BATCH=false
            RUN_SQS=false
            shift
            ;;
        --batch-only)
            RUN_LAMBDA=false
            RUN_BATCH=true
            RUN_SQS=false
            shift
            ;;
        --sqs-only)
            RUN_LAMBDA=false
            RUN_BATCH=false
            RUN_SQS=true
            shift
            ;;
        --skip-lambda)
            RUN_LAMBDA=false
            shift
            ;;
        --skip-batch)
            RUN_BATCH=false
            shift
            ;;
        --skip-sqs)
            RUN_SQS=false
            shift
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
        echo -e "${YELLOW}Using 'quick' preset: Fast scan without metrics${NC}"
        NO_METRICS=true
        METRICS_DAYS=1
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
        echo -e "${YELLOW}Using 'cost-analysis' preset: Focus on resource allocation and costs${NC}"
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

# Set default output directory if not specified
if [[ -z "$OUTPUT_DIR" ]]; then
    OUTPUT_DIR="$SCRIPT_DIR/serverless-reports"
fi

# Create output directory
if [[ ! -d "$OUTPUT_DIR" ]]; then
    echo -e "${BLUE}Creating output directory: $OUTPUT_DIR${NC}"
    mkdir -p "$OUTPUT_DIR"
fi

# Check if at least one monitor is enabled
if [[ "$RUN_LAMBDA" == false && "$RUN_BATCH" == false && "$RUN_SQS" == false ]]; then
    echo -e "${RED}Error: At least one monitor must be enabled${NC}" >&2
    exit 1
fi

# Validate script files exist
MISSING_SCRIPTS=()
if [[ "$RUN_LAMBDA" == true && ! -f "$LAMBDA_SCRIPT" ]]; then
    MISSING_SCRIPTS+=("Lambda: $LAMBDA_SCRIPT")
fi
if [[ "$RUN_BATCH" == true && ! -f "$BATCH_SCRIPT" ]]; then
    MISSING_SCRIPTS+=("Batch: $BATCH_SCRIPT")
fi
if [[ "$RUN_SQS" == true && ! -f "$SQS_SCRIPT" ]]; then
    MISSING_SCRIPTS+=("SQS: $SQS_SCRIPT")
fi

if [[ ${#MISSING_SCRIPTS[@]} -gt 0 ]]; then
    echo -e "${RED}Error: Missing monitor scripts:${NC}" >&2
    printf '%s\n' "${MISSING_SCRIPTS[@]}" >&2
    exit 1
fi

# Build common command arguments
CMD_ARGS=()

if [[ -n "$REGIONS" ]]; then
    IFS=',' read -ra REGION_ARRAY <<< "$REGIONS"
    CMD_ARGS+=(--regions "${REGION_ARRAY[@]}")
fi

if [[ -n "$PROFILE" ]]; then
    CMD_ARGS+=(--profile "$PROFILE")
fi

if [[ "$NO_METRICS" == true ]]; then
    CMD_ARGS+=(--no-metrics)
fi

if [[ -n "$METRICS_DAYS" ]]; then
    CMD_ARGS+=(--metrics-days "$METRICS_DAYS")
fi

# Print configuration summary
echo -e "${BLUE}AWS Serverless Services Monitor Configuration:${NC}"
echo -e "  Output Directory: ${OUTPUT_DIR}"

if [[ -n "$REGIONS" ]]; then
    echo -e "  Regions: ${REGIONS}"
else
    echo -e "  Regions: ${YELLOW}All regions${NC}"
fi

if [[ -n "$PROFILE" ]]; then
    echo -e "  AWS Profile: ${PROFILE}"
fi

echo -e "  Metrics: $([[ "$NO_METRICS" == true ]] && echo "${RED}Disabled${NC}" || echo "${GREEN}Enabled${NC} (${METRICS_DAYS} days)")"

echo -e "  Services to monitor:"
[[ "$RUN_LAMBDA" == true ]] && echo -e "    ${GREEN}✓${NC} Lambda Functions" || echo -e "    ${RED}✗${NC} Lambda Functions"
[[ "$RUN_BATCH" == true ]] && echo -e "    ${GREEN}✓${NC} Batch Environments" || echo -e "    ${RED}✗${NC} Batch Environments"
[[ "$RUN_SQS" == true ]] && echo -e "    ${GREEN}✓${NC} SQS Queues" || echo -e "    ${RED}✗${NC} SQS Queues"

echo ""

# Set environment variables for configuration if needed
if [[ -f "$SCRIPT_DIR/config/.env" ]]; then
    export $(grep -v '^#' "$SCRIPT_DIR/config/.env" | xargs)
fi

# Change to script directory to ensure proper imports
cd "$SCRIPT_DIR"

# Track timing and results
START_TIME=$(date +%s)
RESULTS=()

# Function to run a monitor
run_monitor() {
    local service_name="$1"
    local script_path="$2"
    local output_file="$3"
    local color="$4"
    
    echo -e "${color}Starting ${service_name} monitoring...${NC}"
    
    local monitor_start=$(date +%s)
    
    if python3 "$script_path" "${CMD_ARGS[@]}" > "$output_file" 2>&1; then
        local monitor_end=$(date +%s)
        local duration=$((monitor_end - monitor_start))
        echo -e "${GREEN}✓ ${service_name} monitoring completed in ${duration}s${NC}"
        
        # Get statistics if jq is available
        if command -v jq >/dev/null 2>&1; then
            local stats=$(jq -r "
                if .summary then
                    \"Resources: \" + (.summary.total_functions // .summary.total_compute_environments // .summary.total_queues // \"0\" | tostring) +
                    \", Regions: \" + (.summary.total_regions // \"0\" | tostring)
                else
                    \"Statistics unavailable\"
                end
            " "$output_file" 2>/dev/null || echo "Statistics unavailable")
            echo -e "  ${stats}"
        fi
        
        local file_size=$(ls -lh "$output_file" | awk '{print $5}')
        echo -e "  Output: ${output_file} (${file_size})"
        
        RESULTS+=("${service_name}:SUCCESS:${duration}s:${output_file}")
        return 0
    else
        local monitor_end=$(date +%s)
        local duration=$((monitor_end - monitor_start))
        echo -e "${RED}✗ ${service_name} monitoring failed after ${duration}s${NC}"
        echo -e "  Check ${output_file} for error details"
        
        RESULTS+=("${service_name}:FAILED:${duration}s:${output_file}")
        return 1
    fi
}

# Generate timestamp for file names
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")

# Run monitors
FAILED_MONITORS=()

if [[ "$RUN_LAMBDA" == true ]]; then
    OUTPUT_FILE="$OUTPUT_DIR/lambda_report_${TIMESTAMP}.json"
    if ! run_monitor "Lambda" "$LAMBDA_SCRIPT" "$OUTPUT_FILE" "$PURPLE"; then
        FAILED_MONITORS+=("Lambda")
    fi
    echo ""
fi

if [[ "$RUN_BATCH" == true ]]; then
    OUTPUT_FILE="$OUTPUT_DIR/batch_report_${TIMESTAMP}.json"
    # Add Batch-specific arguments
    BATCH_CMD_ARGS=("${CMD_ARGS[@]}")
    [[ "$NO_METRICS" == false ]] && BATCH_CMD_ARGS+=(--max-jobs 50)  # Limit jobs for performance
    
    if ! python3 "$BATCH_SCRIPT" "${BATCH_CMD_ARGS[@]}" > "$OUTPUT_FILE" 2>&1; then
        FAILED_MONITORS+=("Batch")
        echo -e "${RED}✗ Batch monitoring failed${NC}"
    else
        echo -e "${GREEN}✓ Batch monitoring completed${NC}"
        echo -e "  Output: ${OUTPUT_FILE}"
    fi
    echo ""
fi

if [[ "$RUN_SQS" == true ]]; then
    OUTPUT_FILE="$OUTPUT_DIR/sqs_report_${TIMESTAMP}.json"
    # Add SQS-specific arguments
    SQS_CMD_ARGS=("${CMD_ARGS[@]}")
    SQS_CMD_ARGS+=(--max-queues 500)  # Limit queues for performance
    
    if ! run_monitor "SQS" "$SQS_SCRIPT" "$OUTPUT_FILE" "$CYAN"; then
        FAILED_MONITORS+=("SQS")
    fi
    echo ""
fi

# Calculate total execution time
END_TIME=$(date +%s)
TOTAL_DURATION=$((END_TIME - START_TIME))

# Create summary report
SUMMARY_FILE="$OUTPUT_DIR/serverless_summary_${TIMESTAMP}.json"
echo -e "${BLUE}Creating summary report...${NC}"

# Generate summary JSON
cat > "$SUMMARY_FILE" << EOF
{
  "timestamp": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
  "execution_summary": {
    "total_duration_seconds": ${TOTAL_DURATION},
    "services_monitored": {
      "lambda": ${RUN_LAMBDA},
      "batch": ${RUN_BATCH},
      "sqs": ${RUN_SQS}
    },
    "configuration": {
      "regions": $(if [[ -n "$REGIONS" ]]; then echo "\"$REGIONS\""; else echo "\"all\""; fi),
      "profile": $(if [[ -n "$PROFILE" ]]; then echo "\"$PROFILE\""; else echo "null"; fi),
      "metrics_enabled": $([[ "$NO_METRICS" == true ]] && echo "false" || echo "true"),
      "metrics_days": ${METRICS_DAYS}
    },
    "results": [
EOF

# Add results
FIRST_RESULT=true
for result in "${RESULTS[@]}"; do
    IFS=':' read -ra RESULT_PARTS <<< "$result"
    SERVICE="${RESULT_PARTS[0]}"
    STATUS="${RESULT_PARTS[1]}"
    DURATION="${RESULT_PARTS[2]}"
    OUTPUT="${RESULT_PARTS[3]}"
    
    if [[ "$FIRST_RESULT" == false ]]; then
        echo "," >> "$SUMMARY_FILE"
    fi
    FIRST_RESULT=false
    
    echo -n "      {\"service\": \"$SERVICE\", \"status\": \"$STATUS\", \"duration\": \"$DURATION\", \"output_file\": \"$OUTPUT\"}" >> "$SUMMARY_FILE"
done

cat >> "$SUMMARY_FILE" << EOF

    ]
  },
  "output_directory": "${OUTPUT_DIR}",
  "files_generated": [
$(ls -1 "$OUTPUT_DIR"/*"${TIMESTAMP}"* | sed 's/^/    "/' | sed 's/$/"/' | paste -sd ',' -)
  ]
}
EOF

# Print final summary
echo ""
echo -e "${BLUE}╔═══════════════════════════════════════╗${NC}"
echo -e "${BLUE}║         MONITORING SUMMARY            ║${NC}"
echo -e "${BLUE}╚═══════════════════════════════════════╝${NC}"

echo -e "Total execution time: ${YELLOW}${TOTAL_DURATION}s${NC}"
echo -e "Output directory: ${YELLOW}${OUTPUT_DIR}${NC}"

echo ""
echo -e "${BLUE}Service Results:${NC}"
for result in "${RESULTS[@]}"; do
    IFS=':' read -ra RESULT_PARTS <<< "$result"
    SERVICE="${RESULT_PARTS[0]}"
    STATUS="${RESULT_PARTS[1]}"
    DURATION="${RESULT_PARTS[2]}"
    
    if [[ "$STATUS" == "SUCCESS" ]]; then
        echo -e "  ${GREEN}✓${NC} ${SERVICE}: ${STATUS} (${DURATION})"
    else
        echo -e "  ${RED}✗${NC} ${SERVICE}: ${STATUS} (${DURATION})"
    fi
done

if [[ ${#FAILED_MONITORS[@]} -eq 0 ]]; then
    echo ""
    echo -e "${GREEN}✓ All serverless monitoring completed successfully${NC}"
    echo -e "  Summary report: ${SUMMARY_FILE}"
    
    echo ""
    echo -e "${BLUE}Next steps:${NC}"
    echo -e "  • Review individual service reports in: ${OUTPUT_DIR}"
    echo -e "  • Check the summary report: ${SUMMARY_FILE}"
    if command -v jq >/dev/null 2>&1; then
        echo -e "  • Analyze combined data with jq for cross-service insights"
        echo -e "  • Example: jq '.summary' ${OUTPUT_DIR}/*_${TIMESTAMP}.json"
    fi
    echo -e "  • Set up CloudWatch dashboards for ongoing monitoring"
    echo -e "  • Consider automation with cron or scheduled tasks"
    
    exit 0
else
    echo ""
    echo -e "${RED}✗ Some monitors failed: ${FAILED_MONITORS[*]}${NC}"
    echo -e "  Check individual output files for error details"
    echo -e "  Summary report: ${SUMMARY_FILE}"
    exit 1
fi
