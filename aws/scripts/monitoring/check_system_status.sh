#!/bin/bash

# Oriane DevOps CLI - AWS System Status Monitoring
# Provides comprehensive monitoring of AWS resources with enhanced Python integration
# Supports both basic monitoring (AWS CLI) and enhanced monitoring (Python system)

# Source common utilities if available
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_UTILS="${SCRIPT_DIR}/../utils/common.sh"
PYTHON_WRAPPER="${SCRIPT_DIR}/aws-monitor-wrapper.sh"
PYTHON_MAIN="${SCRIPT_DIR}/../../../aws-service-monitor/main.py"
if [[ -f "$COMMON_UTILS" ]]; then
    source "$COMMON_UTILS"
else
    # Basic logging functions if common utils not available
    info() { echo "[INFO] $*"; }
    warn() { echo "[WARN] $*" >&2; }
    error() { echo "[ERROR] $*" >&2; }
    success() { echo "[SUCCESS] $*"; }
fi

# Global variables for enhanced monitoring
ENHANCED_MODE=false
OUTPUT_FORMAT="table"
OUTPUT_DIR=""
REGIONS=""
PROFILE=""
INTERACTIVE_MODE=true
PARALLEL_EXECUTION=true
INCLUDE_METRICS=false

# Function to display help/usage
show_usage() {
    cat << 'EOF'
AWS System Status Monitor - Enhanced Version

Usage: check_system_status.sh [SERVICE] [OPTIONS]

Services:
    ec2                Monitor EC2 instances (basic mode)
    eks                Monitor EKS clusters (basic mode)
    ecs                Monitor ECS services (basic mode)
    all                Monitor all basic services (default)
    enhanced           Enable enhanced monitoring with Python system

Enhanced Monitoring Options:
    --service SERVICE  Specific service(s) for enhanced monitoring
                      (lambda,ec2,ecs,dynamodb,sqs,vpc,route53,etc.)
    --regions REGIONS  Comma-separated list of AWS regions
    --profile PROFILE  AWS profile to use
    --format FORMAT    Output format: table, json, csv, html, all (default: table)
    --output-dir DIR   Directory for report files (default: ./reports)
    --parallel         Run monitors in parallel (default)
    --sequential       Run monitors sequentially
    --include-metrics  Include CloudWatch metrics
    --non-interactive  Non-interactive mode
    --help, -h         Show this help message

Basic Mode Examples:
    check_system_status.sh                    # Monitor all basic services
    check_system_status.sh ec2                # Monitor only EC2
    check_system_status.sh --non-interactive  # Non-interactive mode

Enhanced Mode Examples:
    check_system_status.sh enhanced                           # All services with enhanced monitoring
    check_system_status.sh enhanced --service lambda,ec2      # Specific services
    check_system_status.sh enhanced --format json             # JSON output
    check_system_status.sh enhanced --format html --output-dir /tmp/reports
    check_system_status.sh enhanced --regions us-east-1,us-west-2
    check_system_status.sh enhanced --profile production --include-metrics

EOF
}

# Function to parse command line arguments
parse_arguments() {
    local args=("$@")
    local i=0
    local service_specified=false
    
    while [[ $i -lt ${#args[@]} ]]; do
        case "${args[i]}" in
            --help|-h)
                show_usage
                exit 0
                ;;
            enhanced)
                if [[ $service_specified == false ]]; then
                    ENHANCED_MODE=true
                    service_specified=true
                fi
                ;;
            ec2|eks|ecs|all)
                if [[ $service_specified == false ]]; then
                    SERVICE_TYPE="${args[i]}"
                    service_specified=true
                fi
                ;;
            --service)
                if [[ $((i + 1)) -lt ${#args[@]} ]]; then
                    ENHANCED_SERVICES="${args[$((i + 1))]}"
                    ((i += 1))
                else
                    error "--service requires a value"
                    exit 1
                fi
                ;;
            --regions)
                if [[ $((i + 1)) -lt ${#args[@]} ]]; then
                    REGIONS="${args[$((i + 1))]}"
                    ((i += 1))
                else
                    error "--regions requires a value"
                    exit 1
                fi
                ;;
            --profile)
                if [[ $((i + 1)) -lt ${#args[@]} ]]; then
                    PROFILE="${args[$((i + 1))]}"
                    ((i += 1))
                else
                    error "--profile requires a value"
                    exit 1
                fi
                ;;
            --format)
                if [[ $((i + 1)) -lt ${#args[@]} ]]; then
                    OUTPUT_FORMAT="${args[$((i + 1))]}"
                    case "$OUTPUT_FORMAT" in
                        table|json|csv|html|all)
                            # Valid format
                            ;;
                        *)
                            error "Invalid format: $OUTPUT_FORMAT. Valid formats: table, json, csv, html, all"
                            exit 1
                            ;;
                    esac
                    ((i += 1))
                else
                    error "--format requires a value"
                    exit 1
                fi
                ;;
            --output-dir)
                if [[ $((i + 1)) -lt ${#args[@]} ]]; then
                    OUTPUT_DIR="${args[$((i + 1))]}"
                    ((i += 1))
                else
                    error "--output-dir requires a value"
                    exit 1
                fi
                ;;
            --parallel)
                PARALLEL_EXECUTION=true
                ;;
            --sequential)
                PARALLEL_EXECUTION=false
                ;;
            --include-metrics)
                INCLUDE_METRICS=true
                ;;
            --non-interactive)
                INTERACTIVE_MODE=false
                ;;
            --debug|--force|--yes)
                # Skip these flags but don't error
                ;;
            --*)
                error "Unknown option: ${args[i]}"
                show_usage
                exit 1
                ;;
            *)
                if [[ $service_specified == false ]]; then
                    SERVICE_TYPE="${args[i]}"
                    service_specified=true
                fi
                ;;
        esac
        ((i += 1))
    done
    
    # Set defaults
    if [[ $service_specified == false ]]; then
        SERVICE_TYPE="all"
    fi
}

# Function to check if Python monitoring system is available
check_python_system() {
    if [[ ! -f "$PYTHON_WRAPPER" ]]; then
        warn "Python monitoring wrapper not found at: $PYTHON_WRAPPER"
        return 1
    fi
    
    if [[ ! -f "$PYTHON_MAIN" ]]; then
        warn "Python monitoring system not found at: $PYTHON_MAIN"
        return 1
    fi
    
    # Check if python3 is available
    if ! command -v python3 &> /dev/null; then
        warn "python3 is not available. Install python3 to use enhanced monitoring"
        return 1
    fi
    
    return 0
}

# Function to run enhanced monitoring using Python system
run_enhanced_monitoring() {
    local service="$1"
    
    info "Running enhanced monitoring with Python system"
    
    if ! check_python_system; then
        error "Python monitoring system is not available"
        error "Falling back to basic monitoring mode"
        ENHANCED_MODE=false
        return 1
    fi
    
    # Build Python wrapper command arguments
    local wrapper_args=()
    
    # Determine service argument for Python system
    if [[ -n "${ENHANCED_SERVICES:-}" ]]; then
        wrapper_args=("service" "$ENHANCED_SERVICES")
    elif [[ "$service" == "enhanced" || "$service" == "all" ]]; then
        wrapper_args=("all")
    else
        # Map basic services to Python equivalents
        case "$service" in
            ec2) wrapper_args=("service" "ec2") ;;
            ecs) wrapper_args=("service" "ecs") ;;
            eks) wrapper_args=("service" "eks") ;;
            *) wrapper_args=("all") ;;
        esac
    fi
    
    # Add regions if specified
    if [[ -n "$REGIONS" ]]; then
        wrapper_args+=("--regions" "$REGIONS")
    fi
    
    # Add profile if specified
    if [[ -n "$PROFILE" ]]; then
        wrapper_args+=("--profile" "$PROFILE")
    fi
    
    # Add output format (translate table to json for Python system)
    local python_format="$OUTPUT_FORMAT"
    if [[ "$OUTPUT_FORMAT" == "table" ]]; then
        python_format="json"
    fi
    wrapper_args+=("--output-format" "$python_format")
    
    # Add output directory if specified
    if [[ -n "$OUTPUT_DIR" ]]; then
        wrapper_args+=("--output-dir" "$OUTPUT_DIR")
    fi
    
    # Add execution mode
    if [[ "$PARALLEL_EXECUTION" == "true" ]]; then
        wrapper_args+=("--parallel")
    else
        wrapper_args+=("--sequential")
    fi
    
    # Add metrics if requested
    if [[ "$INCLUDE_METRICS" == "true" ]]; then
        wrapper_args+=("--include-metrics")
    fi
    
    info "Executing enhanced monitoring: $PYTHON_WRAPPER ${wrapper_args[*]}"
    
    # Execute the Python monitoring system
    if "$PYTHON_WRAPPER" "${wrapper_args[@]}"; then
        success "Enhanced monitoring completed successfully"
        return 0
    else
        local exit_code=$?
        error "Enhanced monitoring failed with exit code $exit_code"
        return $exit_code
    fi
}

# Function to check AWS CLI availability
check_aws_cli() {
    if ! command -v aws &> /dev/null; then
        error "AWS CLI is not installed or not in PATH"
        return 1
    fi
    
    # Test AWS credentials
    if ! aws sts get-caller-identity &> /dev/null; then
        error "AWS credentials not configured. Run 'aws configure' first"
        return 1
    fi
    
    return 0
}

# Function to describe EC2 instances
check_ec2_instances() {
    info "Checking EC2 Instances..."
    echo "==========================================="
    
    local instances
    instances=$(aws ec2 describe-instances \
        --query 'Reservations[*].Instances[*].{Instance:InstanceId,Type:InstanceType,State:State.Name,Name:Tags[?Key==`Name`]|[0].Value,LaunchTime:LaunchTime}' \
        --output table 2>/dev/null)
    
    if [[ $? -eq 0 ]]; then
        if [[ -n "$instances" && "$instances" != *"None"* ]]; then
            echo "$instances"
        else
            warn "No EC2 instances found in this region"
        fi
    else
        error "Failed to retrieve EC2 instances. Check your AWS credentials and region"
    fi
    echo
}

# Function to check EKS clusters
check_eks_clusters() {
    info "Checking EKS Clusters..."
    echo "==========================================="
    
    local clusters
    clusters=$(aws eks list-clusters --query 'clusters[]' --output text 2>/dev/null)
    
    if [[ $? -eq 0 ]]; then
        if [[ -n "$clusters" ]]; then
            for cluster in $clusters; do
                echo "Cluster: $cluster"
                aws eks describe-cluster --name "$cluster" \
                    --query 'cluster.{Status:status,Version:version,Endpoint:endpoint,CreatedAt:createdAt}' \
                    --output table 2>/dev/null
                echo
            done
        else
            warn "No EKS clusters found in this region"
        fi
    else
        error "Failed to retrieve EKS clusters. Check your AWS credentials and permissions"
    fi
}

# Function to describe running ECS services
check_ecs_services() {
    info "Checking ECS Services..."
    echo "==========================================="
    
    local clusters
    clusters=$(aws ecs list-clusters --query 'clusterArns[]' --output text 2>/dev/null)
    
    if [[ $? -ne 0 ]]; then
        error "Failed to retrieve ECS clusters. Check your AWS credentials and permissions"
        return 1
    fi
    
    if [[ -z "$clusters" ]]; then
        warn "No ECS clusters found in this region"
        return 0
    fi
    
    for cluster in $clusters; do
        local cluster_name
        cluster_name=$(basename "$cluster")
        echo "ECS Cluster: $cluster_name"
        echo "-------------------------------------------"
        
        local services
        services=$(aws ecs list-services --cluster "$cluster" --query 'serviceArns[]' --output text 2>/dev/null)
        
        if [[ -n "$services" ]]; then
            for service in $services; do
                aws ecs describe-services --cluster "$cluster" --services "$service" \
                    --query 'services[0].{ServiceName:serviceName,Status:status,TaskDefinition:taskDefinition,RunningCount:runningCount,PendingCount:pendingCount,DesiredCount:desiredCount}' \
                    --output table 2>/dev/null
            done
        else
            warn "No services found in cluster: $cluster_name"
        fi
        echo
    done
}

# Function to offer export options after basic monitoring
offer_export_options() {
    echo
    echo "==========================================="
    info "Monitoring completed. Export options:"
    echo "==========================================="
    echo "1) Export to text report"
    echo "2) Run enhanced monitoring with Python"
    echo "3) Return to main menu"
    echo "4) Exit"
    echo
    
    while true; do
        echo -n "Select an option [1-4]: "
        read -r choice
        
        case "$choice" in
            1)
                export_basic_report
                break
                ;;
            2)
                info "Switching to enhanced monitoring..."
                launch_comprehensive_monitoring
                break
                ;;
            3)
                info "Returning to main menu"
                break
                ;;
            4)
                info "Goodbye!"
                exit 0
                ;;
            *)
                error "Invalid option. Please select 1-4."
                ;;
        esac
    done
}

# Function to launch comprehensive monitoring interface directly
launch_comprehensive_monitoring() {
    local comprehensive_script="${SCRIPT_DIR}/comprehensive-monitor.sh"
    
    if [[ -f "$comprehensive_script" ]]; then
        info "Launching comprehensive monitoring interface..."
        bash "$comprehensive_script"
    else
        error "Comprehensive monitoring script not found at: $comprehensive_script"
        warn "Falling back to Python enhanced monitoring..."
        ENHANCED_MODE=true
        run_enhanced_monitoring "all"
    fi
}

# Function to export basic monitoring report to text file
export_basic_report() {
    local timestamp=$(date +"%Y%m%d_%H%M%S")
    local report_file="aws_system_status_${timestamp}.txt"
    local report_dir="./reports"
    
    # Create reports directory if it doesn't exist
    mkdir -p "$report_dir"
    local full_path="${report_dir}/${report_file}"
    
    info "Generating system status report..."
    
    # Generate the report
    {
        echo "AWS System Status Report"
        echo "Generated: $(date)"
        echo "Region: $(aws configure get region 2>/dev/null || echo 'us-east-1')"
        echo "Profile: ${AWS_PROFILE:-default}"
        echo "==============================================="
        echo
        
        # Re-run the checks and capture output
        echo "EC2 INSTANCES:"
        echo "=============="
        aws ec2 describe-instances \
            --query 'Reservations[*].Instances[*].{Instance:InstanceId,Type:InstanceType,State:State.Name,Name:Tags[?Key==`Name`]|[0].Value,LaunchTime:LaunchTime}' \
            --output table 2>/dev/null || echo "No EC2 instances found or access denied"
        echo
        
        echo "EKS CLUSTERS:"
        echo "============="
        local clusters=$(aws eks list-clusters --query 'clusters[]' --output text 2>/dev/null)
        if [[ -n "$clusters" ]]; then
            for cluster in $clusters; do
                echo "Cluster: $cluster"
                aws eks describe-cluster --name "$cluster" \
                    --query 'cluster.{Status:status,Version:version,Endpoint:endpoint,CreatedAt:createdAt}' \
                    --output table 2>/dev/null
                echo
            done
        else
            echo "No EKS clusters found"
        fi
        echo
        
        echo "ECS SERVICES:"
        echo "============="
        local ecs_clusters=$(aws ecs list-clusters --query 'clusterArns[]' --output text 2>/dev/null)
        if [[ -n "$ecs_clusters" ]]; then
            for ecs_cluster in $ecs_clusters; do
                local cluster_name=$(basename "$ecs_cluster")
                echo "ECS Cluster: $cluster_name"
                local services=$(aws ecs list-services --cluster "$ecs_cluster" --query 'serviceArns[]' --output text 2>/dev/null)
                if [[ -n "$services" ]]; then
                    for service in $services; do
                        aws ecs describe-services --cluster "$ecs_cluster" --services "$service" \
                            --query 'services[0].{ServiceName:serviceName,Status:status,TaskDefinition:taskDefinition,RunningCount:runningCount,PendingCount:pendingCount,DesiredCount:desiredCount}' \
                            --output table 2>/dev/null
                    done
                else
                    echo "No services found in cluster: $cluster_name"
                fi
                echo
            done
        else
            echo "No ECS clusters found"
        fi
        
        echo "==============================================="
        echo "Report generated at: $(date)"
    } > "$full_path"
    
    if [[ -f "$full_path" ]]; then
        success "System status report exported to: $full_path"
        info "Report size: $(du -h "$full_path" | cut -f1)"
    else
        error "Failed to create report file: $full_path"
    fi
}

# Function to run basic monitoring (original functionality)
run_basic_monitoring() {
    local service_type="$1"
    
    info "Running basic monitoring mode"
    
    # Apply profile if specified
    if [[ -n "$PROFILE" ]]; then
        info "Using AWS profile: $PROFILE"
        export AWS_PROFILE="$PROFILE"
    fi
    
    # Check if AWS CLI is available and configured
    if ! check_aws_cli; then
        return 1
    fi
    
    # Get current AWS region (could be overridden by --regions but basic mode uses single region)
    local current_region
    if [[ -n "$REGIONS" ]]; then
        # Use first region from specified regions for basic mode
        current_region=$(echo "$REGIONS" | cut -d',' -f1)
        info "Using specified region: $current_region"
        export AWS_DEFAULT_REGION="$current_region"
    else
        current_region=$(aws configure get region 2>/dev/null || echo "us-east-1")
    fi
    info "Monitoring AWS resources in region: $current_region"
    echo
    
    # Check the AWS systems based on choice
    case "$service_type" in
        "ec2")
            check_ec2_instances
            ;;
        "eks")
            check_eks_clusters
            ;;
        "ecs")
            check_ecs_services
            ;;
        "all")
            check_ec2_instances
            check_eks_clusters
            check_ecs_services
            ;;
        *)
            error "Invalid service type: $service_type"
            show_usage
            return 1
            ;;
    esac
    
    return 0
}

# Enhanced main execution function
main() {
    # Parse command line arguments
    parse_arguments "$@"
    
    info "AWS System Status Monitor starting..."
    
    # Handle interactive vs non-interactive mode for region/profile prompts
    if [[ "$INTERACTIVE_MODE" == "true" && "$ENHANCED_MODE" == "true" && -z "$PROFILE" && -z "$REGIONS" ]]; then
        # In interactive enhanced mode, we could prompt for regions/profiles
        # For now, we'll proceed with defaults and let the Python system handle it
        info "Running in interactive enhanced mode"
    elif [[ "$INTERACTIVE_MODE" == "false" ]]; then
        info "Running in non-interactive mode"
    fi
    
    local exit_code=0
    
    if [[ "$ENHANCED_MODE" == "true" ]]; then
        # Run enhanced monitoring with Python system
        if run_enhanced_monitoring "${SERVICE_TYPE:-enhanced}"; then
            success "Enhanced monitoring completed successfully"
        else
            warn "Enhanced monitoring failed, attempting fallback to basic monitoring"
            if run_basic_monitoring "${SERVICE_TYPE:-all}"; then
                success "Basic monitoring fallback completed successfully"
            else
                error "Both enhanced and basic monitoring failed"
                exit_code=1
            fi
        fi
    else
        # Run basic monitoring (original functionality)
        if run_basic_monitoring "${SERVICE_TYPE:-all}"; then
            success "Basic monitoring completed successfully"
        else
            error "Basic monitoring failed"
            exit_code=1
        fi
    fi
    
    # Display completion message and options
    if [[ "$exit_code" -eq 0 ]]; then
        if [[ "$ENHANCED_MODE" == "true" && -n "$OUTPUT_DIR" ]]; then
            info "Enhanced monitoring reports saved to: $OUTPUT_DIR"
            if [[ "$OUTPUT_FORMAT" != "table" ]]; then
                info "Output format: $OUTPUT_FORMAT"
            fi
        fi
        success "System status monitoring completed"
        
        # Offer export options in interactive mode
        if [[ "$INTERACTIVE_MODE" == "true" && "$ENHANCED_MODE" == "false" ]]; then
            offer_export_options
        fi
    else
        error "System status monitoring failed"
    fi
    
    return $exit_code
}

# Run main function with all arguments
main "$@"

