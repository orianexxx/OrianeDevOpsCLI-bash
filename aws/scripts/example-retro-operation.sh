#!/bin/bash

# =============================================================================
# Example Retro-Styled AWS Operation Script
# =============================================================================
# Demonstrates the usage of all retro utility modules for consistent styling
# across AWS operation scripts. This serves as a template for implementing
# retro styling in new and existing scripts.
# =============================================================================

set -euo pipefail

# Get script directory and source utilities
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UTILS_DIR="$(cd "${SCRIPT_DIR}/utils" && pwd)"

# shellcheck source=utils/common.sh
source "${UTILS_DIR}/common.sh"

# Script-specific usage function
usage() {
    retro_banner "EXAMPLE RETRO OPERATION" "Demonstrating all retro utilities"
    
    cat << EOF

Usage: $(basename "${0}") [OPTIONS]

This script demonstrates the complete retro styling system for AWS operations.
It showcases all available utility functions for consistent user experience.

Options:
    --demo-type TYPE     Type of demo (prompts, messages, progress, all) [default: all]
    --skip-prompts       Skip interactive prompts demonstration
    --aws-simulate       Simulate AWS operations (requires credentials)
    -f, --force          Force execution without confirmation
    -y, --yes            Auto-confirm all prompts
    -d, --debug          Enable debug output
    -h, --help           Show this help message

Demo Types:
    prompts             Demonstration of retro prompt utilities
    messages            Demonstration of retro message utilities  
    progress            Demonstration of retro progress utilities
    aws-ops             Demonstration with simulated AWS operations
    all                 Full demonstration of all utilities

Examples:
    $(basename "${0}") --demo-type prompts     # Show only prompt demos
    $(basename "${0}") --aws-simulate          # Include AWS operation simulation
    $(basename "${0}") --force --debug         # Run with debug and force modes

EOF
}

# Configuration variables
DEMO_TYPE="all"
SKIP_PROMPTS="false"
AWS_SIMULATE="false"

# Parse script-specific arguments
parse_script_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --demo-type)
                DEMO_TYPE="$2"
                shift 2
                ;;
            --skip-prompts)
                SKIP_PROMPTS="true"
                shift
                ;;
            --aws-simulate)
                AWS_SIMULATE="true"
                shift
                ;;
            *)
                # Let common.sh handle standard args
                break
                ;;
        esac
    done
}

# Demonstrate retro prompt utilities
demo_prompts() {
    retro_banner "RETRO PROMPTS DEMONSTRATION" "Interactive elements with retro styling"
    
    if [[ "$SKIP_PROMPTS" == "true" ]]; then
        retro_info_banner "Prompts skipped" "Use --skip-prompts=false to enable interactive demos"
        return
    fi
    
    # Simple confirmation
    retro_info "Testing simple confirmation prompt..."
    if retro_confirm "Do you want to continue with the demo?" "y" "simple"; then
        retro_success "Great! Continuing with the demonstration."
    else
        retro_warning "Demo cancelled by user."
        return
    fi
    
    # Banner-style confirmation for important operations
    if retro_confirm "This simulates a critical operation. Proceed?" "n" "banner"; then
        retro_success_banner "Critical operation confirmed"
    else
        retro_warning_banner "Critical operation cancelled"
    fi
    
    # Multiple choice selection
    retro_info "Testing multiple choice selection..."
    local deployment_type
    deployment_type=$(retro_choice_confirm "Select deployment environment:" "Development" "Staging" "Production")
    retro_success "Selected environment: $deployment_type"
    
    # Text input with validation
    retro_info "Testing text input with validation..."
    local aws_region
    aws_region=$(retro_input "Enter AWS region" "us-east-1" "validate_aws_region" "true")
    retro_success "AWS region entered: $aws_region"
    
    # File selection
    retro_info "Testing file selection..."
    local config_file
    config_file=$(retro_file_prompt "Select configuration file" "${PROJECT_ROOT}/.env" "false")
    retro_success "Configuration file: $config_file"
    
    retro_success_banner "Prompts demonstration completed!"
}

# Validate AWS region (example validator)
validate_aws_region() {
    local region="$1"
    local valid_regions=("us-east-1" "us-east-2" "us-west-1" "us-west-2" "eu-west-1" "eu-central-1")
    
    for valid_region in "${valid_regions[@]}"; do
        if [[ "$region" == "$valid_region" ]]; then
            return 0
        fi
    done
    
    retro_error "Invalid AWS region. Valid regions: ${valid_regions[*]}"
    return 1
}

# Demonstrate retro message utilities
demo_messages() {
    retro_banner "RETRO MESSAGES DEMONSTRATION" "Various message types and styling"
    
    # Inline messages
    retro_info "This is an informational message"
    retro_success "This is a success message"
    retro_warning "This is a warning message"
    retro_error "This is an error message"
    retro_debug "This is a debug message (only visible if DEBUG=true)"
    
    echo
    
    # Message banners
    retro_info_banner "Information Banner" "Additional details about the information"
    retro_success_banner "Operation Successful" "All components deployed successfully"
    retro_warning_banner "Potential Issue Detected" "Please review the configuration"
    retro_error_banner "Operation Failed" "Check logs for detailed error information"
    
    # Status boxes
    retro_status_box "success" "Database connection established"
    retro_status_box "warning" "Certificate expires in 30 days"
    retro_status_box "error" "Failed to connect to external service"
    retro_status_box "info" "System maintenance scheduled"
    retro_status_box "pending" "Waiting for user confirmation"
    
    # Step indicators
    retro_info "Demonstrating step progress indicators..."
    retro_step 1 5 "Initialize environment" "completed"
    retro_step 2 5 "Configure AWS resources" "completed"
    retro_step 3 5 "Deploy application" "active"
    retro_step 4 5 "Run health checks" "pending"
    retro_step 5 5 "Cleanup temporary resources" "pending"
    
    echo
    
    # Notice boxes
    retro_notice_box "Remember to backup your data before proceeding with the operation. This is especially important for production deployments." "tip"
    retro_notice_box "This operation will modify AWS resources and may incur costs. Please review the pricing information." "note"
    
    # Critical alert (use sparingly)
    retro_critical_alert "This is a critical system alert - immediate attention required!"
    
    retro_success_banner "Messages demonstration completed!"
}

# Demonstrate retro progress utilities  
demo_progress() {
    retro_banner "RETRO PROGRESS DEMONSTRATION" "Progress bars, spinners, and indicators"
    
    # Simple progress bar
    retro_info "Demonstrating basic progress bar..."
    local start_time=$(date +%s)
    for i in {0..10}; do
        retro_progress_bar_advanced "$i" 10 30 "Installing packages" "$start_time"
        sleep 0.3
    done
    
    echo
    
    # Animated progress
    retro_info "Demonstrating animated progress..."
    retro_animated_progress 3 "Configuring services" 25
    
    echo
    
    # Spinners with different styles
    retro_info "Demonstrating various spinner styles..."
    
    for style in "dots" "bars" "arrows" "retro" "matrix"; do
        (sleep 2) &
        local bg_pid=$!
        retro_spinner_enhanced "$bg_pid" "Loading with $style spinner" "$style"
        wait "$bg_pid"
    done
    
    # Pulsing dots
    retro_pulse_dots 3 "Synchronizing data"
    
    # Loading fill
    retro_loading_fill 2 "Deploying application" 30
    
    # Countdown
    retro_info "Demonstrating countdown timer..."
    retro_countdown 5 "Deployment starting in"
    
    # Timer demonstration
    retro_timer_start "demo_operation"
    sleep 2
    retro_timer_stop "demo_operation"
    
    # Step-by-step process
    retro_info "Demonstrating step-by-step process execution..."
    local steps=("Validate configuration" "Create AWS resources" "Deploy application" "Run tests" "Cleanup")
    retro_process_steps steps 0.5
    
    # Wait indicators
    retro_info "Demonstrating wait indicators..."
    retro_wait_for_input "Press any key to continue..." "pulse"
    
    retro_success_banner "Progress demonstration completed!"
}

# Demonstrate AWS operation simulation
demo_aws_operations() {
    retro_banner "AWS OPERATIONS SIMULATION" "Retro-styled AWS interaction demo"
    
    if [[ "$AWS_SIMULATE" != "true" ]]; then
        retro_info_banner "AWS simulation skipped" "Use --aws-simulate to enable AWS operation demos"
        return
    fi
    
    # Check AWS availability
    if ! command -v aws > /dev/null 2>&1; then
        retro_error_banner "AWS CLI not found" "Please install AWS CLI to run AWS simulations"
        return
    fi
    
    # Simulate AWS credential check
    retro_info "Checking AWS credentials..."
    if aws sts get-caller-identity > /dev/null 2>&1; then
        retro_success "AWS credentials validated"
        
        # Simulate listing S3 buckets with retro progress
        retro_info "Listing S3 buckets..."
        (aws s3 ls > /tmp/s3_buckets.txt 2>&1) &
        local aws_pid=$!
        retro_spinner_enhanced "$aws_pid" "Retrieving S3 bucket list" "dots"
        wait "$aws_pid"
        
        if [[ -f "/tmp/s3_buckets.txt" ]]; then
            local bucket_count=$(wc -l < /tmp/s3_buckets.txt)
            retro_success "Found $bucket_count S3 buckets"
            rm -f /tmp/s3_buckets.txt
        fi
        
    else
        retro_error_banner "AWS Authentication Failed" "Please configure your AWS credentials"
        return
    fi
    
    retro_success_banner "AWS operations simulation completed!"
}

# Main demonstration controller
run_demo() {
    case "$DEMO_TYPE" in
        "prompts")
            demo_prompts
            ;;
        "messages")
            demo_messages
            ;;
        "progress")
            demo_progress
            ;;
        "aws-ops")
            demo_aws_operations
            ;;
        "all")
            demo_prompts
            demo_messages
            demo_progress
            demo_aws_operations
            ;;
        *)
            retro_error_banner "Invalid demo type: $DEMO_TYPE"
            usage
            exit 1
            ;;
    esac
}

# Main script logic
main() {
    # Parse script-specific arguments first
    parse_script_args "$@"
    
    # Initialize script with retro styling
    init_script "EXAMPLE RETRO OPERATION" "Comprehensive demonstration of retro utilities" "false"
    
    # Parse common arguments
    parse_args "$@"
    
    # Show configuration
    retro_info_banner "Demo Configuration" "Settings for this demonstration"
    echo "Demo Type: $DEMO_TYPE"
    echo "Skip Prompts: $SKIP_PROMPTS"
    echo "AWS Simulate: $AWS_SIMULATE"
    echo "Force Mode: ${FORCE:-false}"
    echo "Debug Mode: ${DEBUG:-false}"
    echo
    
    # Run the demonstration
    run_demo
    
    # Final summary
    retro_success_banner "DEMONSTRATION COMPLETED" "All retro utilities have been showcased"
    
    retro_notice_box "You can now use these retro utilities in your own AWS operation scripts by sourcing the common.sh utilities and using the retro_* functions." "tip"
}

# Run main function with all arguments
main "$@"
