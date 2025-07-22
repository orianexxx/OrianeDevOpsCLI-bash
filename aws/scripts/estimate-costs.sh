#!/bin/bash

# Resource Cost Estimation script
# Uses AWS Cost Explorer to estimate the costs of resources

set -euo pipefail

# Load common utilities and environment
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/utils/common.sh"

# Initialize script
init_script "Resource Cost Estimation" "Estimate AWS resource costs" true

# Ensure required environment variables are set
require_aws
log "INFO" "Starting Resource Cost Estimation..."

# Define time period (e.g., last 30 days)
START_DATE=$(date -d '30 days ago' '+%Y-%m-%d')
END_DATE=$(date '+%Y-%m-%d')

# Estimate costs
estimate_costs() {
    info "Getting cost estimates from ${START_DATE} to ${END_DATE}"
    
    local result
    if result=$(aws ce get-cost-and-usage \
        --time-period Start=${START_DATE},End=${END_DATE} \
        --granularity MONTHLY \
        --metrics "BlendedCost" \
        --query 'ResultsByTime[0].Total.BlendedCost.Amount' \
        --output text 2>/dev/null); then
        success "Estimated cost for period: \$${result} USD"
        
        # Get cost by service
        local service_costs
        if service_costs=$(aws ce get-cost-and-usage \
            --time-period Start=${START_DATE},End=${END_DATE} \
            --granularity MONTHLY \
            --metrics "BlendedCost" \
            --group-by Type=DIMENSION,Key=SERVICE \
            --query 'ResultsByTime[0].Groups[].[Keys[0],Metrics.BlendedCost.Amount]' \
            --output table 2>/dev/null); then
            info "Cost breakdown by service:"
            echo "${service_costs}"
        fi
    else
        error "Failed to get cost information. Make sure Cost Explorer is enabled."
    fi
}

estimate_costs
