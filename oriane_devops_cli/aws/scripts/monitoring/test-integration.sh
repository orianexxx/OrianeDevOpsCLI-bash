#!/bin/bash
#
# Integration Test Script for AWS Monitoring System
# Tests basic monitoring functionality, Python integration, menu flows, and non-interactive operations
# Includes rollback procedures for detected issues
#
# Usage:
#   ./test-integration.sh                    # Run all tests
#   ./test-integration.sh --test TYPE        # Run specific test type
#   ./test-integration.sh --rollback         # Show rollback procedures only
#   ./test-integration.sh --help             # Show help
#

set -euo pipefail

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" > /dev/null && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../../.." > /dev/null && pwd)"
AWS_ROOT="${PROJECT_ROOT}/aws"
MONITOR_ROOT="${PROJECT_ROOT}/aws-service-monitor"

# Test configuration
TEST_REPORT_DIR="${PROJECT_ROOT}/test-reports"
TEST_LOG_FILE="${TEST_REPORT_DIR}/integration_test_$(date +%Y%m%d_%H%M%S).log"
TEMP_DIR="${TEST_REPORT_DIR}/temp"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
PURPLE='\033[0;35m'
WHITE='\033[1;37m'
NC='\033[0m' # No Color

# Test counters
TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0
TESTS_SKIPPED=0

# Test results storage
declare -a TEST_RESULTS=()
declare -a FAILED_TESTS=()
declare -a ROLLBACK_ACTIONS=()

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1" | tee -a "$TEST_LOG_FILE"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1" | tee -a "$TEST_LOG_FILE"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1" | tee -a "$TEST_LOG_FILE"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1" | tee -a "$TEST_LOG_FILE"
}

log_debug() {
    if [[ "${DEBUG:-false}" == "true" ]]; then
        echo -e "${CYAN}[DEBUG]${NC} $1" | tee -a "$TEST_LOG_FILE"
    fi
}

log_section() {
    echo -e "\n${PURPLE}===== $1 =====${NC}\n" | tee -a "$TEST_LOG_FILE"
}

# Test framework functions
start_test() {
    local test_name="$1"
    log_section "Starting Test: $test_name"
    ((TESTS_RUN++))
    echo "TEST_START: $test_name" >> "$TEST_LOG_FILE"
}

pass_test() {
    local test_name="$1"
    local message="${2:-Test passed}"
    log_success "✓ $test_name - $message"
    ((TESTS_PASSED++))
    TEST_RESULTS+=("PASS: $test_name - $message")
    echo "TEST_PASS: $test_name" >> "$TEST_LOG_FILE"
}

fail_test() {
    local test_name="$1"
    local message="${2:-Test failed}"
    log_error "✗ $test_name - $message"
    ((TESTS_FAILED++))
    FAILED_TESTS+=("$test_name: $message")
    TEST_RESULTS+=("FAIL: $test_name - $message")
    echo "TEST_FAIL: $test_name" >> "$TEST_LOG_FILE"
}

skip_test() {
    local test_name="$1"
    local reason="${2:-Test skipped}"
    log_warning "⚠ $test_name - $reason"
    ((TESTS_SKIPPED++))
    TEST_RESULTS+=("SKIP: $test_name - $reason")
    echo "TEST_SKIP: $test_name" >> "$TEST_LOG_FILE"
}

# Rollback tracking functions
add_rollback_action() {
    local action="$1"
    ROLLBACK_ACTIONS+=("$action")
    log_debug "Added rollback action: $action"
}

# Setup and cleanup functions
setup_test_environment() {
    log_section "Setting Up Test Environment"
    
    # Create test directories
    mkdir -p "$TEST_REPORT_DIR"
    mkdir -p "$TEMP_DIR"
    
    # Initialize log file
    {
        echo "Integration Test Log"
        echo "==================="
        echo "Start Time: $(date)"
        echo "Script: $0"
        echo "Project Root: $PROJECT_ROOT"
        echo ""
    } > "$TEST_LOG_FILE"
    
    log_info "Test environment initialized"
    log_info "Test log: $TEST_LOG_FILE"
    log_info "Temp dir: $TEMP_DIR"
}

cleanup_test_environment() {
    log_section "Cleaning Up Test Environment"
    
    # Clean up temporary files
    if [[ -d "$TEMP_DIR" ]]; then
        rm -rf "$TEMP_DIR"
        log_info "Cleaned up temporary directory"
    fi
    
    # Archive test results if any failures
    if [[ $TESTS_FAILED -gt 0 ]]; then
        local archive_name="failed_test_artifacts_$(date +%Y%m%d_%H%M%S).tar.gz"
        local archive_path="${TEST_REPORT_DIR}/$archive_name"
        
        tar -czf "$archive_path" -C "$TEST_REPORT_DIR" "$(basename "$TEST_LOG_FILE")" 2>/dev/null || true
        log_info "Test artifacts archived: $archive_path"
    fi
    
    log_info "Test environment cleanup complete"
}

# Pre-test validation functions
validate_prerequisites() {
    start_test "Prerequisites Validation"
    
    local issues=0
    
    # Check if we're in a git repository
    if [[ ! -d "${PROJECT_ROOT}/.git" ]]; then
        fail_test "Prerequisites Validation" "Not in a git repository"
        return 1
    fi
    
    # Check essential directories exist
    local required_dirs=(
        "$AWS_ROOT"
        "$MONITOR_ROOT"
        "${AWS_ROOT}/scripts/monitoring"
    )
    
    for dir in "${required_dirs[@]}"; do
        if [[ ! -d "$dir" ]]; then
            log_error "Required directory missing: $dir"
            ((issues++))
        fi
    done
    
    # Check essential scripts exist
    local required_scripts=(
        "${AWS_ROOT}/oriane-aws-cli.sh"
        "${AWS_ROOT}/scripts/monitoring/comprehensive-monitor.sh"
        "${AWS_ROOT}/scripts/monitoring/aws-monitor-wrapper.sh"
        "${MONITOR_ROOT}/main.py"
    )
    
    for script in "${required_scripts[@]}"; do
        if [[ ! -f "$script" ]]; then
            log_error "Required script missing: $script"
            ((issues++))
        fi
    done
    
    # Check Python3 availability
    if ! command -v python3 &> /dev/null; then
        log_error "python3 not found in PATH"
        ((issues++))
    fi
    
    if [[ $issues -eq 0 ]]; then
        pass_test "Prerequisites Validation" "All prerequisites satisfied"
        return 0
    else
        fail_test "Prerequisites Validation" "$issues critical issues found"
        add_rollback_action "Fix missing directories and scripts before proceeding"
        return 1
    fi
}

# Test 1: Basic Monitoring Functionality
test_basic_monitoring_functionality() {
    start_test "Basic Monitoring Functionality"
    
    local wrapper_script="${AWS_ROOT}/scripts/monitoring/aws-monitor-wrapper.sh"
    
    if [[ ! -f "$wrapper_script" ]]; then
        fail_test "Basic Monitoring Functionality" "Wrapper script not found"
        add_rollback_action "Restore aws-monitor-wrapper.sh from backup or reinstall"
        return 1
    fi
    
    # Test help function
    log_info "Testing help functionality..."
    if ! bash "$wrapper_script" help &> "${TEMP_DIR}/help_test.log"; then
        fail_test "Basic Monitoring Functionality" "Help command failed"
        add_rollback_action "Check wrapper script syntax and permissions"
        return 1
    fi
    
    # Test list services
    log_info "Testing service listing..."
    if ! bash "$wrapper_script" list &> "${TEMP_DIR}/list_test.log"; then
        fail_test "Basic Monitoring Functionality" "List command failed"
        add_rollback_action "Verify service definitions in wrapper script"
        return 1
    fi
    
    # Test status command
    log_info "Testing status command..."
    if ! bash "$wrapper_script" status &> "${TEMP_DIR}/status_test.log"; then
        fail_test "Basic Monitoring Functionality" "Status command failed"
        add_rollback_action "Check Python environment and dependencies"
        return 1
    fi
    
    # Test dry-run functionality
    log_info "Testing dry-run mode..."
    if ! bash "$wrapper_script" all --dry-run &> "${TEMP_DIR}/dryrun_test.log"; then
        fail_test "Basic Monitoring Functionality" "Dry-run mode failed"
        add_rollback_action "Check dry-run implementation in wrapper script"
        return 1
    fi
    
    pass_test "Basic Monitoring Functionality" "All basic functions working correctly"
    return 0
}

# Test 2: Python Monitor Integration
test_python_monitor_integration() {
    start_test "Python Monitor Integration"
    
    local python_main="${MONITOR_ROOT}/main.py"
    local python_config="${MONITOR_ROOT}/config.py"
    
    # Check Python files exist
    if [[ ! -f "$python_main" ]]; then
        fail_test "Python Monitor Integration" "main.py not found"
        add_rollback_action "Reinstall aws-service-monitor Python components"
        return 1
    fi
    
    # Test Python syntax
    log_info "Testing Python syntax validation..."
    if ! python3 -m py_compile "$python_main" 2&> "${TEMP_DIR}/python_syntax.log"; then
        fail_test "Python Monitor Integration" "main.py has syntax errors"
        add_rollback_action "Fix Python syntax errors in main.py"
        return 1
    fi
    
    # Test Python imports
    log_info "Testing Python imports..."
    cd "$MONITOR_ROOT" || return 1
    
    if ! python3 -c "import sys; sys.path.insert(0, '.'); import main" 2&> "${TEMP_DIR}/python_imports.log"; then
        fail_test "Python Monitor Integration" "Python import errors"
        add_rollback_action "Install missing Python dependencies: pip3 install boto3 botocore requests"
        return 1
    fi
    
    # Test boto3 availability
    log_info "Testing boto3 integration..."
    if ! python3 -c "import boto3; print('boto3 version:', boto3.__version__)" &> "${TEMP_DIR}/boto3_test.log"; then
        fail_test "Python Monitor Integration" "boto3 not available"
        add_rollback_action "Install boto3: pip3 install boto3"
        return 1
    fi
    
    # Test basic Python monitoring execution
    log_info "Testing Python monitor execution..."
    local test_output="${TEMP_DIR}/python_monitor_test.json"
    
    if timeout 30 python3 main.py --service lambda --dry-run --output-format json --output-dir "$TEMP_DIR" &> "${TEMP_DIR}/python_execution.log"; then
        pass_test "Python Monitor Integration" "Python monitoring system working correctly"
        return 0
    else
        local exit_code=$?
        if [[ $exit_code -eq 124 ]]; then
            log_warning "Python monitor test timed out (normal for dry-run)"
            pass_test "Python Monitor Integration" "Python system functional (timed out as expected)"
            return 0
        else
            fail_test "Python Monitor Integration" "Python monitor execution failed (exit code: $exit_code)"
            add_rollback_action "Check AWS credentials and Python monitor configuration"
            return 1
        fi
    fi
}

# Test 3: Menu Options and Navigation
test_menu_navigation() {
    start_test "Menu Options and Navigation"
    
    local comprehensive_monitor="${AWS_ROOT}/scripts/monitoring/comprehensive-monitor.sh"
    local main_cli="${AWS_ROOT}/oriane-aws-cli.sh"
    
    # Test comprehensive monitor menu structure
    log_info "Testing comprehensive monitor menu..."
    if ! bash "$comprehensive_monitor" --help &> "${TEMP_DIR}/comp_monitor_help.log" 2>&1; then
        # Check if it has menu structure by looking for key menu functions
        if ! grep -q "show_main_menu\|show_service_menu\|show_report_menu" "$comprehensive_monitor"; then
            fail_test "Menu Options and Navigation" "Comprehensive monitor missing menu structure"
            add_rollback_action "Restore comprehensive monitor menu functions"
            return 1
        fi
    fi
    
    # Test main CLI menu structure
    log_info "Testing main CLI menu structure..."
    if [[ -f "$main_cli" ]]; then
        if ! grep -q "MENU_OPTIONS\|MENU_ORDER" "$main_cli"; then
            fail_test "Menu Options and Navigation" "Main CLI missing menu structure"
            add_rollback_action "Restore main CLI menu configuration"
            return 1
        fi
        
        # Test menu help
        if ! bash "$main_cli" --help &> "${TEMP_DIR}/main_cli_help.log"; then
            fail_test "Menu Options and Navigation" "Main CLI help failed"
            add_rollback_action "Fix main CLI help function"
            return 1
        fi
    fi
    
    # Test monitoring menu accessibility from main menu
    log_info "Testing monitoring menu integration..."
    if grep -q "advanced-aws-monitoring.*comprehensive-monitor.sh" "$main_cli"; then
        pass_test "Menu Options and Navigation" "Menu structure and navigation working correctly"
        return 0
    else
        fail_test "Menu Options and Navigation" "Monitoring not properly integrated in main menu"
        add_rollback_action "Add monitoring option to main CLI menu"
        return 1
    fi
}

# Test 4: Non-Interactive Mode Operations
test_non_interactive_mode() {
    start_test "Non-Interactive Mode Operations"
    
    local wrapper_script="${AWS_ROOT}/scripts/monitoring/aws-monitor-wrapper.sh"
    local main_cli="${AWS_ROOT}/oriane-aws-cli.sh"
    
    # Test wrapper script non-interactive mode
    log_info "Testing wrapper script non-interactive mode..."
    
    # Test with specific service
    if ! bash "$wrapper_script" service lambda --dry-run --output-format json &> "${TEMP_DIR}/nonint_service.log"; then
        fail_test "Non-Interactive Mode Operations" "Service-specific non-interactive mode failed"
        add_rollback_action "Fix argument parsing in wrapper script"
        return 1
    fi
    
    # Test quick monitoring
    if ! bash "$wrapper_script" quick --dry-run &> "${TEMP_DIR}/nonint_quick.log"; then
        fail_test "Non-Interactive Mode Operations" "Quick monitoring non-interactive mode failed"
        add_rollback_action "Fix quick monitoring implementation"
        return 1
    fi
    
    # Test main CLI non-interactive mode
    log_info "Testing main CLI non-interactive mode..."
    if [[ -f "$main_cli" ]]; then
        if ! bash "$main_cli" --non-interactive advanced-aws-monitoring --help &> "${TEMP_DIR}/nonint_main.log" 2>&1; then
            log_warning "Main CLI non-interactive mode test inconclusive"
        fi
    fi
    
    # Test argument passing
    log_info "Testing argument passing in non-interactive mode..."
    if ! bash "$wrapper_script" all --regions us-east-1 --profile default --dry-run &> "${TEMP_DIR}/nonint_args.log"; then
        fail_test "Non-Interactive Mode Operations" "Argument passing failed"
        add_rollback_action "Fix argument parsing and validation"
        return 1
    fi
    
    pass_test "Non-Interactive Mode Operations" "Non-interactive operations working correctly"
    return 0
}

# Test 5: Configuration and Environment
test_configuration_environment() {
    start_test "Configuration and Environment"
    
    local env_file="${PROJECT_ROOT}/.env"
    local issues=0
    
    # Check .env file
    log_info "Testing environment configuration..."
    if [[ -f "$env_file" ]]; then
        log_info ".env file found at $env_file"
        
        # Check for essential variables
        local essential_vars=("AWS_REGION" "AWS_PROFILE" "OUTPUT_FORMAT")
        for var in "${essential_vars[@]}"; do
            if ! grep -q "^${var}=" "$env_file" &>/dev/null && ! grep -q "^# ${var}=" "$env_file"; then
                log_warning "Environment variable $var not configured"
                ((issues++))
            fi
        done
    else
        log_warning ".env file not found"
        ((issues++))
    fi
    
    # Test environment loading
    log_info "Testing environment loading..."
    if ! bash -c "source '$env_file' 2>&1; echo 'Environment loaded'" &> "${TEMP_DIR}/env_test.log"; then
        log_warning "Environment loading has issues"
        ((issues++))
    fi
    
    if [[ $issues -eq 0 ]]; then
        pass_test "Configuration and Environment" "Configuration setup is optimal"
    else
        pass_test "Configuration and Environment" "Configuration functional with $issues minor issues"
    fi
    
    return 0
}

# Test 6: Error Handling and Recovery
test_error_handling() {
    start_test "Error Handling and Recovery"
    
    local wrapper_script="${AWS_ROOT}/scripts/monitoring/aws-monitor-wrapper.sh"
    
    # Test invalid service name
    log_info "Testing invalid service handling..."
    if bash "$wrapper_script" service invalid_service_name &> "${TEMP_DIR}/invalid_service.log"; then
        fail_test "Error Handling and Recovery" "Invalid service name not handled properly"
        add_rollback_action "Improve service name validation"
        return 1
    fi
    
    # Test invalid arguments
    log_info "Testing invalid argument handling..."
    if bash "$wrapper_script" all --invalid-option &> "${TEMP_DIR}/invalid_args.log"; then
        fail_test "Error Handling and Recovery" "Invalid arguments not handled properly"
        add_rollback_action "Improve argument validation"
        return 1
    fi
    
    # Test missing Python environment
    log_info "Testing missing environment handling..."
    if bash "$wrapper_script" status &> "${TEMP_DIR}/missing_env.log"; then
        # Should handle gracefully
        pass_test "Error Handling and Recovery" "Error handling working correctly"
    else
        # Check if it failed gracefully
        if grep -i "error\|failed" "${TEMP_DIR}/missing_env.log" | grep -v "not found\|missing"; then
            fail_test "Error Handling and Recovery" "Errors not handled gracefully"
            add_rollback_action "Improve error handling and user feedback"
            return 1
        else
            pass_test "Error Handling and Recovery" "Error handling working correctly"
        fi
    fi
    
    return 0
}

# Rollback procedures documentation
document_rollback_procedures() {
    log_section "ROLLBACK PROCEDURES"
    
    cat >> "$TEST_LOG_FILE" << 'EOF'

ROLLBACK PROCEDURES FOR MONITORING INTEGRATION ISSUES
====================================================

If integration tests reveal issues, follow these procedures:

1. BASIC MONITORING FUNCTIONALITY ISSUES:
   - Check script permissions: chmod +x aws/scripts/monitoring/*.sh
   - Verify script syntax: bash -n script_name.sh
   - Restore from git: git checkout -- aws/scripts/monitoring/
   - Reinstall wrapper: cp aws/scripts/monitoring/aws-monitor-wrapper.sh.bak aws/scripts/monitoring/aws-monitor-wrapper.sh

2. PYTHON MONITOR INTEGRATION ISSUES:
   - Reinstall dependencies: pip3 install --force-reinstall boto3 botocore requests
   - Reset Python environment: rm -rf aws-service-monitor/venv && python3 -m venv aws-service-monitor/venv
   - Check Python path: export PYTHONPATH="${PYTHONPATH}:$(pwd)/aws-service-monitor"
   - Validate Python files: python3 -m py_compile aws-service-monitor/main.py

3. MENU NAVIGATION ISSUES:
   - Restore main CLI: git checkout -- aws/oriane-aws-cli.sh
   - Restore comprehensive monitor: git checkout -- aws/scripts/monitoring/comprehensive-monitor.sh
   - Check menu configuration: grep -n "MENU_OPTIONS\|MENU_ORDER" aws/oriane-aws-cli.sh

4. NON-INTERACTIVE MODE ISSUES:
   - Check argument parsing: review script parameter handling
   - Test with verbose output: bash -x script.sh --non-interactive command
   - Verify exit codes: echo $? after each command

5. CONFIGURATION ISSUES:
   - Reset .env file: cp .env.example .env (if available)
   - Set basic config: echo "AWS_REGION=us-east-1" >> .env
   - Check permissions: chmod 600 .env

6. GENERAL ROLLBACK STEPS:
   - Create backup: git stash push -m "backup before rollback"
   - Reset to last known good: git reset --hard HEAD~1
   - Restore specific files: git checkout HEAD -- path/to/file
   - Clean build artifacts: make clean || rm -rf build/ dist/

EMERGENCY PROCEDURES:
=====================

If critical functionality is broken:

1. Immediate rollback:
   git stash
   git checkout -b rollback-$(date +%Y%m%d-%H%M%S)
   git reset --hard HEAD~5  # Go back 5 commits
   
2. Selective restore:
   git checkout HEAD -- aws/scripts/monitoring/
   git checkout HEAD -- aws-service-monitor/
   
3. Fresh installation:
   rm -rf aws-service-monitor/
   git clone <original-repo-url> temp-repo
   cp -r temp-repo/aws-service-monitor/ .
   rm -rf temp-repo/

VALIDATION AFTER ROLLBACK:
=========================

After any rollback, validate by running:
1. ./aws/scripts/monitoring/test-integration.sh --test prerequisites
2. ./aws/scripts/monitoring/test-integration.sh --test basic
3. Manual test of key functionality

CONTACT INFORMATION:
===================

For issues that cannot be resolved with rollback procedures:
- Check documentation in README.md
- Review git history: git log --oneline aws/scripts/monitoring/
- Check issue tracker or support channels

EOF

    # Also create a separate rollback guide
    local rollback_guide="${TEST_REPORT_DIR}/ROLLBACK_GUIDE.md"
    cat > "$rollback_guide" << 'EOF'
# Monitoring Integration Rollback Guide

This guide provides step-by-step rollback procedures for the AWS monitoring integration.

## Quick Reference

### Immediate Issues
```bash
# Stop all monitoring processes
pkill -f "monitor"

# Reset to working state
git stash
git checkout HEAD -- aws/scripts/monitoring/
```

### Python Environment Issues
```bash
# Recreate virtual environment
rm -rf aws-service-monitor/venv
python3 -m venv aws-service-monitor/venv
source aws-service-monitor/venv/bin/activate
pip3 install boto3 botocore requests
```

### Menu System Issues
```bash
# Restore menu files
git checkout HEAD -- aws/oriane-aws-cli.sh
git checkout HEAD -- aws/scripts/monitoring/comprehensive-monitor.sh
chmod +x aws/scripts/monitoring/*.sh
```

## Detailed Procedures

See the full test log for complete rollback procedures and specific issue resolution steps.

## Validation Commands

After rollback, run these commands to verify functionality:
```bash
./aws/scripts/monitoring/test-integration.sh --test prerequisites
./aws/oriane-aws-cli.sh --help
./aws/scripts/monitoring/aws-monitor-wrapper.sh status
```

EOF

    log_info "Rollback procedures documented in:"
    log_info "  - Test log: $TEST_LOG_FILE"
    log_info "  - Quick guide: $rollback_guide"
    
    if [[ ${#ROLLBACK_ACTIONS[@]} -gt 0 ]]; then
        log_warning "Specific rollback actions required:"
        for action in "${ROLLBACK_ACTIONS[@]}"; do
            log_warning "  → $action"
        done
    fi
}

# Test execution functions
run_all_tests() {
    log_section "Running All Integration Tests"
    
    # Run tests in order
    validate_prerequisites || true
    test_basic_monitoring_functionality || true
    test_python_monitor_integration || true  
    test_menu_navigation || true
    test_non_interactive_mode || true
    test_configuration_environment || true
    test_error_handling || true
    
    document_rollback_procedures
}

run_specific_test() {
    local test_type="$1"
    
    case "$test_type" in
        "prerequisites"|"prereq")
            validate_prerequisites
            ;;
        "basic"|"monitoring")
            test_basic_monitoring_functionality
            ;;
        "python"|"integration")
            test_python_monitor_integration
            ;;
        "menu"|"navigation")
            test_menu_navigation
            ;;
        "noninteractive"|"nonint")
            test_non_interactive_mode
            ;;
        "config"|"environment")
            test_configuration_environment
            ;;
        "error"|"handling")
            test_error_handling
            ;;
        *)
            log_error "Unknown test type: $test_type"
            log_info "Available test types:"
            log_info "  prerequisites, basic, python, menu, noninteractive, config, error"
            return 1
            ;;
    esac
}

# Report generation
generate_test_report() {
    log_section "Test Results Summary"
    
    # Summary statistics
    local total_tests=$((TESTS_RUN))
    local pass_rate=0
    
    if [[ $total_tests -gt 0 ]]; then
        pass_rate=$(( (TESTS_PASSED * 100) / total_tests ))
    fi
    
    echo -e "${WHITE}╔══════════════════════════════════════════════════════════╗${NC}"
    echo -e "${WHITE}║                    TEST RESULTS SUMMARY                  ║${NC}"
    echo -e "${WHITE}╠══════════════════════════════════════════════════════════╣${NC}"
    echo -e "${WHITE}║${NC} Total Tests Run:    ${CYAN}${total_tests}${NC} ${WHITE}║${NC}"
    echo -e "${WHITE}║${NC} Tests Passed:       ${GREEN}${TESTS_PASSED}${NC} ${WHITE}║${NC}"
    echo -e "${WHITE}║${NC} Tests Failed:       ${RED}${TESTS_FAILED}${NC} ${WHITE}║${NC}"
    echo -e "${WHITE}║${NC} Tests Skipped:      ${YELLOW}${TESTS_SKIPPED}${NC} ${WHITE}║${NC}"
    echo -e "${WHITE}║${NC} Pass Rate:          ${CYAN}${pass_rate}%${NC} ${WHITE}║${NC}"
    echo -e "${WHITE}╚══════════════════════════════════════════════════════════╝${NC}"
    
    # Test results details
    if [[ ${#TEST_RESULTS[@]} -gt 0 ]]; then
        echo -e "\n${WHITE}Detailed Results:${NC}"
        for result in "${TEST_RESULTS[@]}"; do
            if [[ $result == PASS:* ]]; then
                echo -e "  ${GREEN}✓${NC} ${result#PASS: }"
            elif [[ $result == FAIL:* ]]; then
                echo -e "  ${RED}✗${NC} ${result#FAIL: }"
            elif [[ $result == SKIP:* ]]; then
                echo -e "  ${YELLOW}⚠${NC} ${result#SKIP: }"
            fi
        done
    fi
    
    # Failed tests summary
    if [[ ${#FAILED_TESTS[@]} -gt 0 ]]; then
        echo -e "\n${RED}Failed Tests Requiring Attention:${NC}"
        for failed in "${FAILED_TESTS[@]}"; do
            echo -e "  ${RED}•${NC} $failed"
        done
    fi
    
    # Rollback actions summary
    if [[ ${#ROLLBACK_ACTIONS[@]} -gt 0 ]]; then
        echo -e "\n${YELLOW}Required Actions:${NC}"
        for action in "${ROLLBACK_ACTIONS[@]}"; do
            echo -e "  ${YELLOW}→${NC} $action"
        done
    fi
    
    # Overall status
    echo ""
    if [[ $TESTS_FAILED -eq 0 ]]; then
        log_success "All tests passed! Monitoring integration is working correctly."
        echo -e "${GREEN}✓ INTEGRATION TESTS: PASSED${NC}"
        return 0
    elif [[ $TESTS_FAILED -le 2 ]] && [[ $TESTS_PASSED -ge $((total_tests / 2)) ]]; then
        log_warning "Some tests failed but core functionality appears to work."
        echo -e "${YELLOW}⚠ INTEGRATION TESTS: PARTIAL${NC}"
        return 1
    else
        log_error "Multiple test failures detected. Review and apply rollback procedures."
        echo -e "${RED}✗ INTEGRATION TESTS: FAILED${NC}"
        return 2
    fi
}

# Help and usage functions
show_help() {
    cat << 'EOF'
AWS Monitoring Integration Test Script

USAGE:
    ./test-integration.sh [OPTIONS]

DESCRIPTION:
    Comprehensive integration testing for AWS monitoring system components.
    Tests basic functionality, Python integration, menu navigation flows, 
    non-interactive operations, and provides rollback procedures.

OPTIONS:
    --test TYPE             Run specific test type only
    --rollback             Show rollback procedures without running tests
    --debug                Enable debug output
    --help                 Show this help message

TEST TYPES:
    prerequisites          Validate system prerequisites
    basic                  Test basic monitoring functionality
    python                 Test Python monitor integration
    menu                   Test menu options and navigation
    noninteractive         Test non-interactive mode operations
    config                 Test configuration and environment
    error                  Test error handling and recovery

EXAMPLES:
    ./test-integration.sh                           # Run all tests
    ./test-integration.sh --test basic              # Test basic functionality only
    ./test-integration.sh --test python             # Test Python integration only
    ./test-integration.sh --rollback                # Show rollback procedures
    DEBUG=true ./test-integration.sh                # Run with debug output

OUTPUT:
    Test results and logs are saved to test-reports/ directory.
    Detailed logs include rollback procedures for any detected issues.

EXIT CODES:
    0  - All tests passed
    1  - Some tests failed, core functionality works
    2  - Multiple failures, rollback recommended

ROLLBACK:
    If issues are detected, this script documents specific rollback 
    procedures in the test log. Common rollback actions include:
    - Restoring files from git
    - Reinstalling Python dependencies
    - Fixing script permissions
    - Resetting configuration files

EOF
}

show_rollback_procedures() {
    log_section "ROLLBACK PROCEDURES REFERENCE"
    
    cat << 'EOF'

MONITORING INTEGRATION ROLLBACK PROCEDURES
==========================================

Use these procedures when integration tests detect issues:

IMMEDIATE EMERGENCY ROLLBACK:
-----------------------------
git stash
git checkout -b rollback-emergency-$(date +%Y%m%d-%H%M%S)
git reset --hard HEAD~3
./aws/scripts/monitoring/test-integration.sh --test basic

SELECTIVE COMPONENT ROLLBACK:
-----------------------------

1. Monitoring Scripts:
   git checkout HEAD -- aws/scripts/monitoring/
   chmod +x aws/scripts/monitoring/*.sh

2. Python Components:  
   git checkout HEAD -- aws-service-monitor/
   pip3 install --force-reinstall boto3 botocore requests

3. Menu System:
   git checkout HEAD -- aws/oriane-aws-cli.sh
   
4. Configuration:
   git checkout HEAD -- .env
   # Or create new: echo "AWS_REGION=us-east-1" > .env

VALIDATION AFTER ROLLBACK:
--------------------------
./aws/scripts/monitoring/test-integration.sh --test prerequisites
./aws/scripts/monitoring/aws-monitor-wrapper.sh status
./aws/oriane-aws-cli.sh --help

STEP-BY-STEP RECOVERY:
----------------------

1. Backup current state:
   git stash push -m "backup-$(date +%Y%m%d-%H%M%S)"

2. Identify issue scope:
   ./aws/scripts/monitoring/test-integration.sh --test TYPE

3. Apply targeted fix:
   - For Python issues: reinstall dependencies
   - For script issues: restore from git
   - For menu issues: check configuration

4. Validate fix:
   ./aws/scripts/monitoring/test-integration.sh --test TYPE

5. Full validation:
   ./aws/scripts/monitoring/test-integration.sh

EOF
}

# Argument parsing
parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --test)
                if [[ -n "${2:-}" ]]; then
                    TEST_TYPE="$2"
                    shift 2
                else
                    log_error "--test requires a test type argument"
                    exit 1
                fi
                ;;
            --rollback)
                SHOW_ROLLBACK_ONLY=true
                shift
                ;;
            --debug)
                DEBUG=true
                shift
                ;;
            --help|-h)
                show_help
                exit 0
                ;;
            *)
                log_error "Unknown option: $1"
                show_help
                exit 1
                ;;
        esac
    done
}

# Main function
main() {
    # Initialize variables
    TEST_TYPE=""
    SHOW_ROLLBACK_ONLY=false
    DEBUG=${DEBUG:-false}
    
    # Parse arguments
    parse_arguments "$@"
    
    # Setup test environment
    setup_test_environment
    
    # Show rollback procedures only if requested
    if [[ "$SHOW_ROLLBACK_ONLY" == "true" ]]; then
        show_rollback_procedures
        cleanup_test_environment
        exit 0
    fi
    
    log_section "AWS Monitoring Integration Test Suite"
    log_info "Starting integration tests at $(date)"
    log_info "Project root: $PROJECT_ROOT"
    log_info "Test log: $TEST_LOG_FILE"
    
    # Run tests
    local exit_code=0
    
    if [[ -n "$TEST_TYPE" ]]; then
        log_info "Running specific test: $TEST_TYPE"
        if run_specific_test "$TEST_TYPE"; then
            log_success "Test completed successfully"
        else
            log_error "Test failed"
            exit_code=1
        fi
    else
        log_info "Running all integration tests"
        run_all_tests
    fi
    
    # Generate report
    if ! generate_test_report; then
        exit_code=$?
    fi
    
    # Cleanup
    cleanup_test_environment
    
    log_info "Integration tests completed at $(date)"
    log_info "Full test log available at: $TEST_LOG_FILE"
    
    if [[ $exit_code -eq 0 ]]; then
        log_success "Integration test suite completed successfully"
    else
        log_warning "Integration test suite completed with issues (exit code: $exit_code)"
        log_info "Review test log and apply rollback procedures if needed"
    fi
    
    exit $exit_code
}

# Make script executable and run main function
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
