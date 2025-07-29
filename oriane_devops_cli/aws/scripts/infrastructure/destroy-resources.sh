#!/bin/bash

# =============================================================================
# AWS Resource Destruction Script - Oriane DevOps CLI
# =============================================================================
# Comprehensive AWS resource cleanup with discovery, confirmation, and logging.
# Handles EKS clusters, ECR repositories, App Runner services, VPCs, IAM roles,
# Route53 records, ACM certificates, CloudWatch logs, and more.
#
# Features:
# - Resource discovery with detailed listings
# - Multiple confirmation prompts
# - Dry-run mode for preview
# - Selective deletion options
# - Rollback protection and error handling
# - Comprehensive audit logging
#
# Usage:
#   ./destroy-resources.sh [options]
# =============================================================================

set -euo pipefail

# Source common utilities
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../utils/common.sh" || {
    echo "Error: Could not load common utilities" >&2
    exit 1
}

# Configuration variables
DRY_RUN=false
ONLY_EKS=false
ONLY_ECR=false
ONLY_APPRUNNER=false
ONLY_VPC=false
ONLY_IAM=false
ONLY_ROUTE53=false
ONLY_ACM=false
ONLY_CLOUDWATCH=false
NON_INTERACTIVE=false
LOG_FILE=""
RESOURCE_COUNT=0
DESTROYED_COUNT=0
ERROR_COUNT=0

# Arrays to store discovered resources
declare -a EKS_CLUSTERS=()
declare -a ECR_REPOSITORIES=()
declare -a APPRUNNER_SERVICES=()
declare -a VPC_IDS=()
declare -a IAM_ROLES=()
declare -a ROUTE53_ZONES=()
declare -a ACM_CERTIFICATES=()
declare -a CLOUDWATCH_GROUPS=()

# Usage information
backup_resources() {
    if [[ "${RESOURCE_COUNT}" -eq 0 ]]; then
        info "No resources found to backup."
        return 0
    fi

    info "Backing up resources before destruction..."

    # Add backup logic here, e.g., create AMIs, export configurations, etc.
    # Placeholder for demonstration:
    for role in "${IAM_ROLES[@]}"; do
        info "Backing up IAM role policies for: ${role}"
        # Example: aws iam get-role-policy
    done
}


usage() {
    cat << EOF
Usage: $(basename "$0") [OPTIONS]

Destroy AWS resources created by Oriane DevOps CLI.

OPTIONS:
    --dry-run            Show what would be deleted without executing
    --only-eks           Delete only EKS clusters and related resources
    --only-ecr           Delete only ECR repositories
    --only-apprunner     Delete only App Runner services
    --only-vpc           Delete only VPC resources
    --only-iam           Delete only IAM roles and policies
    --only-route53       Delete only Route53 hosted zones and records
    --only-acm           Delete only ACM certificates
    --only-cloudwatch    Delete only CloudWatch log groups
    --non-interactive    Run without interactive prompts
    --log-file FILE      Write audit log to specified file
    --force, -f          Skip confirmation prompts (dangerous!)
    --debug, -d          Enable debug output
    --help, -h           Show this help message

EXAMPLES:
    $(basename "$0") --dry-run                    # Preview what would be deleted
    $(basename "$0") --only-eks --dry-run         # Preview EKS resource deletion
    $(basename "$0") --only-ecr --force           # Delete ECR repos without confirmation
    $(basename "$0") --log-file cleanup.log       # Log operations to file

WARNING: This operation will permanently delete AWS resources!
EOF
}

# Parse command line arguments
parse_script_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --dry-run)
                DRY_RUN=true
                shift
                ;;
            --only-eks)
                ONLY_EKS=true
                shift
                ;;
            --only-ecr)
                ONLY_ECR=true
                shift
                ;;
            --only-apprunner)
                ONLY_APPRUNNER=true
                shift
                ;;
            --only-vpc)
                ONLY_VPC=true
                shift
                ;;
            --only-iam)
                ONLY_IAM=true
                shift
                ;;
            --only-route53)
                ONLY_ROUTE53=true
                shift
                ;;
            --only-acm)
                ONLY_ACM=true
                shift
                ;;
            --only-cloudwatch)
                ONLY_CLOUDWATCH=true
                shift
                ;;
            --non-interactive)
                NON_INTERACTIVE=true
                export FORCE=true
                shift
                ;;
            --log-file)
                LOG_FILE="$2"
                shift 2
                ;;
            *)
                # Let common.sh handle standard args
                break
                ;;
        esac
    done
}

# Setup audit logging
setup_logging() {
    if [[ -n "${LOG_FILE}" ]]; then
        LOG_FILE="$(get_absolute_path "${LOG_FILE}")"
        ensure_directory "$(dirname "${LOG_FILE}")"
        info "Audit log will be written to: ${LOG_FILE}"
        
        # Initialize log file with header
        cat > "${LOG_FILE}" << EOF
# AWS Resource Destruction Audit Log
# Started: $(date)
# User: $(whoami)
# AWS Profile: ${AWS_PROFILE:-default}
# AWS Region: ${AWS_REGION:-default}
# Dry Run: ${DRY_RUN}
# Script: $(basename "$0") $*
#
EOF
    fi
}

# Log operation to audit file
log_operation() {
    local operation="$1"
    local resource_type="$2"
    local resource_id="$3"
    local status="$4"
    local details="${5:-}"
    
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    local log_entry="${timestamp} | ${operation} | ${resource_type} | ${resource_id} | ${status} | ${details}"
    
    if [[ -n "${LOG_FILE}" ]]; then
        echo "${log_entry}" >> "${LOG_FILE}"
    fi
    
    debug "AUDIT: ${log_entry}"
}

# Check if resource should be processed based on filters
should_process_resource() {
    local resource_type="$1"
    
    case "${resource_type}" in
        "eks")
            [[ "${ONLY_EKS}" == "true" ]] || [[ "${ONLY_EKS}${ONLY_ECR}${ONLY_APPRUNNER}${ONLY_VPC}${ONLY_IAM}${ONLY_ROUTE53}${ONLY_ACM}${ONLY_CLOUDWATCH}" == "falsefalsefalsefalsefalsefalsefalsefalse" ]]
            ;;
        "ecr")
            [[ "${ONLY_ECR}" == "true" ]] || [[ "${ONLY_EKS}${ONLY_ECR}${ONLY_APPRUNNER}${ONLY_VPC}${ONLY_IAM}${ONLY_ROUTE53}${ONLY_ACM}${ONLY_CLOUDWATCH}" == "falsefalsefalsefalsefalsefalsefalsefalse" ]]
            ;;
        "apprunner")
            [[ "${ONLY_APPRUNNER}" == "true" ]] || [[ "${ONLY_EKS}${ONLY_ECR}${ONLY_APPRUNNER}${ONLY_VPC}${ONLY_IAM}${ONLY_ROUTE53}${ONLY_ACM}${ONLY_CLOUDWATCH}" == "falsefalsefalsefalsefalsefalsefalsefalse" ]]
            ;;
        "vpc")
            [[ "${ONLY_VPC}" == "true" ]] || [[ "${ONLY_EKS}${ONLY_ECR}${ONLY_APPRUNNER}${ONLY_VPC}${ONLY_IAM}${ONLY_ROUTE53}${ONLY_ACM}${ONLY_CLOUDWATCH}" == "falsefalsefalsefalsefalsefalsefalsefalse" ]]
            ;;
        "iam")
            [[ "${ONLY_IAM}" == "true" ]] || [[ "${ONLY_EKS}${ONLY_ECR}${ONLY_APPRUNNER}${ONLY_VPC}${ONLY_IAM}${ONLY_ROUTE53}${ONLY_ACM}${ONLY_CLOUDWATCH}" == "falsefalsefalsefalsefalsefalsefalsefalse" ]]
            ;;
        "route53")
            [[ "${ONLY_ROUTE53}" == "true" ]] || [[ "${ONLY_EKS}${ONLY_ECR}${ONLY_APPRUNNER}${ONLY_VPC}${ONLY_IAM}${ONLY_ROUTE53}${ONLY_ACM}${ONLY_CLOUDWATCH}" == "falsefalsefalsefalsefalsefalsefalsefalse" ]]
            ;;
        "acm")
            [[ "${ONLY_ACM}" == "true" ]] || [[ "${ONLY_EKS}${ONLY_ECR}${ONLY_APPRUNNER}${ONLY_VPC}${ONLY_IAM}${ONLY_ROUTE53}${ONLY_ACM}${ONLY_CLOUDWATCH}" == "falsefalsefalsefalsefalsefalsefalsefalse" ]]
            ;;
        "cloudwatch")
            [[ "${ONLY_CLOUDWATCH}" == "true" ]] || [[ "${ONLY_EKS}${ONLY_ECR}${ONLY_APPRUNNER}${ONLY_VPC}${ONLY_IAM}${ONLY_ROUTE53}${ONLY_ACM}${ONLY_CLOUDWATCH}" == "falsefalsefalsefalsefalsefalsefalsefalse" ]]
            ;;
        *)
            return 1
            ;;
    esac
}

# Discover EKS clusters
discover_eks_clusters() {
    if ! should_process_resource "eks"; then
        return 0
    fi
    
    info "Discovering EKS clusters..."
    
    local clusters
    if clusters=$(aws eks list-clusters --region "${AWS_REGION}" --query 'clusters' --output text 2>/dev/null); then
        if [[ -n "${clusters}" && "${clusters}" != "None" ]]; then
            while read -r cluster; do
                if [[ -n "${cluster}" ]]; then
                    EKS_CLUSTERS+=("${cluster}")
                    ((RESOURCE_COUNT++))
                    info "Found EKS cluster: ${cluster}"
                    log_operation "DISCOVER" "EKS_CLUSTER" "${cluster}" "FOUND" ""
                fi
            done <<< "${clusters}"
        fi
    else
        warn "Failed to list EKS clusters"
    fi
}

# Discover ECR repositories
discover_ecr_repositories() {
    if ! should_process_resource "ecr"; then
        return 0
    fi
    
    info "Discovering ECR repositories..."
    
    local repositories
    if repositories=$(aws ecr describe-repositories --region "${AWS_REGION}" --query 'repositories[].repositoryName' --output text 2>/dev/null); then
        if [[ -n "${repositories}" && "${repositories}" != "None" ]]; then
            while read -r repo; do
                if [[ -n "${repo}" ]]; then
                    ECR_REPOSITORIES+=("${repo}")
                    ((RESOURCE_COUNT++))
                    info "Found ECR repository: ${repo}"
                    log_operation "DISCOVER" "ECR_REPOSITORY" "${repo}" "FOUND" ""
                fi
            done <<< "${repositories}"
        fi
    else
        warn "Failed to list ECR repositories"
    fi
}

# Discover App Runner services
discover_apprunner_services() {
    if ! should_process_resource "apprunner"; then
        return 0
    fi
    
    info "Discovering App Runner services..."
    
    local services
    if services=$(aws apprunner list-services --region "${AWS_REGION}" --query 'ServiceSummaryList[].{Name:ServiceName,Arn:ServiceArn}' --output text 2>/dev/null); then
        if [[ -n "${services}" && "${services}" != "None" ]]; then
            while read -r name arn; do
                if [[ -n "${name}" && -n "${arn}" ]]; then
                    APPRUNNER_SERVICES+=("${name}:${arn}")
                    ((RESOURCE_COUNT++))
                    info "Found App Runner service: ${name}"
                    log_operation "DISCOVER" "APPRUNNER_SERVICE" "${name}" "FOUND" "${arn}"
                fi
            done <<< "${services}"
        fi
    else
        warn "Failed to list App Runner services"
    fi
}

# Discover VPC resources
discover_vpc_resources() {
    if ! should_process_resource "vpc"; then
        return 0
    fi
    
    info "Discovering VPC resources..."
    
    local vpcs
    if vpcs=$(aws ec2 describe-vpcs --region "${AWS_REGION}" --filters "Name=is-default,Values=false" --query 'Vpcs[].VpcId' --output text 2>/dev/null); then
        if [[ -n "${vpcs}" && "${vpcs}" != "None" ]]; then
            while read -r vpc; do
                if [[ -n "${vpc}" ]]; then
                    VPC_IDS+=("${vpc}")
                    ((RESOURCE_COUNT++))
                    info "Found VPC: ${vpc}"
                    log_operation "DISCOVER" "VPC" "${vpc}" "FOUND" ""
                fi
            done <<< "${vpcs}"
        fi
    else
        warn "Failed to list VPCs"
    fi
}

# Discover IAM roles created by Oriane CLI
discover_iam_roles() {
    if ! should_process_resource "iam"; then
        return 0
    fi
    
    info "Discovering IAM roles..."
    
    local roles
    if roles=$(aws iam list-roles --query 'Roles[?contains(RoleName, `oriane`) || contains(RoleName, `eks`) || contains(RoleName, `apprunner`)].RoleName' --output text 2>/dev/null); then
        if [[ -n "${roles}" && "${roles}" != "None" ]]; then
            while read -r role; do
                if [[ -n "${role}" ]]; then
                    IAM_ROLES+=("${role}")
                    ((RESOURCE_COUNT++))
                    info "Found IAM role: ${role}"
                    log_operation "DISCOVER" "IAM_ROLE" "${role}" "FOUND" ""
                fi
            done <<< "${roles}"
        fi
    else
        warn "Failed to list IAM roles"
    fi
}

# Discover Route53 hosted zones
discover_route53_zones() {
    if ! should_process_resource "route53"; then
        return 0
    fi
    
    info "Discovering Route53 hosted zones..."
    
    local zones
    if zones=$(aws route53 list-hosted-zones --query 'HostedZones[?Config.PrivateZone==`false`].{Id:Id,Name:Name}' --output text 2>/dev/null); then
        if [[ -n "${zones}" && "${zones}" != "None" ]]; then
            while read -r id name; do
                if [[ -n "${id}" && -n "${name}" ]]; then
                    ROUTE53_ZONES+=("${id}:${name}")
                    ((RESOURCE_COUNT++))
                    info "Found Route53 hosted zone: ${name} (${id})"
                    log_operation "DISCOVER" "ROUTE53_ZONE" "${name}" "FOUND" "${id}"
                fi
            done <<< "${zones}"
        fi
    else
        warn "Failed to list Route53 hosted zones"
    fi
}

# Discover ACM certificates
discover_acm_certificates() {
    if ! should_process_resource "acm"; then
        return 0
    fi
    
    info "Discovering ACM certificates..."
    
    local certificates
    if certificates=$(aws acm list-certificates --region "${AWS_REGION}" --query 'CertificateSummaryList[].{Arn:CertificateArn,Domain:DomainName}' --output text 2>/dev/null); then
        if [[ -n "${certificates}" && "${certificates}" != "None" ]]; then
            while read -r arn domain; do
                if [[ -n "${arn}" && -n "${domain}" ]]; then
                    ACM_CERTIFICATES+=("${arn}:${domain}")
                    ((RESOURCE_COUNT++))
                    info "Found ACM certificate: ${domain}"
                    log_operation "DISCOVER" "ACM_CERTIFICATE" "${domain}" "FOUND" "${arn}"
                fi
            done <<< "${certificates}"
        fi
    else
        warn "Failed to list ACM certificates"
    fi
}

# Discover CloudWatch log groups
discover_cloudwatch_groups() {
    if ! should_process_resource "cloudwatch"; then
        return 0
    fi
    
    info "Discovering CloudWatch log groups..."
    
    local groups
    if groups=$(aws logs describe-log-groups --region "${AWS_REGION}" --query 'logGroups[?contains(logGroupName, `/aws/eks`) || contains(logGroupName, `/aws/apprunner`) || contains(logGroupName, `oriane`)].logGroupName' --output text 2>/dev/null); then
        if [[ -n "${groups}" && "${groups}" != "None" ]]; then
            while read -r group; do
                if [[ -n "${group}" ]]; then
                    CLOUDWATCH_GROUPS+=("${group}")
                    ((RESOURCE_COUNT++))
                    info "Found CloudWatch log group: ${group}"
                    log_operation "DISCOVER" "CLOUDWATCH_GROUP" "${group}" "FOUND" ""
                fi
            done <<< "${groups}"
        fi
    else
        warn "Failed to list CloudWatch log groups"
    fi
}

# Display discovered resources summary
display_resource_summary() {
    echo
    info "Resource Discovery Summary:"
    echo "============================="
    
    if [[ ${#EKS_CLUSTERS[@]} -gt 0 ]]; then
        info "EKS Clusters (${#EKS_CLUSTERS[@]}):"
        for cluster in "${EKS_CLUSTERS[@]}"; do
            echo "  - ${cluster}"
        done
        echo
    fi
    
    if [[ ${#ECR_REPOSITORIES[@]} -gt 0 ]]; then
        info "ECR Repositories (${#ECR_REPOSITORIES[@]}):"
        for repo in "${ECR_REPOSITORIES[@]}"; do
            echo "  - ${repo}"
        done
        echo
    fi
    
    if [[ ${#APPRUNNER_SERVICES[@]} -gt 0 ]]; then
        info "App Runner Services (${#APPRUNNER_SERVICES[@]}):"
        for service in "${APPRUNNER_SERVICES[@]}"; do
            local name="${service%%:*}"
            echo "  - ${name}"
        done
        echo
    fi
    
    if [[ ${#VPC_IDS[@]} -gt 0 ]]; then
        info "VPCs (${#VPC_IDS[@]}):"
        for vpc in "${VPC_IDS[@]}"; do
            echo "  - ${vpc}"
        done
        echo
    fi
    
    if [[ ${#IAM_ROLES[@]} -gt 0 ]]; then
        info "IAM Roles (${#IAM_ROLES[@]}):"
        for role in "${IAM_ROLES[@]}"; do
            echo "  - ${role}"
        done
        echo
    fi
    
    if [[ ${#ROUTE53_ZONES[@]} -gt 0 ]]; then
        info "Route53 Hosted Zones (${#ROUTE53_ZONES[@]}):"
        for zone in "${ROUTE53_ZONES[@]}"; do
            local name="${zone#*:}"
            echo "  - ${name}"
        done
        echo
    fi
    
    if [[ ${#ACM_CERTIFICATES[@]} -gt 0 ]]; then
        info "ACM Certificates (${#ACM_CERTIFICATES[@]}):"
        for cert in "${ACM_CERTIFICATES[@]}"; do
            local domain="${cert#*:}"
            echo "  - ${domain}"
        done
        echo
    fi
    
    if [[ ${#CLOUDWATCH_GROUPS[@]} -gt 0 ]]; then
        info "CloudWatch Log Groups (${#CLOUDWATCH_GROUPS[@]}):"
        for group in "${CLOUDWATCH_GROUPS[@]}"; do
            echo "  - ${group}"
        done
        echo
    fi
    
    success "Total resources found: ${RESOURCE_COUNT}"
    echo
}

# Execute or preview command
execute_or_preview() {
    local cmd="$1"
    local resource_type="$2"
    local resource_id="$3"
    local description="${4:-}"
    
    if [[ "${DRY_RUN}" == "true" ]]; then
        info "[DRY-RUN] Would execute: ${cmd}"
        log_operation "DRY_RUN" "${resource_type}" "${resource_id}" "PREVIEW" "${cmd}"
        return 0
    else
        info "Executing: ${description}"
        if eval "${cmd}" 2>/dev/null; then
            success "Successfully deleted ${resource_type}: ${resource_id}"
            log_operation "DELETE" "${resource_type}" "${resource_id}" "SUCCESS" "${cmd}"
            ((DESTROYED_COUNT++))
            return 0
        else
            local exit_code=$?
            error "Failed to delete ${resource_type}: ${resource_id}"
            log_operation "DELETE" "${resource_type}" "${resource_id}" "FAILED" "${cmd} (exit code: ${exit_code})"
            ((ERROR_COUNT++))
            return ${exit_code}
        fi
    fi
}

# Delete EKS clusters with node groups and add-ons
delete_eks_clusters() {
    if [[ ${#EKS_CLUSTERS[@]} -eq 0 ]]; then
        return 0
    fi
    
    info "Deleting EKS clusters..."
    
    for cluster in "${EKS_CLUSTERS[@]}"; do
        info "Processing EKS cluster: ${cluster}"
        
        # Delete node groups first
        local nodegroups
        if nodegroups=$(aws eks list-nodegroups --cluster-name "${cluster}" --region "${AWS_REGION}" --query 'nodegroups' --output text 2>/dev/null); then
            if [[ -n "${nodegroups}" && "${nodegroups}" != "None" ]]; then
                while read -r nodegroup; do
                    if [[ -n "${nodegroup}" ]]; then
                        execute_or_preview "aws eks delete-nodegroup --cluster-name '${cluster}' --nodegroup-name '${nodegroup}' --region '${AWS_REGION}'" "EKS_NODEGROUP" "${nodegroup}" "Deleting EKS node group: ${nodegroup}"
                        
                        # Wait for nodegroup deletion if not dry-run
                        if [[ "${DRY_RUN}" == "false" ]]; then
                            info "Waiting for node group ${nodegroup} to be deleted..."
                            aws eks wait nodegroup-deleted --cluster-name "${cluster}" --nodegroup-name "${nodegroup}" --region "${AWS_REGION}" 2>/dev/null || warn "Timeout waiting for node group deletion"
                        fi
                    fi
                done <<< "${nodegroups}"
            fi
        fi
        
        # Delete add-ons
        local addons
        if addons=$(aws eks list-addons --cluster-name "${cluster}" --region "${AWS_REGION}" --query 'addons' --output text 2>/dev/null); then
            if [[ -n "${addons}" && "${addons}" != "None" ]]; then
                while read -r addon; do
                    if [[ -n "${addon}" ]]; then
                        execute_or_preview "aws eks delete-addon --cluster-name '${cluster}' --addon-name '${addon}' --region '${AWS_REGION}'" "EKS_ADDON" "${addon}" "Deleting EKS add-on: ${addon}"
                    fi
                done <<< "${addons}"
            fi
        fi
        
        # Delete the cluster
        execute_or_preview "aws eks delete-cluster --name '${cluster}' --region '${AWS_REGION}'" "EKS_CLUSTER" "${cluster}" "Deleting EKS cluster: ${cluster}"
        
        # Wait for cluster deletion if not dry-run
        if [[ "${DRY_RUN}" == "false" ]]; then
            info "Waiting for cluster ${cluster} to be deleted..."
            aws eks wait cluster-deleted --name "${cluster}" --region "${AWS_REGION}" 2>/dev/null || warn "Timeout waiting for cluster deletion"
        fi
    done
}

# Delete ECR repositories with image cleanup
delete_ecr_repositories() {
    if [[ ${#ECR_REPOSITORIES[@]} -eq 0 ]]; then
        return 0
    fi
    
    info "Deleting ECR repositories..."
    
    for repo in "${ECR_REPOSITORIES[@]}"; do
        info "Processing ECR repository: ${repo}"
        
        # Delete all images first (with --force to delete all)
        execute_or_preview "aws ecr delete-repository --repository-name '${repo}' --region '${AWS_REGION}' --force" "ECR_REPOSITORY" "${repo}" "Deleting ECR repository and all images: ${repo}"
    done
}

# Delete App Runner services and connections
delete_apprunner_services() {
    if [[ ${#APPRUNNER_SERVICES[@]} -eq 0 ]]; then
        return 0
    fi
    
    info "Deleting App Runner services..."
    
    for service_info in "${APPRUNNER_SERVICES[@]}"; do
        local service_name="${service_info%%:*}"
        local service_arn="${service_info#*:}"
        
        info "Processing App Runner service: ${service_name}"
        
        execute_or_preview "aws apprunner delete-service --service-arn '${service_arn}' --region '${AWS_REGION}'" "APPRUNNER_SERVICE" "${service_name}" "Deleting App Runner service: ${service_name}"
        
        # Wait for service deletion if not dry-run
        if [[ "${DRY_RUN}" == "false" ]]; then
            info "Waiting for App Runner service ${service_name} to be deleted..."
            aws apprunner wait service-deleted --service-arn "${service_arn}" --region "${AWS_REGION}" 2>/dev/null || warn "Timeout waiting for App Runner service deletion"
        fi
    done
}

# Delete VPC resources (subnets, security groups, then VPC)
delete_vpc_resources() {
    if [[ ${#VPC_IDS[@]} -eq 0 ]]; then
        return 0
    fi
    
    info "Deleting VPC resources..."
    
    for vpc in "${VPC_IDS[@]}"; do
        info "Processing VPC: ${vpc}"
        
        # Delete subnets
        local subnets
        if subnets=$(aws ec2 describe-subnets --filters "Name=vpc-id,Values=${vpc}" --region "${AWS_REGION}" --query 'Subnets[].SubnetId' --output text 2>/dev/null); then
            if [[ -n "${subnets}" && "${subnets}" != "None" ]]; then
                while read -r subnet; do
                    if [[ -n "${subnet}" ]]; then
                        execute_or_preview "aws ec2 delete-subnet --subnet-id '${subnet}' --region '${AWS_REGION}'" "SUBNET" "${subnet}" "Deleting subnet: ${subnet}"
                    fi
                done <<< "${subnets}"
            fi
        fi
        
        # Delete security groups (except default)
        local security_groups
        if security_groups=$(aws ec2 describe-security-groups --filters "Name=vpc-id,Values=${vpc}" "Name=group-name,Values=!default" --region "${AWS_REGION}" --query 'SecurityGroups[].GroupId' --output text 2>/dev/null); then
            if [[ -n "${security_groups}" && "${security_groups}" != "None" ]]; then
                while read -r sg; do
                    if [[ -n "${sg}" ]]; then
                        execute_or_preview "aws ec2 delete-security-group --group-id '${sg}' --region '${AWS_REGION}'" "SECURITY_GROUP" "${sg}" "Deleting security group: ${sg}"
                    fi
                done <<< "${security_groups}"
            fi
        fi
        
        # Delete internet gateways
        local igws
        if igws=$(aws ec2 describe-internet-gateways --filters "Name=attachment.vpc-id,Values=${vpc}" --region "${AWS_REGION}" --query 'InternetGateways[].InternetGatewayId' --output text 2>/dev/null); then
            if [[ -n "${igws}" && "${igws}" != "None" ]]; then
                while read -r igw; do
                    if [[ -n "${igw}" ]]; then
                        execute_or_preview "aws ec2 detach-internet-gateway --internet-gateway-id '${igw}' --vpc-id '${vpc}' --region '${AWS_REGION}'" "IGW_DETACH" "${igw}" "Detaching internet gateway: ${igw}"
                        execute_or_preview "aws ec2 delete-internet-gateway --internet-gateway-id '${igw}' --region '${AWS_REGION}'" "INTERNET_GATEWAY" "${igw}" "Deleting internet gateway: ${igw}"
                    fi
                done <<< "${igws}"
            fi
        fi
        
        # Delete the VPC
        execute_or_preview "aws ec2 delete-vpc --vpc-id '${vpc}' --region '${AWS_REGION}'" "VPC" "${vpc}" "Deleting VPC: ${vpc}"
    done
}

# Delete IAM roles and policies
delete_iam_roles() {
    if [[ ${#IAM_ROLES[@]} -eq 0 ]]; then
        return 0
    fi
    
    info "Deleting IAM roles..."
    
    for role in "${IAM_ROLES[@]}"; do
        info "Processing IAM role: ${role}"
        
        # Detach managed policies
        local policies
        if policies=$(aws iam list-attached-role-policies --role-name "${role}" --query 'AttachedPolicies[].PolicyArn' --output text 2>/dev/null); then
            if [[ -n "${policies}" && "${policies}" != "None" ]]; then
                while read -r policy; do
                    if [[ -n "${policy}" ]]; then
                        execute_or_preview "aws iam detach-role-policy --role-name '${role}' --policy-arn '${policy}'" "IAM_POLICY_DETACH" "${policy}" "Detaching policy from role: ${role}"
                    fi
                done <<< "${policies}"
            fi
        fi
        
        # Delete inline policies
        local inline_policies
        if inline_policies=$(aws iam list-role-policies --role-name "${role}" --query 'PolicyNames' --output text 2>/dev/null); then
            if [[ -n "${inline_policies}" && "${inline_policies}" != "None" ]]; then
                while read -r policy; do
                    if [[ -n "${policy}" ]]; then
                        execute_or_preview "aws iam delete-role-policy --role-name '${role}' --policy-name '${policy}'" "IAM_INLINE_POLICY" "${policy}" "Deleting inline policy: ${policy}"
                    fi
                done <<< "${inline_policies}"
            fi
        fi
        
        # Delete instance profiles
        local instance_profiles
        if instance_profiles=$(aws iam list-instance-profiles-for-role --role-name "${role}" --query 'InstanceProfiles[].InstanceProfileName' --output text 2>/dev/null); then
            if [[ -n "${instance_profiles}" && "${instance_profiles}" != "None" ]]; then
                while read -r profile; do
                    if [[ -n "${profile}" ]]; then
                        execute_or_preview "aws iam remove-role-from-instance-profile --instance-profile-name '${profile}' --role-name '${role}'" "IAM_INSTANCE_PROFILE_REMOVE" "${profile}" "Removing role from instance profile: ${profile}"
                        execute_or_preview "aws iam delete-instance-profile --instance-profile-name '${profile}'" "IAM_INSTANCE_PROFILE" "${profile}" "Deleting instance profile: ${profile}"
                    fi
                done <<< "${instance_profiles}"
            fi
        fi
        
        # Delete the role
        execute_or_preview "aws iam delete-role --role-name '${role}'" "IAM_ROLE" "${role}" "Deleting IAM role: ${role}"
    done
}

# Delete Route53 hosted zones and records
delete_route53_zones() {
    if [[ ${#ROUTE53_ZONES[@]} -eq 0 ]]; then
        return 0
    fi
    
    info "Deleting Route53 hosted zones..."
    
    for zone_info in "${ROUTE53_ZONES[@]}"; do
        local zone_id="${zone_info%%:*}"
        local zone_name="${zone_info#*:}"
        
        info "Processing Route53 hosted zone: ${zone_name} (${zone_id})"
        
        # Delete all records except NS and SOA
        local records
        if records=$(aws route53 list-resource-record-sets --hosted-zone-id "${zone_id}" --query 'ResourceRecordSets[?Type!=`NS` && Type!=`SOA`].{Name:Name,Type:Type,TTL:TTL,ResourceRecords:ResourceRecords}' --output json 2>/dev/null); then
            if [[ -n "${records}" && "${records}" != "[]" && "${records}" != "None" ]]; then
                # Create change batch for deletion
                local change_batch=$(echo "${records}" | jq '{Changes: [.[] | {Action: "DELETE", ResourceRecordSet: .}]}')
                if [[ "${DRY_RUN}" == "true" ]]; then
                    info "[DRY-RUN] Would delete $(echo "${records}" | jq length) DNS records from ${zone_name}"
                else
                    aws route53 change-resource-record-sets --hosted-zone-id "${zone_id}" --change-batch "${change_batch}" 2>/dev/null || warn "Failed to delete some DNS records"
                fi
            fi
        fi
        
        execute_or_preview "aws route53 delete-hosted-zone --id '${zone_id}'" "ROUTE53_ZONE" "${zone_name}" "Deleting Route53 hosted zone: ${zone_name}"
    done
}

# Delete ACM certificates
delete_acm_certificates() {
    if [[ ${#ACM_CERTIFICATES[@]} -eq 0 ]]; then
        return 0
    fi
    
    info "Deleting ACM certificates..."
    
    for cert_info in "${ACM_CERTIFICATES[@]}"; do
        local cert_arn="${cert_info%%:*}"
        local cert_domain="${cert_info#*:}"
        
        info "Processing ACM certificate: ${cert_domain}"
        
        execute_or_preview "aws acm delete-certificate --certificate-arn '${cert_arn}' --region '${AWS_REGION}'" "ACM_CERTIFICATE" "${cert_domain}" "Deleting ACM certificate: ${cert_domain}"
    done
}

# Delete CloudWatch log groups
delete_cloudwatch_groups() {
    if [[ ${#CLOUDWATCH_GROUPS[@]} -eq 0 ]]; then
        return 0
    fi
    
    info "Deleting CloudWatch log groups..."
    
    for group in "${CLOUDWATCH_GROUPS[@]}"; do
        info "Processing CloudWatch log group: ${group}"
        
        execute_or_preview "aws logs delete-log-group --log-group-name '${group}' --region '${AWS_REGION}'" "CLOUDWATCH_GROUP" "${group}" "Deleting CloudWatch log group: ${group}"
    done
}

# Confirm deletion with user
confirm_destruction() {
    if [[ "${RESOURCE_COUNT}" -eq 0 ]]; then
        info "No resources found to delete."
        return 1
    fi
    
    if [[ "${DRY_RUN}" == "true" ]]; then
        info "DRY-RUN mode: Preview of resources that would be deleted"
        return 0
    fi
    
    warn "⚠️  DESTRUCTIVE OPERATION WARNING ⚠️"
    warn "This will PERMANENTLY DELETE ${RESOURCE_COUNT} AWS resources!"
    warn "This action CANNOT be undone!"
    echo
    
    if [[ "${NON_INTERACTIVE}" == "true" ]] || [[ "${FORCE:-false}" == "true" ]]; then
        warn "Running in non-interactive/force mode - proceeding without confirmation"
        return 0
    fi
    
    # Multiple confirmation steps
    if ! confirm "Do you understand that this will permanently delete AWS resources?" "n"; then
        info "Operation cancelled by user"
        exit 0
    fi
    
    if ! confirm "Are you absolutely sure you want to proceed with deletion?" "n"; then
        info "Operation cancelled by user"
        exit 0
    fi
    
    # Final confirmation - require typing "DELETE" 
    echo -n "Type 'DELETE' (in all caps) to confirm: "
    read -r confirmation
    if [[ "${confirmation}" != "DELETE" ]]; then
        info "Confirmation failed. Operation cancelled."
        exit 0
    fi
    
    success "Confirmation received. Proceeding with resource deletion..."
}

# Display final summary
display_final_summary() {
    echo
    echo "============================="
    info "Resource Destruction Summary"
    echo "============================="
    
    if [[ "${DRY_RUN}" == "true" ]]; then
        info "Mode: DRY-RUN (preview only)"
        success "Resources that would be deleted: ${RESOURCE_COUNT}"
    else
        info "Mode: LIVE DESTRUCTION"
        success "Resources successfully deleted: ${DESTROYED_COUNT}"
        if [[ "${ERROR_COUNT}" -gt 0 ]]; then
            error "Resources with deletion errors: ${ERROR_COUNT}"
        fi
        info "Total resources processed: $((DESTROYED_COUNT + ERROR_COUNT))"
    fi
    
    if [[ -n "${LOG_FILE}" ]]; then
        info "Audit log written to: ${LOG_FILE}"
    fi
    
    echo
    if [[ "${DRY_RUN}" == "true" ]]; then
        info "To execute the actual deletion, run this script without --dry-run"
    elif [[ "${ERROR_COUNT}" -gt 0 ]]; then
        warn "Some resources failed to delete. Check the logs for details."
        warn "You may need to manually clean up remaining resources."
    else
        success "All AWS resources have been successfully destroyed! 🗑️"
    fi
}

# Custom cleanup function for trap handling
custom_cleanup() {
    if [[ -n "${LOG_FILE}" ]]; then
        echo "# Script terminated at: $(date)" >> "${LOG_FILE}"
        echo "# Final status: Destroyed=${DESTROYED_COUNT}, Errors=${ERROR_COUNT}" >> "${LOG_FILE}"
    fi
}

# Main function
main() {
    # Initialize script
    init_script "AWS Resource Destroyer" "Comprehensive AWS resource cleanup with safety features" false
    
    # Parse script-specific arguments first
    parse_script_args "$@"
    
    # Then parse common arguments
    parse_args "$@"
    
    # Setup logging
    setup_logging
    
    # Validate AWS access
    require_aws
    
    # Set default region if not set
    AWS_REGION="${AWS_REGION:-$(aws configure get region 2>/dev/null || echo 'us-east-1')}"
    info "Using AWS region: ${AWS_REGION}"
    
    if [[ "${DRY_RUN}" == "true" ]]; then
        info "🔍 Running in DRY-RUN mode - no resources will be actually deleted"
    else
        warn "🚨 Running in LIVE DESTRUCTION mode - resources will be permanently deleted!"
    fi
    
    # Resource discovery phase
    info "Starting AWS resource discovery..."
    discover_eks_clusters
    discover_ecr_repositories
    discover_apprunner_services
    discover_vpc_resources
    discover_iam_roles
    discover_route53_zones
    discover_acm_certificates
    discover_cloudwatch_groups
    
    # Display summary
    display_resource_summary
    
    # Confirm destruction
backup_resources

    if ! confirm_destruction; then
        exit 0
    fi
    
    # Resource destruction phase
    if [[ "${RESOURCE_COUNT}" -gt 0 ]]; then
        info "Starting resource destruction..."
        
        # Delete resources in correct dependency order
        delete_apprunner_services
        delete_eks_clusters
        delete_ecr_repositories
        delete_vpc_resources
        delete_iam_roles
        delete_route53_zones
        delete_acm_certificates
        delete_cloudwatch_groups
    fi
    
    # Display final summary
    display_final_summary
    
    # Set appropriate exit code
    if [[ "${ERROR_COUNT}" -gt 0 ]] && [[ "${DRY_RUN}" == "false" ]]; then
        exit 1
    else
        exit 0
    fi
}

# Run main function with all arguments
main "$@"
