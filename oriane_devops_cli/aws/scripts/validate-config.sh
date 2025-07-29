#!/bin/bash

# Configuration Validation script
# Validates configurations before executing operations

set -euo pipefail

# Load common utilities and environment
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/utils/common.sh"

# Initialize script
init_script "Configuration Validation" "Validate configurations before operations" true

# Configuration variables
CONFIG_TYPE=""
CONFIG_FILE=""
RESOURCE_NAME=""
VALIDATION_LEVEL="basic"

# Usage
usage() {
    cat << EOF
Usage: $(basename "$0") [OPTIONS]

Validate configurations before executing AWS operations.

OPTIONS:
    --config-type TYPE      Type of configuration (kubernetes, terraform, docker, cloudformation)
    --config-file FILE      Path to configuration file
    --resource-name NAME    Name of the resource to validate
    --validation-level LVL  Validation level (basic, strict, complete) [default: basic]
    --help                  Show this help message

EXAMPLES:
    $(basename "$0") --config-type kubernetes --config-file deployment.yaml
    $(basename "$0") --config-type terraform --config-file main.tf --validation-level strict
    $(basename "$0") --config-type docker --config-file Dockerfile

EOF
}

# Parse arguments
parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --config-type)
                CONFIG_TYPE="$2"
                shift 2
                ;;
            --config-file)
                CONFIG_FILE="$2"
                shift 2
                ;;
            --resource-name)
                RESOURCE_NAME="$2"
                shift 2
                ;;
            --validation-level)
                VALIDATION_LEVEL="$2"
                shift 2
                ;;
            --help)
                usage
                exit 0
                ;;
            *)
                error "Unknown option: $1"
                usage
                exit 1
                ;;
        esac
    done
}

# Validate Kubernetes configurations
validate_kubernetes() {
    info "Validating Kubernetes configuration: $CONFIG_FILE"
    
    if ! command -v kubectl >/dev/null 2>&1; then
        warn "kubectl not found. Skipping Kubernetes validation."
        return 0
    fi
    
    # Basic syntax validation
    if kubectl apply --dry-run=client -f "$CONFIG_FILE" >/dev/null 2>&1; then
        success "Kubernetes configuration syntax is valid"
    else
        error "Kubernetes configuration syntax is invalid"
        return 1
    fi
    
    # Additional validations based on level
    if [[ "$VALIDATION_LEVEL" == "strict" ]] || [[ "$VALIDATION_LEVEL" == "complete" ]]; then
        # Check for required labels
        if ! grep -q "app:" "$CONFIG_FILE"; then
            warn "Missing 'app' label in Kubernetes configuration"
        fi
        
        # Check for resource limits
        if ! grep -q "resources:" "$CONFIG_FILE"; then
            warn "No resource limits specified in Kubernetes configuration"
        fi
    fi
    
    if [[ "$VALIDATION_LEVEL" == "complete" ]]; then
        # Validate against current cluster (if connected)
        if kubectl cluster-info >/dev/null 2>&1; then
            info "Validating against current Kubernetes cluster..."
            if kubectl apply --dry-run=server -f "$CONFIG_FILE" >/dev/null 2>&1; then
                success "Configuration is valid for current cluster"
            else
                warn "Configuration may have issues with current cluster"
            fi
        fi
    fi
}

# Validate Docker configurations
validate_docker() {
    info "Validating Docker configuration: $CONFIG_FILE"
    
    # Check if file is a Dockerfile
    if [[ "$(basename "$CONFIG_FILE")" == "Dockerfile"* ]]; then
        # Basic Dockerfile validation
        if ! grep -q "^FROM" "$CONFIG_FILE"; then
            error "Dockerfile must start with FROM instruction"
            return 1
        fi
        
        # Check for common issues
        if [[ "$VALIDATION_LEVEL" != "basic" ]]; then
            if grep -q "ADD.*http" "$CONFIG_FILE"; then
                warn "Consider using COPY instead of ADD for local files"
            fi
            
            if ! grep -q "USER" "$CONFIG_FILE"; then
                warn "Consider adding USER instruction for security"
            fi
        fi
        
        success "Dockerfile validation completed"
    elif [[ "$(basename "$CONFIG_FILE")" == "docker-compose"* ]]; then
        # Docker Compose validation
        if command -v docker-compose >/dev/null 2>&1; then
            if docker-compose -f "$CONFIG_FILE" config >/dev/null 2>&1; then
                success "Docker Compose configuration is valid"
            else
                error "Docker Compose configuration is invalid"
                return 1
            fi
        else
            warn "docker-compose not found. Basic syntax check only."
            # Basic YAML syntax check
            if command -v python3 >/dev/null 2>&1; then
                if python3 -c "import yaml; yaml.safe_load(open('$CONFIG_FILE'))" >/dev/null 2>&1; then
                    success "YAML syntax is valid"
                else
                    error "Invalid YAML syntax"
                    return 1
                fi
            fi
        fi
    fi
}

# Validate Terraform configurations
validate_terraform() {
    info "Validating Terraform configuration: $CONFIG_FILE"
    
    if ! command -v terraform >/dev/null 2>&1; then
        warn "terraform not found. Skipping Terraform validation."
        return 0
    fi
    
    local config_dir
    config_dir="$(dirname "$CONFIG_FILE")"
    
    # Initialize if needed
    if [[ ! -d "$config_dir/.terraform" ]]; then
        info "Initializing Terraform..."
        terraform -chdir="$config_dir" init -backend=false >/dev/null 2>&1 || warn "Terraform init failed"
    fi
    
    # Validate syntax
    if terraform -chdir="$config_dir" validate >/dev/null 2>&1; then
        success "Terraform configuration is valid"
    else
        error "Terraform configuration is invalid"
        terraform -chdir="$config_dir" validate
        return 1
    fi
    
    # Format check
    if [[ "$VALIDATION_LEVEL" != "basic" ]]; then
        if ! terraform -chdir="$config_dir" fmt -check >/dev/null 2>&1; then
            warn "Terraform files are not properly formatted. Run 'terraform fmt' to fix."
        fi
    fi
}

# Validate CloudFormation templates
validate_cloudformation() {
    info "Validating CloudFormation template: $CONFIG_FILE"
    
    require_aws
    
    # Validate template
    if aws cloudformation validate-template --template-body "file://$CONFIG_FILE" >/dev/null 2>&1; then
        success "CloudFormation template is valid"
    else
        error "CloudFormation template is invalid"
        aws cloudformation validate-template --template-body "file://$CONFIG_FILE" 2>&1 || true
        return 1
    fi
    
    # Additional checks
    if [[ "$VALIDATION_LEVEL" != "basic" ]]; then
        # Check for required sections
        local required_sections=("AWSTemplateFormatVersion" "Resources")
        for section in "${required_sections[@]}"; do
            if ! grep -q "$section" "$CONFIG_FILE"; then
                warn "CloudFormation template missing recommended section: $section"
            fi
        done
    fi
}

# Validate input parameters
validate_input() {
    if [[ -z "$CONFIG_TYPE" ]]; then
        error "Configuration type must be specified"
        usage
        exit 1
    fi
    
    if [[ -z "$CONFIG_FILE" ]]; then
        error "Configuration file must be specified"
        usage
        exit 1
    fi
    
    if [[ ! -f "$CONFIG_FILE" ]]; then
        error "Configuration file does not exist: $CONFIG_FILE"
        exit 1
    fi
    
    case "$VALIDATION_LEVEL" in
        "basic"|"strict"|"complete")
            ;;
        *)
            error "Invalid validation level: $VALIDATION_LEVEL. Use basic, strict, or complete."
            exit 1
            ;;
    esac
}

# Main function
main() {
    parse_arguments "$@"
    validate_input
    
    info "Starting configuration validation..."
    info "Configuration type: $CONFIG_TYPE"
    info "Configuration file: $CONFIG_FILE"
    info "Validation level: $VALIDATION_LEVEL"
    
    case "$CONFIG_TYPE" in
        "kubernetes"|"k8s")
            validate_kubernetes
            ;;
        "docker")
            validate_docker
            ;;
        "terraform"|"tf")
            validate_terraform
            ;;
        "cloudformation"|"cfn")
            validate_cloudformation
            ;;
        *)
            error "Unsupported configuration type: $CONFIG_TYPE"
            error "Supported types: kubernetes, docker, terraform, cloudformation"
            exit 1
            ;;
    esac
    
    success "Configuration validation completed!"
}

# Run main function
main "$@"
