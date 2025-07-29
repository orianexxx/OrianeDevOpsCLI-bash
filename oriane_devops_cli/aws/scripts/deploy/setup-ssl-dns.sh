#!/bin/bash

# =============================================================================
# SSL Certificate and DNS Setup Script - Oriane DevOps CLI
# =============================================================================
# This script manages SSL certificates and DNS configuration for applications.
# It supports both AWS Certificate Manager and self-signed certificates.
#
# Features:
# - Generate self-signed certificates for development
# - Request and manage AWS ACM certificates
# - Configure Route 53 DNS records
# - Update application configuration with SSL settings
# - Support for both staging and production environments
#
# Usage:
#   ./setup-ssl-dns.sh [options]
#
# Examples:
#   ./setup-ssl-dns.sh --domain api.example.com --env prod
#   ./setup-ssl-dns.sh --generate-self-signed --domain localhost
#   ./setup-ssl-dns.sh --update-dns-only
# =============================================================================

set -euo pipefail

# Source common utilities - calculate paths first
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UTILS_DIR="$(cd "${SCRIPT_DIR}/../utils" && pwd)"
SSL_PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../../.." && pwd)"

source "${UTILS_DIR}/common.sh"

# Configuration variables
DOMAIN=""
ENVIRONMENT="dev"
ORGANIZATION=""
GENERATE_SELF_SIGNED=false
USE_ACM=false
UPDATE_DNS_ONLY=false
CREATE_ROUTE53_RECORDS=false
CERTIFICATE_PATH="/etc/ssl/certs"
NON_INTERACTIVE=false
FORCE_REGENERATE=false

# Script-specific usage function
usage() {
    cat << EOF
Usage: $(basename "${0}") [OPTIONS]

SSL Certificate and DNS Setup Script - Configure SSL certificates and DNS for applications.

Options:
    --domain DOMAIN         Application domain name (required)
    --env ENV              Environment: dev, staging, prod (default: dev)
    --organization ORG     Organization name (default: from .env or auto-detect)
    --generate-self-signed Generate self-signed certificates
    --use-acm              Use AWS Certificate Manager
    --update-dns-only      Only update DNS records, skip certificate generation
    --create-route53       Create Route 53 hosted zone if it doesn't exist
    --cert-path PATH       Certificate output path (default: /etc/ssl/certs)
    --force-regenerate     Force regenerate certificates even if they exist
    --non-interactive      Run without interactive prompts
    -f, --force            Force operations without confirmation
    -y, --yes              Auto-confirm all prompts
    -d, --debug            Enable debug output
    -h, --help             Show this help message

Environment Variables (.env):
    APP_DOMAIN             Application domain name
    APP_ORGANIZATION       Organization name
    AWS_REGION             AWS region for ACM and Route 53
    AWS_ACCOUNT_ID         AWS account ID
    ENVIRONMENT            Deployment environment
    
Examples:
    $(basename "${0}") --domain api.example.com --env prod --use-acm
    $(basename "${0}") --generate-self-signed --domain localhost
    $(basename "${0}") --update-dns-only --domain api.example.com
    $(basename "${0}") --domain api.example.com --create-route53

EOF
}

# Parse command line arguments
parse_script_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --domain)
                DOMAIN="$2"
                shift 2
                ;;
            --env)
                ENVIRONMENT="$2"
                shift 2
                ;;
            --organization)
                ORGANIZATION="$2"
                shift 2
                ;;
            --generate-self-signed)
                GENERATE_SELF_SIGNED=true
                shift
                ;;
            --use-acm)
                USE_ACM=true
                shift
                ;;
            --update-dns-only)
                UPDATE_DNS_ONLY=true
                shift
                ;;
            --create-route53)
                CREATE_ROUTE53_RECORDS=true
                shift
                ;;
            --cert-path)
                CERTIFICATE_PATH="$2"
                shift 2
                ;;
            --force-regenerate)
                FORCE_REGENERATE=true
                shift
                ;;
            --non-interactive)
                NON_INTERACTIVE=true
                shift
                ;;
            *)
                # Let common.sh handle standard args (--force, --yes, --debug, --help)
                break
                ;;
        esac
    done
}

# Auto-detect configuration from .env
auto_detect_config() {
    # Try to get domain from .env if not provided
    if [[ -z "${DOMAIN}" ]]; then
        DOMAIN="${APP_DOMAIN:-${ALB_DOMAIN:-}}"
    fi
    
    # Set organization from .env if not provided
    if [[ -z "${ORGANIZATION}" ]]; then
        ORGANIZATION="${APP_ORGANIZATION:-${PROJECT_NAME:-My Organization}}"
    fi
    
    # Auto-detect environment
    if [[ "${ENVIRONMENT}" == "dev" ]]; then
        ENVIRONMENT="${ENVIRONMENT:-dev}"
    fi
    
    info "Auto-detected configuration:"
    info "  Domain: ${DOMAIN:-not set}"
    info "  Environment: ${ENVIRONMENT}"
    info "  Organization: ${ORGANIZATION}"
}

# Interactive configuration if not in non-interactive mode
interactive_config() {
    if [[ "${NON_INTERACTIVE}" == "true" ]]; then
        return
    fi
    
    info "SSL Certificate and DNS Setup"
    info "=============================="
    
    # Domain
    if [[ -z "${DOMAIN}" ]]; then
        echo -n "Enter domain name: "
        read -r DOMAIN
    else
        local input
        echo -n "Domain name [${DOMAIN}]: "
        read -r input
        DOMAIN="${input:-${DOMAIN}}"
    fi
    
    # Environment
    local input
    echo -n "Environment (dev/staging/prod) [${ENVIRONMENT}]: "
    read -r input
    ENVIRONMENT="${input:-${ENVIRONMENT}}"
    
    # Organization
    echo -n "Organization name [${ORGANIZATION}]: "
    read -r input
    ORGANIZATION="${input:-${ORGANIZATION}}"
    
    # Certificate type selection
    if [[ "${ENVIRONMENT}" == "prod" ]]; then
        if confirm "Use AWS Certificate Manager for production certificates?" "y"; then
            USE_ACM=true
        fi
    else
        if confirm "Generate self-signed certificates for development?" "y"; then
            GENERATE_SELF_SIGNED=true
        fi
    fi
    
    # DNS configuration
    if confirm "Configure Route 53 DNS records?" "y"; then
        CREATE_ROUTE53_RECORDS=true
    fi
}

# Generate self-signed certificates
generate_self_signed_cert() {
    info "Generating self-signed certificates..."
    
    local cert_script="${SSL_PROJECT_ROOT}/.context/certs/oriane-cert.sh"
    
    if [[ ! -f "${cert_script}" ]]; then
        error "Certificate generation script not found: ${cert_script}"
        return 1
    fi
    
    # Check if certificates already exist
    if [[ -f "${CERTIFICATE_PATH}/app-certificate.pem" && "${FORCE_REGENERATE}" != "true" ]]; then
        warn "Certificates already exist at ${CERTIFICATE_PATH}"
        if [[ "${NON_INTERACTIVE}" != "true" ]] && ! confirm "Regenerate certificates?" "n"; then
            info "Using existing certificates"
            return 0
        fi
    fi
    
    # Create certificate directory
    ensure_directory "${CERTIFICATE_PATH}" 755
    
    # Generate certificates
    bash "${cert_script}" \
        --domain "${DOMAIN}" \
        --organization "${ORGANIZATION}" \
        --output-dir "${CERTIFICATE_PATH}" \
        --validity 365
    
    # Rename to generic names
    if [[ -f "${CERTIFICATE_PATH}/oriane-certificate.pem" ]]; then
        mv "${CERTIFICATE_PATH}/oriane-certificate.pem" "${CERTIFICATE_PATH}/app-certificate.pem"
        mv "${CERTIFICATE_PATH}/oriane-private-key.pem" "${CERTIFICATE_PATH}/app-private-key.pem"
        success "Self-signed certificates generated successfully"
    else
        error "Failed to generate self-signed certificates"
        return 1
    fi
}

# Request AWS ACM certificate
request_acm_certificate() {
    info "Requesting AWS ACM certificate..."
    
    require_aws
    require_env AWS_REGION
    
    # Check if certificate already exists
    local existing_cert
    existing_cert=$(aws acm list-certificates \
        --region "${AWS_REGION}" \
        --query "CertificateSummaryList[?DomainName=='${DOMAIN}'].CertificateArn" \
        --output text)
    
    if [[ -n "${existing_cert}" && "${existing_cert}" != "None" ]]; then
        info "Certificate already exists: ${existing_cert}"
        
        # Update .env with certificate ARN
        update_env_file "ALB_CERTIFICATE_ARN" "${existing_cert}"
        return 0
    fi
    
    # Request new certificate
    info "Requesting new SSL certificate for ${DOMAIN}..."
    local certificate_arn
    certificate_arn=$(aws acm request-certificate \
        --domain-name "${DOMAIN}" \
        --validation-method DNS \
        --region "${AWS_REGION}" \
        --query 'CertificateArn' \
        --output text)
    
    if [[ $? -eq 0 ]]; then
        success "Certificate requested successfully: ${certificate_arn}"
        
        # Update .env with certificate ARN
        update_env_file "ALB_CERTIFICATE_ARN" "${certificate_arn}"
        
        # Handle DNS validation
        handle_dns_validation "${certificate_arn}"
    else
        error "Failed to request certificate"
        return 1
    fi
}

# Handle DNS validation for ACM certificate
handle_dns_validation() {
    local certificate_arn="$1"
    
    info "Setting up DNS validation..."
    
    # Wait for validation records
    sleep 5
    
    local validation_records
    validation_records=$(aws acm describe-certificate \
        --certificate-arn "${certificate_arn}" \
        --region "${AWS_REGION}" \
        --query 'Certificate.DomainValidationOptions[0].ResourceRecord' \
        --output json)
    
    if [[ "${validation_records}" != "null" && -n "${validation_records}" ]]; then
        local validation_name validation_value validation_type
        validation_name=$(echo "${validation_records}" | jq -r '.Name')
        validation_value=$(echo "${validation_records}" | jq -r '.Value')
        validation_type=$(echo "${validation_records}" | jq -r '.Type')
        
        info "DNS validation record details:"
        info "  Name: ${validation_name}"
        info "  Type: ${validation_type}"
        info "  Value: ${validation_value}"
        
        # Create DNS validation record
        create_dns_validation_record "${validation_name}" "${validation_type}" "${validation_value}"
        
        # Wait for certificate validation
        wait_for_certificate_validation "${certificate_arn}"
    else
        error "Could not obtain DNS validation records"
        return 1
    fi
}

# Create DNS validation record in Route 53
create_dns_validation_record() {
    local name="$1"
    local type="$2"
    local value="$3"
    
    info "Creating DNS validation record in Route 53..."
    
    # Extract root domain
    local root_domain
    root_domain=$(echo "${DOMAIN}" | awk -F'.' '{print $(NF-1)"."$NF}')
    
    # Get hosted zone ID
    local hosted_zone_id
    hosted_zone_id=$(aws route53 list-hosted-zones \
        --query "HostedZones[?Name=='${root_domain}.'].Id" \
        --output text \
        --region "${AWS_REGION}")
    
    if [[ -z "${hosted_zone_id}" || "${hosted_zone_id}" == "None" ]]; then
        if [[ "${CREATE_ROUTE53_RECORDS}" == "true" ]]; then
            info "Creating Route 53 hosted zone for ${root_domain}..."
            create_hosted_zone "${root_domain}"
            hosted_zone_id=$(aws route53 list-hosted-zones \
                --query "HostedZones[?Name=='${root_domain}.'].Id" \
                --output text \
                --region "${AWS_REGION}")
        else
            error "Hosted zone for ${root_domain} not found"
            return 1
        fi
    fi
    
    # Clean hosted zone ID
    hosted_zone_id=$(echo "${hosted_zone_id}" | sed 's|/hostedzone/||')
    
    # Create change batch
    local change_batch
    change_batch=$(cat << EOF
{
    "Changes": [
        {
            "Action": "UPSERT",
            "ResourceRecordSet": {
                "Name": "${name}",
                "Type": "${type}",
                "TTL": 300,
                "ResourceRecords": [
                    {
                        "Value": "${value}"
                    }
                ]
            }
        }
    ]
}
EOF
)
    
    # Apply DNS change
    local change_id
    change_id=$(aws route53 change-resource-record-sets \
        --hosted-zone-id "${hosted_zone_id}" \
        --change-batch "${change_batch}" \
        --query 'ChangeInfo.Id' \
        --output text \
        --region "${AWS_REGION}")
    
    if [[ $? -eq 0 ]]; then
        success "DNS validation record created: ${change_id}"
        
        # Wait for DNS propagation
        info "Waiting for DNS propagation..."
        aws route53 wait resource-record-sets-changed \
            --id "${change_id}" \
            --region "${AWS_REGION}"
        success "DNS validation record propagated"
    else
        error "Failed to create DNS validation record"
        return 1
    fi
}

# Create Route 53 hosted zone
create_hosted_zone() {
    local domain="$1"
    
    info "Creating Route 53 hosted zone for ${domain}..."
    
    local caller_reference
    caller_reference=$(date +%s)
    
    aws route53 create-hosted-zone \
        --name "${domain}" \
        --caller-reference "${caller_reference}" \
        --hosted-zone-config "Comment=Created by Oriane DevOps CLI" \
        --region "${AWS_REGION}" > /dev/null
    
    if [[ $? -eq 0 ]]; then
        success "Hosted zone created for ${domain}"
        
        # Display name servers
        local name_servers
        name_servers=$(aws route53 list-hosted-zones \
            --query "HostedZones[?Name=='${domain}.'].Id" \
            --output text \
            --region "${AWS_REGION}")
        name_servers=$(echo "${name_servers}" | sed 's|/hostedzone/||')
        
        info "Name servers for ${domain}:"
        aws route53 get-hosted-zone \
            --id "${name_servers}" \
            --query 'DelegationSet.NameServers' \
            --output table \
            --region "${AWS_REGION}"
    else
        error "Failed to create hosted zone for ${domain}"
        return 1
    fi
}

# Wait for certificate validation
wait_for_certificate_validation() {
    local certificate_arn="$1"
    
    info "Waiting for certificate validation..."
    
    local max_attempts=30
    local attempt=0
    
    while [[ ${attempt} -lt ${max_attempts} ]]; do
        local cert_status
        cert_status=$(aws acm describe-certificate \
            --certificate-arn "${certificate_arn}" \
            --region "${AWS_REGION}" \
            --query 'Certificate.Status' \
            --output text)
        
        case "${cert_status}" in
            "ISSUED")
                success "Certificate validated and issued!"
                return 0
                ;;
            "FAILED")
                error "Certificate validation failed"
                return 1
                ;;
            *)
                info "Certificate status: ${cert_status} (attempt $((attempt + 1))/${max_attempts})"
                sleep 30
                ((attempt++))
                ;;
        esac
    done
    
    warn "Certificate validation is taking longer than expected"
    info "You can check status with: aws acm describe-certificate --certificate-arn ${certificate_arn}"
}

# Update environment file with new values
update_env_file() {
    local key="$1"
    local value="$2"
    local env_file="$(pwd)/.env"
    
    if [[ -f "${env_file}" ]]; then
        if grep -q "^${key}=" "${env_file}"; then
            # Update existing line
            sed -i "s|^${key}=.*|${key}=${value}|" "${env_file}"
            success "Updated ${key} in ${env_file}"
        else
            # Add new line
            echo "${key}=${value}" >> "${env_file}"
            success "Added ${key} to ${env_file}"
        fi
    else
        # Create new .env file
        echo "${key}=${value}" > "${env_file}"
        success "Created ${env_file} with ${key}"
    fi
}

# Main function
main() {
    # Initialize script with common setup
    init_script "SSL Certificate and DNS Setup" "Configure SSL certificates and DNS for applications" false
    
    # Parse arguments
    parse_script_args "$@"
    
    # Then parse common arguments
    parse_args "$@"
    
    # Auto-detect configuration
    auto_detect_config
    
    # Validate required parameters
    if [[ -z "${DOMAIN}" ]]; then
        if [[ "${NON_INTERACTIVE}" == "true" ]]; then
            error "Domain is required. Use --domain option or set APP_DOMAIN in .env"
        fi
    fi
    
    # Interactive configuration if needed
    interactive_config
    
    # Final validation
    if [[ -z "${DOMAIN}" ]]; then
        error "Domain name is required"
    fi
    
    info "Starting SSL and DNS setup for ${DOMAIN}..."
    info "Environment: ${ENVIRONMENT}"
    info "Organization: ${ORGANIZATION}"
    
    # Skip certificate generation if only updating DNS
    if [[ "${UPDATE_DNS_ONLY}" != "true" ]]; then
        if [[ "${USE_ACM}" == "true" ]]; then
            request_acm_certificate
        elif [[ "${GENERATE_SELF_SIGNED}" == "true" ]]; then
            generate_self_signed_cert
        else
            # Auto-select based on environment
            if [[ "${ENVIRONMENT}" == "prod" ]]; then
                info "Production environment detected, using AWS Certificate Manager"
                USE_ACM=true
                request_acm_certificate
            else
                info "Development environment detected, generating self-signed certificates"
                GENERATE_SELF_SIGNED=true
                generate_self_signed_cert
            fi
        fi
    fi
    
    # Update environment with domain information
    update_env_file "APP_DOMAIN" "${DOMAIN}"
    update_env_file "APP_ORGANIZATION" "${ORGANIZATION}"
    
    success "SSL certificate and DNS setup completed!"
    
    info "Next steps:"
    if [[ "${USE_ACM}" == "true" ]]; then
        info "1. Use the certificate ARN in your ALB/ELB configuration"
        info "2. Deploy your application with HTTPS enabled"
    else
        info "1. Use the certificates at ${CERTIFICATE_PATH}/ in your application"
        info "2. Configure your web server to use the certificates"
    fi
    info "3. Test your application at https://${DOMAIN}"
}

# Run main function with all arguments
main "$@"
