#!/usr/bin/env bash
# tests/unit/styles.test.sh - Unit test for styles and color functions
set -euo pipefail

printf "\n💡 Running styles test ...\n"

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)

# Source styles
source "$ROOT_DIR/src/lib/styles.sh"

# Test 1: Check if color variables are defined
colors=("reset" "bold" "cyan" "yellow" "green" "red" "blue" "magenta" "highlight")
all_defined=true

for color in "${colors[@]}"; do
    if [[ -z "${!color:-}" ]]; then
        echo "❌ Color variable '$color' not defined"
        all_defined=false
    fi
done

if $all_defined; then
    echo "✅ All color variables are defined"
else
    exit 1
fi

# Test 2: Check if print functions exist
print_functions=("print_bold" "print_cyan" "print_yellow" "print_green" "print_red" "print_blue" "print_magenta" "pause")
all_functions=true

for func in "${print_functions[@]}"; do
    if ! type -t "$func" >/dev/null; then
        echo "❌ Function '$func' not found"
        all_functions=false
    fi
done

if $all_functions; then
    echo "✅ All print functions are defined"
else
    exit 1
fi

# Test 3: Test print functions output (basic test)
output=$(print_cyan "test")
if [[ -n "$output" ]]; then
    echo "✅ Print functions produce output"
else
    echo "❌ Print functions not working"
    exit 1
fi

printf "✅ styles.test.sh PASSED\n"
