#!/usr/bin/env bash
# test.sh - Test runner for Oriane K8s CLI with support for test categories
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
TEST_DIR="$ROOT_DIR/tests"
LOG_DIR="$ROOT_DIR/logs"
mkdir -p "$LOG_DIR"

# Parse arguments
CATEGORY="${1:-all}"
VALID_CATEGORIES=("all" "unit" "integration" "e2e")

# Validate category
if [[ ! " ${VALID_CATEGORIES[@]} " =~ " ${CATEGORY} " ]]; then
    echo "❌ Invalid category: $CATEGORY"
    echo "Valid categories: ${VALID_CATEGORIES[*]}"
    exit 1
fi

# Header
echo -e "\n🧪 Running Oriane K8s CLI test suite...\n"
if [[ "$CATEGORY" != "all" ]]; then
    echo -e "📁 Category: $CATEGORY\n"
fi

# Function to run tests in a directory
run_tests_in_dir() {
    local dir="$1"
    local category_name="$2"
    local test_count=0
    local failed_count=0
    
    if [[ ! -d "$dir" ]]; then
        return 0
    fi
    
    # Find test files
    local test_files=()
    while IFS= read -r -d '' file; do
        test_files+=("$file")
    done < <(find "$dir" -maxdepth 1 -type f -name "*.test.sh" -print0 | sort -z)
    
    if [[ ${#test_files[@]} -eq 0 ]]; then
        echo "  No tests found in $category_name"
        return 0
    fi
    
    echo "🏃 Running $category_name tests..."
    echo "─────────────────────────────"
    
    for test_file in "${test_files[@]}"; do
        ((test_count++))
        local name=$(basename "$test_file")
        local log="$LOG_DIR/${category_name}_${name%.sh}.log"
        printf '  ▶️  %-40s' "$name"
        
        if bash "$test_file" >"$log" 2>&1; then
            echo "✅ PASSED"
        else
            echo "❌ FAILED (see $log)"
            ((failed_count++))
        fi
    done
    
    echo
    return $failed_count
}

# Run tests based on category
total_status=0

if [[ "$CATEGORY" == "all" ]] || [[ "$CATEGORY" == "unit" ]]; then
    run_tests_in_dir "$TEST_DIR/unit" "unit" || ((total_status+=$?))
fi

if [[ "$CATEGORY" == "all" ]] || [[ "$CATEGORY" == "integration" ]]; then
    run_tests_in_dir "$TEST_DIR/integration" "integration" || ((total_status+=$?))
fi

if [[ "$CATEGORY" == "all" ]] || [[ "$CATEGORY" == "e2e" ]]; then
    run_tests_in_dir "$TEST_DIR/e2e" "e2e" || ((total_status+=$?))
fi

# Summary
echo "─────────────────────────────"
if [[ $total_status -eq 0 ]]; then
    echo "🎉 All tests passed!"
else
    echo "⚠️  $total_status test(s) failed. Review logs in $LOG_DIR"
fi

exit $total_status
