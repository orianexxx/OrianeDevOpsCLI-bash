#!/bin/bash

# Oriane DevOps CLI - Main Menu Program
# Interactive menu-driven interface for DevOps operations

# Establish script directory for the installed environment
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="${SCRIPT_DIR}"

# Source common utilities
source "${PROJECT_ROOT}/scripts/utils/common.sh" || {
    echo "Error: Could not load common utilities from ${PROJECT_ROOT}/scripts/utils/common.sh" >&2
    exit 1
}

# Menu options and their corresponding scripts
declare -A MENU_OPTIONS
MENU_OPTIONS=(
    ["Setup SSL & DNS"]="setup-ssl-dns"
    ["Build Image"]="build-image"
    ["Push to ECR"]="push-ecr" 
    ["Deploy to App Runner"]="deploy-apprunner"
    ["Deploy to EKS"]="deploy-eks"
    ["Check System Status"]="check-system-status"
    ["Advanced AWS Monitoring"]="advanced-aws-monitoring"
    ["Generate Kubernetes Config"]="generate-k8s-config"
    ["Destroy Resources"]="destroy-resources"
    ["Exit"]="exit"
)

# Menu order for consistent display
MENU_ORDER=(
    "Setup SSL & DNS"
    "Build Image"
    "Push to ECR"
    "Deploy to App Runner" 
    "Deploy to EKS"
    "Check System Status"
    "Advanced AWS Monitoring"
    "Generate Kubernetes Config"
    "Destroy Resources"
    "Exit"
)

# Script mappings
declare -A SCRIPT_PATHS
SCRIPT_PATHS=(
    ["setup-ssl-dns"]="${PROJECT_ROOT}/scripts/deploy/setup-ssl-dns.sh"
    ["build-image"]="${PROJECT_ROOT}/scripts/build/build-image.sh"
    ["push-ecr"]="${PROJECT_ROOT}/scripts/deploy/push-ecr.sh"
    ["deploy-apprunner"]="${PROJECT_ROOT}/scripts/deploy/deploy-apprunner.sh"
    ["deploy-eks"]="${PROJECT_ROOT}/scripts/deploy/deploy-eks.sh"
    ["check-system-status"]="${PROJECT_ROOT}/scripts/monitoring/check_system_status.sh"
    ["advanced-aws-monitoring"]="${PROJECT_ROOT}/scripts/monitoring/comprehensive-monitor.sh"
    ["generate-k8s-config"]="${PROJECT_ROOT}/scripts/deploy/generate-k8s-config.sh"
    ["destroy-resources"]="${PROJECT_ROOT}/scripts/infrastructure/destroy-resources.sh"
)

# Global flags
NON_INTERACTIVE=false
MENU_CHOICE=""

# Function to display usage information
usage() {
    cat << EOF
Usage: $(basename "$0") [OPTIONS] [COMMAND]

Interactive DevOps CLI for Oriane Cloud SDK operations.

OPTIONS:
    --non-interactive    Run in non-interactive mode (requires COMMAND)
    --help, -h          Show this help message

COMMANDS:
    setup-ssl-dns      Setup SSL certificates and DNS
    build-image         Build Docker image
    push-ecr           Push image to Amazon ECR
    deploy-apprunner   Deploy to AWS App Runner
    deploy-eks         Deploy to Amazon EKS
    check-system-status Check basic AWS system status (EC2, ECS, EKS)
    advanced-aws-monitoring Perform advanced AWS monitoring
    generate-k8s-config Generate Kubernetes manifests
    destroy-resources  Destroy AWS resources
    exit              Exit the program

EXAMPLES:
    # Interactive mode (default)
    $(basename "$0")
    
    # Non-interactive mode
    $(basename "$0") --non-interactive build-image
    $(basename "$0") --non-interactive push-ecr --tag latest
    
ENVIRONMENT:
    Set DEBUG=true for verbose logging
    Set FORCE=true to skip confirmation prompts
    
EOF
}

# Function to check if a command is available
check_command() {
    local cmd="$1"
    command -v "$cmd" > /dev/null 2>&1
}

# Function to display menu using fzf
show_fzf_menu() {
    local options=""
    for option in "${MENU_ORDER[@]}"; do
        options+="$option"$'\n'
    done
    
    echo "$options" | fzf \
        --prompt="Oriane DevOps > " \
        --header="Select an operation:" \
        --height=40% \
        --layout=reverse \
        --border \
        --info=inline
}

# Function to display menu using whiptail
show_whiptail_menu() {
    local menu_items=()
    local i=1
    
    for option in "${MENU_ORDER[@]}"; do
        menu_items+=("$i" "$option")
        ((i++))
    done
    
    local choice
    choice=$(whiptail \
        --title "Oriane DevOps CLI" \
        --menu "Select an operation:" \
        15 60 8 \
        "${menu_items[@]}" \
        3>&1 1>&2 2>&3)
    
    if [[ -n "$choice" ]] && [[ "$choice" =~ ^[0-9]+$ ]] && [[ "$choice" -ge 1 ]] && [[ "$choice" -le "${#MENU_ORDER[@]}" ]]; then
        echo "${MENU_ORDER[$((choice-1))]}"
    fi
}

# Function to display menu using text fallback
show_text_menu() {
    echo
    info "Oriane DevOps CLI - Main Menu"
    echo "======================================"
    
    local i=1
    for option in "${MENU_ORDER[@]}"; do
        echo "  $i) $option"
        ((i++))
    done
    
    echo
    echo -n "Select an option (1-${#MENU_ORDER[@]}): "
    
    local choice
    read -r choice
    
    if [[ "$choice" =~ ^[0-9]+$ ]] && [[ "$choice" -ge 1 ]] && [[ "$choice" -le "${#MENU_ORDER[@]}" ]]; then
        echo "${MENU_ORDER[$((choice-1))]}"
    else
        error "Invalid selection. Please choose a number between 1 and ${#MENU_ORDER[@]}."
        return 1
    fi
}

# Function to display menu with fallback options
show_menu() {
    local selection
    
    # Try fzf first
    if check_command "fzf"; then
        debug "Using fzf for menu display"
        selection=$(show_fzf_menu)
    # Fallback to whiptail
    elif check_command "whiptail"; then
        debug "Using whiptail for menu display"
        selection=$(show_whiptail_menu)
    # Final fallback to text menu
    else
        debug "Using text fallback for menu display"
        selection=$(show_text_menu)
    fi
    
    echo "$selection"
}

# Function to execute selected operation
execute_operation() {
    local operation="$1"
    shift
    local args=("$@")
    
    debug "Executing operation: $operation with args: ${args[*]}"
    
    case "$operation" in
        "exit")
            info "Goodbye!"
            exit 0
            ;;
        *)
            local script_key="${MENU_OPTIONS[$operation]}"
            local script_path="${SCRIPT_PATHS[$script_key]}"
            
            if [[ -z "$script_path" ]]; then
                error "Unknown operation: $operation"
                return 1
            fi
            
            if [[ ! -f "$script_path" ]]; then
                error "Script not found: $script_path"
                return 1
            fi
            
            if [[ ! -x "$script_path" ]]; then
                debug "Making script executable: $script_path"
                chmod +x "$script_path"
            fi
            
            info "Executing: $operation"
            debug "Script path: $script_path"
            debug "Arguments: ${args[*]}"
            
            # Execute the script with arguments
            if [[ "$NON_INTERACTIVE" == "true" ]]; then
                args+=("--non-interactive")
            fi
            
            bash "$script_path" "${args[@]}"
            local exit_code=$?
            
            if [[ $exit_code -eq 0 ]]; then
                success "Operation completed successfully: $operation"
            else
                error "Operation failed: $operation (exit code: $exit_code)"
                return $exit_code
            fi
            ;;
    esac
}

# Function to validate operation name
validate_operation() {
    local operation="$1"
    
    for menu_option in "${MENU_ORDER[@]}"; do
        if [[ "$menu_option" == "$operation" ]]; then
            return 0
        fi
    done
    
    # Check if it's a script key
    for script_key in "${!SCRIPT_PATHS[@]}"; do
        if [[ "$script_key" == "$operation" ]]; then
            # Find corresponding menu option
            for menu_option in "${!MENU_OPTIONS[@]}"; do
                if [[ "${MENU_OPTIONS[$menu_option]}" == "$script_key" ]]; then
                    MENU_CHOICE="$menu_option"
                    return 0
                fi
            done
        fi
    done
    
    return 1
}

# Function to run interactive mode
run_interactive_mode() {
    info "Starting Oriane DevOps CLI in interactive mode"
    
    while true; do
        local selection
        selection=$(show_menu)
        
        if [[ -z "$selection" ]]; then
            warn "No selection made. Exiting."
            exit 0
        fi
        
        execute_operation "$selection"
        
        # Check if user wants to continue
        if [[ "$selection" == "Exit" ]]; then
            break
        fi
        
        echo
        if ! confirm "Would you like to perform another operation?" "y"; then
            info "Goodbye!"
            break
        fi
        
        echo
    done
}

# Function to run non-interactive mode
run_non_interactive_mode() {
    local operation="$1"
    shift
    local args=("$@")
    
    info "Running in non-interactive mode: $operation"
    
    if ! validate_operation "$operation"; then
        error "Invalid operation: $operation"
        error "Available operations: ${!MENU_OPTIONS[*]} ${!SCRIPT_PATHS[*]}"
        exit 1
    fi
    
    # Use MENU_CHOICE if it was set by validate_operation
    if [[ -n "$MENU_CHOICE" ]]; then
        operation="$MENU_CHOICE"
    fi
    
    execute_operation "$operation" "${args[@]}"
}

# Parse command line arguments
parse_command_line() {
    local operation=""
    local remaining_args=()
    
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --non-interactive)
                NON_INTERACTIVE=true
                debug "Non-interactive mode enabled"
                shift
                ;;
            --help|-h)
                usage
                exit 0
                ;;
            --force|-f)
                export FORCE=true
                debug "Force mode enabled"
                shift
                ;;
            --yes|-y)
                export YES=true
                debug "Auto-confirm mode enabled"
                shift
                ;;
            --debug|-d)
                export DEBUG=true
                debug "Debug mode enabled"
                shift
                ;;
            --*)
                # Pass through script-specific options
                remaining_args+=("$1")
                # If the next argument exists and doesn't start with --, it's a value for this option
                if [[ $# -gt 1 ]] && [[ ! "$2" =~ ^-- ]]; then
                    shift
                    remaining_args+=("$1")
                fi
                shift
                ;;
            *)
                if [[ -z "$operation" ]]; then
                    operation="$1"
                else
                    remaining_args+=("$1")
                fi
                shift
                ;;
        esac
    done
    
    # Validate non-interactive mode requires a command
    if [[ "$NON_INTERACTIVE" == "true" ]] && [[ -z "$operation" ]]; then
        error "Non-interactive mode requires a command"
        usage
        exit 1
    fi
    
    # Set global variables
    if [[ -n "$operation" ]]; then
        NON_INTERACTIVE=true
        run_non_interactive_mode "$operation" "${remaining_args[@]}"
    else
        run_interactive_mode
    fi
}

# Main function
main() {
    # Initialize script with common setup
    init_script "Oriane DevOps CLI" "Interactive DevOps operations menu" true
    
    # Check for required commands
    require_commands "bash"
    
    # Parse command line arguments
    if [[ $# -eq 0 ]]; then
        run_interactive_mode
    else
        parse_command_line "$@"
    fi
}

# Run main function with all arguments
main "$@"
