#!/usr/bin/env bash
# test.sh - Simple test runner executing all tests in tests/ directory.
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
TEST_DIR="$ROOT_DIR/tests"
LOG_DIR="$ROOT_DIR/logs"
mkdir -p "$LOG_DIR"

echo -e "\n🧪 Running Oriane K8s CLI test suite...\n"

status=0
for test_file in "$TEST_DIR"/*.test.sh; do
  [[ -e "$test_file" ]] || { echo "No test files found."; break; }
  name=$(basename "$test_file")
  log="$LOG_DIR/${name%.sh}.log"
  printf '▶️  %s\n' "$name"
  if bash "$test_file" >"$log" 2>&1; then
    echo "✅ $name PASSED"
  else
    echo "❌ $name FAILED (see $log)"; status=1
  fi
  echo
done

[[ $status -eq 0 ]] && echo "🎉 All tests passed!" || echo "⚠️  Some tests failed. Review logs.";
exit $status
