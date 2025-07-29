#!/bin/bash

# AWS Service Monitor - Test Runner Script
# Executes unit tests, integration tests, and generates coverage reports

set -e  # Exit on any error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
TEST_DIR="${PROJECT_ROOT}/tests"
COVERAGE_DIR="${PROJECT_ROOT}/coverage"
REPORTS_DIR="${PROJECT_ROOT}/test_reports"

# Default configuration
RUN_UNIT_TESTS=true
RUN_INTEGRATION_TESTS=true
GENERATE_COVERAGE=true
GENERATE_REPORTS=true
VERBOSE=false
CLEAN_BEFORE=false
PARALLEL=false

# Function to print colored output
print_status() {
    local color=$1
    local message=$2
    echo -e "${color}${message}${NC}"
}

# Function to print help
show_help() {
    cat << EOF
AWS Service Monitor - Test Runner

Usage: $0 [OPTIONS]

Options:
    --unit-only           Run only unit tests
    --integration-only    Run only integration tests
    --no-coverage         Skip coverage report generation
    --no-reports          Skip test report generation
    --verbose, -v         Enable verbose output
    --clean              Clean test artifacts before running
    --parallel           Run tests in parallel
    --help, -h           Show this help message

Examples:
    $0                   # Run all tests with coverage
    $0 --unit-only -v    # Run only unit tests with verbose output
    $0 --clean --parallel # Clean and run tests in parallel
    $0 --integration-only --no-coverage # Integration tests only, no coverage

Environment Variables:
    PYTHON_CMD          Python command to use (default: python3)
    TEST_TIMEOUT        Test timeout in seconds (default: 300)
    PYTEST_ARGS         Additional pytest arguments
EOF
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --unit-only)
            RUN_INTEGRATION_TESTS=false
            shift
            ;;
        --integration-only)
            RUN_UNIT_TESTS=false
            shift
            ;;
        --no-coverage)
            GENERATE_COVERAGE=false
            shift
            ;;
        --no-reports)
            GENERATE_REPORTS=false
            shift
            ;;
        --verbose|-v)
            VERBOSE=true
            shift
            ;;
        --clean)
            CLEAN_BEFORE=true
            shift
            ;;
        --parallel)
            PARALLEL=true
            shift
            ;;
        --help|-h)
            show_help
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            show_help
            exit 1
            ;;
    esac
done

# Configuration
PYTHON_CMD=${PYTHON_CMD:-python3}
TEST_TIMEOUT=${TEST_TIMEOUT:-300}
PYTEST_ARGS=${PYTEST_ARGS:-""}

print_status $BLUE "=== AWS Service Monitor Test Runner ==="
print_status $BLUE "Project Root: $PROJECT_ROOT"
print_status $BLUE "Test Directory: $TEST_DIR"
echo ""

# Check if we're in the right directory
if [[ ! -f "$PROJECT_ROOT/main.py" ]]; then
    print_status $RED "Error: main.py not found. Please run from project root."
    exit 1
fi

# Change to project root
cd "$PROJECT_ROOT"

# Create necessary directories
mkdir -p "$COVERAGE_DIR" "$REPORTS_DIR" "$TEST_DIR"

# Clean previous artifacts if requested
if [[ "$CLEAN_BEFORE" == "true" ]]; then
    print_status $YELLOW "Cleaning previous test artifacts..."
    rm -rf "$COVERAGE_DIR"/* "$REPORTS_DIR"/* 2>/dev/null || true
    find . -name "*.pyc" -delete 2>/dev/null || true
    find . -name "__pycache__" -type d -exec rm -rf {} + 2>/dev/null || true
    find . -name ".pytest_cache" -type d -exec rm -rf {} + 2>/dev/null || true
    print_status $GREEN "✓ Cleaned test artifacts"
    echo ""
fi

# Check Python version
print_status $BLUE "Checking Python environment..."
$PYTHON_CMD --version
if ! $PYTHON_CMD -c "import sys; assert sys.version_info >= (3, 7)" 2>/dev/null; then
    print_status $RED "Error: Python 3.7+ required"
    exit 1
fi
print_status $GREEN "✓ Python version check passed"

# Check if pytest is installed
if ! $PYTHON_CMD -c "import pytest" 2>/dev/null; then
    print_status $YELLOW "pytest not installed, installing..."
    $PYTHON_CMD -m pip install pytest pytest-cov pytest-xdist pytest-html
fi

# Check if coverage is requested and available
if [[ "$GENERATE_COVERAGE" == "true" ]]; then
    if ! $PYTHON_CMD -c "import coverage" 2>/dev/null; then
        print_status $YELLOW "coverage not installed, installing..."
        $PYTHON_CMD -m pip install coverage
    fi
fi

# Set up pytest arguments
PYTEST_BASE_ARGS=""
if [[ "$VERBOSE" == "true" ]]; then
    PYTEST_BASE_ARGS="$PYTEST_BASE_ARGS -v"
fi

if [[ "$PARALLEL" == "true" ]]; then
    if $PYTHON_CMD -c "import pytest_xdist" 2>/dev/null; then
        PYTEST_BASE_ARGS="$PYTEST_BASE_ARGS -n auto"
    else
        print_status $YELLOW "pytest-xdist not available, running tests sequentially"
    fi
fi

# Coverage configuration
COVERAGE_ARGS=""
if [[ "$GENERATE_COVERAGE" == "true" ]]; then
    COVERAGE_ARGS="--cov=. --cov-report=html:$COVERAGE_DIR/html --cov-report=xml:$COVERAGE_DIR/coverage.xml --cov-report=term"
fi

# Report configuration
REPORT_ARGS=""
if [[ "$GENERATE_REPORTS" == "true" ]]; then
    REPORT_ARGS="--html=$REPORTS_DIR/test_report.html --self-contained-html"
fi

# Initialize test results
UNIT_TEST_EXIT_CODE=0
INTEGRATION_TEST_EXIT_CODE=0
OVERALL_EXIT_CODE=0

echo ""
print_status $BLUE "=== Running Tests ==="

# Run unit tests
if [[ "$RUN_UNIT_TESTS" == "true" ]]; then
    print_status $BLUE "Running unit tests..."
    
    UNIT_TEST_ARGS="$PYTEST_BASE_ARGS $COVERAGE_ARGS $REPORT_ARGS"
    if [[ "$PYTEST_ARGS" ]]; then
        UNIT_TEST_ARGS="$UNIT_TEST_ARGS $PYTEST_ARGS"
    fi
    
    # Find unit test files
    UNIT_TEST_FILES=$(find "$TEST_DIR" -name "test_*.py" ! -name "*integration*" 2>/dev/null || echo "")
    
    if [[ -z "$UNIT_TEST_FILES" ]]; then
        print_status $YELLOW "⚠ No unit test files found"
    else
        print_status $BLUE "Found unit tests: $(echo $UNIT_TEST_FILES | wc -w) files"
        
        if timeout $TEST_TIMEOUT $PYTHON_CMD -m pytest $UNIT_TEST_ARGS $UNIT_TEST_FILES; then
            print_status $GREEN "✓ Unit tests passed"
        else
            UNIT_TEST_EXIT_CODE=$?
            print_status $RED "✗ Unit tests failed (exit code: $UNIT_TEST_EXIT_CODE)"
            OVERALL_EXIT_CODE=$UNIT_TEST_EXIT_CODE
        fi
    fi
    echo ""
fi

# Run integration tests
if [[ "$RUN_INTEGRATION_TESTS" == "true" ]]; then
    print_status $BLUE "Running integration tests..."
    
    INTEGRATION_TEST_ARGS="$PYTEST_BASE_ARGS"
    if [[ "$GENERATE_REPORTS" == "true" ]]; then
        INTEGRATION_TEST_ARGS="$INTEGRATION_TEST_ARGS --html=$REPORTS_DIR/integration_test_report.html --self-contained-html"
    fi
    if [[ "$PYTEST_ARGS" ]]; then
        INTEGRATION_TEST_ARGS="$INTEGRATION_TEST_ARGS $PYTEST_ARGS"
    fi
    
    # Find integration test files
    INTEGRATION_TEST_FILES=$(find "$TEST_DIR" -name "*integration*.py" 2>/dev/null || echo "")
    
    if [[ -z "$INTEGRATION_TEST_FILES" ]]; then
        print_status $YELLOW "⚠ No integration test files found"
    else
        print_status $BLUE "Found integration tests: $(echo $INTEGRATION_TEST_FILES | wc -w) files"
        
        if timeout $TEST_TIMEOUT $PYTHON_CMD -m pytest $INTEGRATION_TEST_ARGS $INTEGRATION_TEST_FILES; then
            print_status $GREEN "✓ Integration tests passed"
        else
            INTEGRATION_TEST_EXIT_CODE=$?
            print_status $RED "✗ Integration tests failed (exit code: $INTEGRATION_TEST_EXIT_CODE)"
            OVERALL_EXIT_CODE=$INTEGRATION_TEST_EXIT_CODE
        fi
    fi
    echo ""
fi

# Run legacy tests if they exist
LEGACY_TEST_FILES=$(find "$PROJECT_ROOT" -maxdepth 1 -name "test_*.py" 2>/dev/null || echo "")
if [[ -n "$LEGACY_TEST_FILES" ]]; then
    print_status $BLUE "Running legacy tests..."
    for test_file in $LEGACY_TEST_FILES; do
        test_name=$(basename "$test_file")
        print_status $BLUE "Running $test_name..."
        
        if timeout $TEST_TIMEOUT $PYTHON_CMD "$test_file"; then
            print_status $GREEN "✓ $test_name passed"
        else
            TEST_EXIT_CODE=$?
            print_status $RED "✗ $test_name failed (exit code: $TEST_EXIT_CODE)"
            OVERALL_EXIT_CODE=$TEST_EXIT_CODE
        fi
    done
    echo ""
fi

# Generate coverage report
if [[ "$GENERATE_COVERAGE" == "true" && "$RUN_UNIT_TESTS" == "true" ]]; then
    print_status $BLUE "Generating coverage report..."
    
    if [[ -f ".coverage" ]]; then
        # Generate additional coverage formats
        $PYTHON_CMD -m coverage report --show-missing > "$COVERAGE_DIR/coverage.txt" 2>&1 || true
        
        # Calculate coverage percentage
        COVERAGE_PERCENT=$($PYTHON_CMD -m coverage report --format=total 2>/dev/null | tail -1 || echo "0")
        
        print_status $GREEN "✓ Coverage report generated"
        print_status $BLUE "Coverage: ${COVERAGE_PERCENT}%"
        
        if [[ -f "$COVERAGE_DIR/html/index.html" ]]; then
            print_status $BLUE "HTML coverage report: file://$COVERAGE_DIR/html/index.html"
        fi
    else
        print_status $YELLOW "⚠ No coverage data found"
    fi
    echo ""
fi

# Test summary
print_status $BLUE "=== Test Summary ==="

if [[ "$RUN_UNIT_TESTS" == "true" ]]; then
    if [[ $UNIT_TEST_EXIT_CODE -eq 0 ]]; then
        print_status $GREEN "✓ Unit Tests: PASSED"
    else
        print_status $RED "✗ Unit Tests: FAILED"
    fi
fi

if [[ "$RUN_INTEGRATION_TESTS" == "true" ]]; then
    if [[ $INTEGRATION_TEST_EXIT_CODE -eq 0 ]]; then
        print_status $GREEN "✓ Integration Tests: PASSED"
    else
        print_status $RED "✗ Integration Tests: FAILED"
    fi
fi

# Print report locations
if [[ "$GENERATE_REPORTS" == "true" ]]; then
    echo ""
    print_status $BLUE "=== Test Reports ==="
    if [[ -f "$REPORTS_DIR/test_report.html" ]]; then
        print_status $BLUE "Test Report: file://$REPORTS_DIR/test_report.html"
    fi
    if [[ -f "$REPORTS_DIR/integration_test_report.html" ]]; then
        print_status $BLUE "Integration Report: file://$REPORTS_DIR/integration_test_report.html"
    fi
fi

# Print final result
echo ""
if [[ $OVERALL_EXIT_CODE -eq 0 ]]; then
    print_status $GREEN "🎉 All tests passed!"
else
    print_status $RED "❌ Some tests failed"
    print_status $YELLOW "Check the test output above for details"
fi

echo ""
print_status $BLUE "Test run completed at $(date)"

exit $OVERALL_EXIT_CODE
