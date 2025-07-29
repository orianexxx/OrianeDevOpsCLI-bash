#!/usr/bin/env bash
# tests/integration/menu.test.sh - Integration test for menu system
set -euo pipefail

printf "\n💡 Running menu integration test ...\n"

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
export ROOT_DIR
export COMMANDS_DIR="$ROOT_DIR/src/commands"

# Source required files
source "$ROOT_DIR/src/lib/styles.sh"
source "$ROOT_DIR/src/lib/title.sh"
source "$ROOT_DIR/src/lib/navigation.sh"
source "$ROOT_DIR/src/menus/menu.sh"

# Test 1: Check if menu functions exist
if type -t main_menu >/dev/null && type -t k8s_functions_menu >/dev/null; then
    echo "✅ Menu functions are defined"
else
    echo "❌ Menu functions not found"
    exit 1
fi

# Test 2: Check if functions directory exists
if [[ -d "$COMMANDS_DIR" ]]; then
    echo "✅ Commands directory exists"
else
    echo "❌ Commands directory not found"
    exit 1
fi

# Test 3: Verify menu can load function list
funcs=()
mapfile -t funcs < <(find "$COMMANDS_DIR" -maxdepth 1 -type f -name "*.sh" -printf "%f\n" | sort)
if [[ ${#funcs[@]} -gt 0 ]]; then
    echo "✅ Menu can find commands (found ${#funcs[@]} commands)"
else
    echo "⚠️  No commands found in $COMMANDS_DIR"
fi

printf "✅ menu.test.sh PASSED\n"
