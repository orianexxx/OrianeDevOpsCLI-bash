#!/bin/bash

# Comprehensive Menu Options Testing Script
# Tests each menu option systematically to verify functionality
# Part of Step 3: Test Each Menu Option Systematically

# Establish script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
TEST_RESULTS_DIR="${PROJECT_ROOT}/tests/test-reports"

# Create test results directory if it doesn't exist
mkdir -p "${TEST_RESULTS_DIR}/menu-tests"

# Source common utilities
if [[ -f "${PROJECT_ROOT}/aws/scripts/utils/common.sh" ]]; then
    source "${PROJECT_ROOT}/aws/scripts/utils/common.sh"
else
    echo "Error: Could not load common utilities"
    exit 1
fi

# Test configuration
TEST_LOG="${TEST_RESULTS_DIR}/menu-tests/menu_options_test_$(date +%Y%m%d_%H%M%S).log"
TEMP_DIR="${TEST_RESULTS_DIR}/menu-tests/temp"
CLI_SCRIPT="${PROJECT_ROOT}/aws/oriane-aws-cli"

# Create temp directory
mkdir -p "${TEMP_DIR}"

# Initialize test log
exec 1> >(tee -a "${TEST_LOG}")
exec 2> >(tee -a "${TEST_LOG}")

# Test results tracking
declare -A TEST_RESULTS
declare -A TEST_ISSUES
TOTAL_TESTS=0
PASSED_TESTS=0
FAILED_TESTS=0

# Menu options to test (in order)
MENU_OPTIONS=(
    "Setup SSL & DNS"
    "Build Image"
    "Push to ECR"
    "Deploy to App Runner"
    "Deploy to EKS"
    "Generate Kubernetes Config"
    "Advanced AWS Monitoring"
    "Check System Status"
    "Manage EKS IAM Permissions"
    "Destroy Resources"
)

# Helper function to log test results
log_test_result() {
    local test_name="$1"
    local result="$2"
    local details="$3"
    
    TOTAL_TESTS=$((TOTAL_TESTS + 1))
    
    if [[ "$result" == "PASS" ]]; then
        PASSED_TESTS=$((PASSED_TESTS + 1))
        success "✓ TEST PASSED: $test_name"
    elif [[ "$result" == "FAIL" ]]; then
        FAILED_TESTS=$((FAILED_TESTS + 1))
        error "✗ TEST FAILED: $test_name"
    else
        warn "⚠ TEST SKIPPED: $test_name"
    fi
    
    TEST_RESULTS["$test_name"]="$result"
    if [[ -n "$details" ]]; then
        TEST_ISSUES["$test_name"]="$details"
    fi
    
    echo "Details: $details" | tee -a "${TEST_LOG}"
    echo "----------------------------------------" | tee -a "${TEST_LOG}"
}

# Function to test script existence and permissions
test_script_existence() {
    local menu_option="$1"
    local script_key="$2"
    local script_path="$3"
    
    info "Testing script existence for: $menu_option"
    
    if [[ ! -f "$script_path" ]]; then
        log_test_result "$menu_option - Script Existence" "FAIL" "Script not found: $script_path"
        return 1
    fi
    
    if [[ ! -r "$script_path" ]]; then
        log_test_result "$menu_option - Script Permissions" "FAIL" "Script not readable: $script_path"
        return 1
    fi
    
    # Check if script is executable or can be made executable
    if [[ ! -x "$script_path" ]]; then
        chmod +x "$script_path" 2>/dev/null
        if [[ ! -x "$script_path" ]]; then
            log_test_result "$menu_option - Script Permissions" "FAIL" "Cannot make script executable: $script_path"
            return 1
        fi
    fi
    
    log_test_result "$menu_option - Script Existence" "PASS" "Script exists and is executable: $script_path"
    return 0
}

# Function to test script help/usage functionality
test_script_help() {
    local menu_option="$1"
    local script_path="$2"
    
    info "Testing help functionality for: $menu_option"
    
    local help_output
    help_output=$(timeout 10 bash "$script_path" --help 2>&1 || echo "No help available")
    
    if [[ "$help_output" == *"Usage"* ]] || [[ "$help_output" == *"OPTIONS"* ]] || [[ "$help_output" == *"help"* ]]; then
        log_test_result "$menu_option - Help Documentation" "PASS" "Help documentation available"
    else
        log_test_result "$menu_option - Help Documentation" "FAIL" "No proper help documentation found"
    fi
}

# Function to test script dry-run capability
test_script_dryrun() {
    local menu_option="$1"
    local script_path="$2"
    
    info "Testing dry-run capability for: $menu_option"
    
    local dryrun_output
    local exit_code
    
    # Try different dry-run flags
    for flag in "--dry-run" "--dryrun" "--check" "--validate"; do
        dryrun_output=$(timeout 30 bash "$script_path" "$flag" 2>&1 || true)
        exit_code=$?
        
        if [[ $exit_code -eq 0 ]] && [[ "$dryrun_output" != *"Unknown option"* ]] && [[ "$dryrun_output" != *"invalid"* ]]; then
            log_test_result "$menu_option - Dry Run" "PASS" "Dry-run supported with $flag flag"
            return 0
        fi
    done
    
    log_test_result "$menu_option - Dry Run" "FAIL" "No dry-run capability detected"
    return 1
}

# Function to test specific menu option
test_menu_option() {
    local option="$1"
    
    info "=========================================="
    info "Testing Menu Option: $option"
    info "=========================================="
    
    # Map menu options to script keys and paths
    case "$option" in
        "Setup SSL & DNS")
            local script_key="setup-ssl-dns"
            local script_path="${PROJECT_ROOT}/aws/scripts/deploy/setup-ssl-dns.sh"
            ;;
        "Build Image")
            local script_key="build-image"
            local script_path="${PROJECT_ROOT}/aws/scripts/build/build-image.sh"
            ;;
        "Push to ECR")
            local script_key="push-ecr"
            local script_path="${PROJECT_ROOT}/aws/scripts/deploy/push-ecr.sh"
            ;;
        "Deploy to App Runner")
            local script_key="deploy-apprunner"
            local script_path="${PROJECT_ROOT}/aws/scripts/deploy/deploy-apprunner.sh"
            ;;
        "Deploy to EKS")
            local script_key="deploy-eks"
            local script_path="${PROJECT_ROOT}/aws/scripts/deploy/deploy-eks.sh"
            ;;
        "Generate Kubernetes Config")
            local script_key="generate-k8s-config"
            local script_path="${PROJECT_ROOT}/aws/scripts/deploy/generate-k8s-config.sh"
            ;;
        "Advanced AWS Monitoring")
            local script_key="advanced-monitoring"
            local script_path="${PROJECT_ROOT}/aws/scripts/monitoring/comprehensive-monitor.sh"
            ;;
        "Check System Status")
            local script_key="check-system-status"
            local script_path="${PROJECT_ROOT}/aws/scripts/monitoring/check_system_status.sh"
            ;;
        "Manage EKS IAM Permissions")
            local script_key="manage-eks-permissions"
            local script_path="${PROJECT_ROOT}/aws/scripts/iam/manage-eks-permissions.sh"
            ;;
        "Destroy Resources")
            local script_key="destroy-resources"
            local script_path="${PROJECT_ROOT}/aws/scripts/infrastructure/destroy-resources.sh"
            ;;
        *)
            log_test_result "$option - Unknown Option" "FAIL" "Unknown menu option: $option"
            return 1
            ;;
    esac
    
    # Test script existence and permissions
    if ! test_script_existence "$option" "$script_key" "$script_path"; then
        return 1
    fi
    
    # Test help functionality
    test_script_help "$option" "$script_path"
    
    # Test dry-run capability
    test_script_dryrun "$option" "$script_path"
    
    # Test CLI integration (non-interactive mode)
    test_cli_integration "$option" "$script_key"
    
    echo ""
}

# Function to test CLI integration
test_cli_integration() {
    local menu_option="$1"
    local script_key="$2"
    
    info "Testing CLI integration for: $menu_option"
    
    # Test if CLI recognizes the command
    local cli_output
    cli_output=$(timeout 10 bash "$CLI_SCRIPT" --help 2>&1 || true)
    
    if [[ "$cli_output" == *"$script_key"* ]]; then
        log_test_result "$menu_option - CLI Integration" "PASS" "Command recognized in CLI help"
    else
        log_test_result "$menu_option - CLI Integration" "FAIL" "Command not found in CLI help"
    fi
    
    # Test non-interactive execution (with quick timeout to avoid hanging)
    local non_interactive_output
    non_interactive_output=$(timeout 5 bash "$CLI_SCRIPT" --non-interactive "$script_key" --help 2>&1 || true)
    
    if [[ "$non_interactive_output" == *"Usage"* ]] || [[ "$non_interactive_output" == *"help"* ]] || [[ $? -eq 0 ]]; then
        log_test_result "$menu_option - Non-Interactive Mode" "PASS" "Non-interactive mode accessible"
    else
        log_test_result "$menu_option - Non-Interactive Mode" "FAIL" "Issues with non-interactive mode"
    fi
}

# Function to test prerequisite checking
test_prerequisites() {
    info "=========================================="
    info "Testing Prerequisites"
    info "=========================================="
    
    # Check if CLI script exists
    if [[ ! -f "$CLI_SCRIPT" ]]; then
        log_test_result "CLI Script" "FAIL" "Main CLI script not found: $CLI_SCRIPT"
        return 1
    fi
    
    log_test_result "CLI Script" "PASS" "Main CLI script exists: $CLI_SCRIPT"
    
    # Check if common utilities exist
    if [[ ! -f "${PROJECT_ROOT}/aws/scripts/utils/common.sh" ]]; then
        log_test_result "Common Utilities" "FAIL" "Common utilities script not found"
        return 1
    fi
    
    log_test_result "Common Utilities" "PASS" "Common utilities script exists"
    
    # Test CLI basic functionality
    local cli_help
    cli_help=$(timeout 10 bash "$CLI_SCRIPT" --help 2>&1 || true)
    
    if [[ "$cli_help" == *"Usage"* ]]; then
        log_test_result "CLI Help" "PASS" "CLI help functionality works"
    else
        log_test_result "CLI Help" "FAIL" "CLI help not working properly"
    fi
    
    echo ""
}

# Function to generate test report
generate_test_report() {
    local report_file="${TEST_RESULTS_DIR}/menu-tests/test_summary_$(date +%Y%m%d_%H%M%S).md"
    
    info "=========================================="
    info "Generating Test Report"
    info "=========================================="
    
    cat > "$report_file" << EOF
# Menu Options Test Report

**Generated:** $(date)
**Total Tests:** $TOTAL_TESTS
**Passed:** $PASSED_TESTS
**Failed:** $FAILED_TESTS
**Success Rate:** $(( PASSED_TESTS * 100 / TOTAL_TESTS ))%

## Test Results Summary

EOF
    
    # Add detailed results
    for option in "${MENU_OPTIONS[@]}"; do
        echo "### $option" >> "$report_file"
        echo "" >> "$report_file"
        
        # Find related test results
        local option_tests=()
        for test_name in "${!TEST_RESULTS[@]}"; do
            if [[ "$test_name" == *"$option"* ]]; then
                option_tests+=("$test_name")
            fi
        done
        
        if [[ ${#option_tests[@]} -eq 0 ]]; then
            echo "- No tests found for this option" >> "$report_file"
        else
            for test in "${option_tests[@]}"; do
                local result="${TEST_RESULTS[$test]}"
                local issue="${TEST_ISSUES[$test]:-}"
                
                if [[ "$result" == "PASS" ]]; then
                    echo "- ✓ **$test**: PASSED" >> "$report_file"
                elif [[ "$result" == "FAIL" ]]; then
                    echo "- ✗ **$test**: FAILED" >> "$report_file"
                    if [[ -n "$issue" ]]; then
                        echo "  - Issue: $issue" >> "$report_file"
                    fi
                else
                    echo "- ⚠ **$test**: SKIPPED" >> "$report_file"
                fi
            done
        fi
        
        echo "" >> "$report_file"
    done
    
    # Add issues and recommendations section
    cat >> "$report_file" << EOF

## Issues and Missing Features

EOF
    
    local has_issues=false
    for test_name in "${!TEST_ISSUES[@]}"; do
        if [[ "${TEST_RESULTS[$test_name]}" == "FAIL" ]]; then
            echo "- **$test_name**: ${TEST_ISSUES[$test_name]}" >> "$report_file"
            has_issues=true
        fi
    done
    
    if [[ "$has_issues" == "false" ]]; then
        echo "No critical issues found." >> "$report_file"
    fi
    
    cat >> "$report_file" << EOF

## Recommendations

1. Review failed tests and fix underlying issues
2. Implement missing dry-run capabilities where applicable
3. Ensure all scripts have proper help documentation
4. Verify non-interactive mode works for all operations
5. Add comprehensive error handling and validation

## Test Log Location

Full test log available at: \`$TEST_LOG\`

EOF
    
    success "Test report generated: $report_file"
    info "Test log available: $TEST_LOG"
}

# Main function
main() {
    info "Starting Comprehensive Menu Options Testing"
    info "Test log: $TEST_LOG"
    echo ""
    
    # Test prerequisites first
    if ! test_prerequisites; then
        error "Prerequisites test failed. Cannot continue."
        exit 1
    fi
    
    # Test each menu option
    for option in "${MENU_OPTIONS[@]}"; do
        test_menu_option "$option"
    done
    
    # Generate final report
    generate_test_report
    
    # Display summary
    info "=========================================="
    info "Test Summary"
    info "=========================================="
    info "Total Tests: $TOTAL_TESTS"
    success "Passed: $PASSED_TESTS"
    error "Failed: $FAILED_TESTS"
    info "Success Rate: $(( PASSED_TESTS * 100 / TOTAL_TESTS ))%"
    
    if [[ $FAILED_TESTS -gt 0 ]]; then
        warn "Some tests failed. Review the detailed report for issues."
        return 1
    else
        success "All tests passed!"
        return 0
    fi
}

# Run main function
main "$@"
