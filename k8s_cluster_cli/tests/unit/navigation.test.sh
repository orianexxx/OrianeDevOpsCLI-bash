#!/usr/bin/env bash
# tests/unit/navigation.test.sh - Unit test for navigation functions
set -euo pipefail

printf "\n💡 Running navigation test ...\n"

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)

# Source required files
source "$ROOT_DIR/src/lib/styles.sh"
source "$ROOT_DIR/src/lib/title.sh"
source "$ROOT_DIR/src/lib/navigation.sh"

# Test 1: Check if choose_option function exists
if type -t choose_option >/dev/null; then
    echo "✅ choose_option function is defined"
else
    echo "❌ choose_option function not found"
    exit 1
fi

# Test 2: Check if navigation script sources properly
if [[ -n "${highlight:-}" ]] && [[ -n "${reset:-}" ]]; then
    echo "✅ Navigation styles are loaded"
else
    echo "❌ Navigation styles not loaded properly"
    exit 1
fi

printf "✅ navigation.test.sh PASSED\n"
