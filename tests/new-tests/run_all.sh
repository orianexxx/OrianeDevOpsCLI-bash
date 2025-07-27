#!/usr/bin/env bash
# Master test runner for new shell test suite
# Automatically discovers and executes test_*.sh scripts located in the same
# directory, writes per-test logs into the output/ sub-directory, and prints a
# summary of results.

set -euo pipefail

# Absolute path to the directory containing this script
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Directory where individual test logs will be written
OUTPUT_DIR="${SCRIPT_DIR}/output"
mkdir -p "${OUTPUT_DIR}"

# Counters for aggregated results
TOTAL=0
PASSED=0
FAILED=0

# Iterate over every test_*.sh in this directory (excluding this runner itself)
for TEST_SCRIPT in "${SCRIPT_DIR}"/test_*.sh; do
    # If nothing matched, the literal pattern will remain; skip in that case
    [[ -e "${TEST_SCRIPT}" ]] || continue

    # Skip the runner itself if it matches the pattern (defensive guard)
    if [[ "${TEST_SCRIPT}" == "${SCRIPT_DIR}/run_all.sh" ]]; then
        continue
    fi

    TEST_NAME="$(basename "${TEST_SCRIPT}")"
    LOG_FILE="${OUTPUT_DIR}/${TEST_NAME%.sh}.log"

    echo "Running ${TEST_NAME} ..."

    # Execute the test, capturing all output to its log file
    if bash "${TEST_SCRIPT}" > "${LOG_FILE}" 2>&1; then
        echo "✔ ${TEST_NAME} PASSED"
        ((PASSED++))
    else
        echo "✖ ${TEST_NAME} FAILED (see ${LOG_FILE})"
        ((FAILED++))
    fi

    ((TOTAL++))

done

# Print summary
echo "\n=============================="
echo "Test Summary"
echo "Total : ${TOTAL}"
echo "Passed: ${PASSED}"
echo "Failed: ${FAILED}"
echo "=============================="

# Exit with non-zero status if any test failed
if [[ ${FAILED} -ne 0 ]]; then
    exit 1
fi

exit 0

