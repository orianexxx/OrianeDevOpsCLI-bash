#!/bin/bash

# Security Audit script
# Checks AWS configurations for security best practices

set -euo pipefail

# Load common utilities and environment
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")"  pwd)"
source "${SCRIPT_DIR}/utils/common.sh"

# Initialize script
init_script "Security Audit" "Perform security audit on AWS configurations" true

# Ensure AWS CLI is available
require_aws

log "INFO" "Starting Security Audit..."

# Define audit checks
audit_s3_buckets() {
    log "INFO" "Checking S3 bucket permissions..."
    local buckets
    buckets=$(aws s3api list-buckets --query 'Buckets[].Name' --output text)

    for bucket in $buckets; do
        local acl
        acl=$(aws s3api get-bucket-acl --bucket "$bucket" --query 'Grants[].Grantee.URI' --output text)
        
        if echo "${acl}" | grep -q 'http://acs.amazonaws.com/groups/global/AllUsers'; then
            log "WARN" "Bucket '$bucket' is publicly accessible!"
        else
            log "SUCCESS" "Bucket '$bucket' access policy is properly restricted."
        fi
    done
}

audit_iam_policies() {
    log "INFO" "Checking IAM policies for risky permissions..."
    local policies
    policies=$(aws iam list-policies --scope Local --query 'Policies[].[PolicyName,Arn]' --output text)

    while read -r name arn; do
        local document
        document=$(aws iam get-policy-version --policy-arn "$arn" --version-id "v1" --query 'PolicyVersion.Document' --output json)

        if echo "$document" | grep -q '"Effect": "Allow", "Action": "*"'; then
            log "WARN" "Policy '$name' has full access permissions!"
        else
            log "SUCCESS" "Policy '$name' permissions are controlled."
        fi
    done <<< "$policies"
}

# Add more audit checks as needed
# Example: audit_guardduty, audit_vpc_security_groups, etc.

main() {
    info "Running security checks..."
    
    audit_s3_buckets
    audit_iam_policies
    
    success "Security audit completed. Review the findings above."
}

# Run main function
main "$@"

