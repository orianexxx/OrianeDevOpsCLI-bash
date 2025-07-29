#!/usr/bin/env bash
set -euo pipefail

# Directory setup
ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export COMMANDS_DIR="$ROOT_DIR/src/commands"
export ROOT_DIR

# Load library files
source "$ROOT_DIR/src/lib/styles.sh"
source "$ROOT_DIR/src/lib/navigation.sh"

echo "Testing menu display..."
echo

# Test the choose_option function directly
result=$(choose_option "Option 1" "Option 2" "Option 3" "Exit")
echo
echo "You selected: $result"
