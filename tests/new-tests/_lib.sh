#!/usr/bin/env bash
# tests/new-tests/_lib.sh
# Common helper functions for the new Bash-based test harness.
# -----------------------------------------------------------------------------
# Conventions
#   • All paths are resolved to absolute paths to satisfy repository rules.
#   • If a top-level .env file exists it will be sourced (with `allexport`) so
#     that tests inherit configuration in a predictable way.
#   • Every individual test script should call `log_result` (directly or via
#     `assert_ok`) so that two artefacts are generated inside
#       <repo>/tests/new-tests/output/ ─────────────────────────────────────────
#       ${FEATURE}.log     – stdout / stderr captured by the test itself
#       ${FEATURE}.status  – string   "OK" | "FAIL" recorded at the end
# -----------------------------------------------------------------------------

set -euo pipefail

# Resolve a path to its absolute form.
# Usage: abs_path <path>
abs_path() {
  local _input="$1"
  if [[ "${_input}" == /* ]]; then
    # Already absolute
    printf '%s\n' "${_input}"
  elif command -v realpath >/dev/null 2>&1; then
    realpath "${_input}"
  else
    # POSIX-portable fallback using readlink -f (may fail on macOS < Big Sur)
    readlink -f "${_input}"
  fi
}

# Determine repository root. Prefer git when available, fallback to script path.
_repo_root() {
  if command -v git >/dev/null 2>&1 && git rev-parse --show-toplevel >/dev/null 2>&1; then
    git rev-parse --show-toplevel
  else
    # script is .../tests/new-tests/_lib.sh  -> go three levels up
    abs_path "$(dirname "${BASH_SOURCE[0]}")/../../.."
  fi
}

# Load .env from repository root if present and not already loaded.
_load_dotenv() {
  local root="$(_repo_root)"
  local dotenv="${root}/.env"
  if [[ -f "${dotenv}" ]]; then
    # Export all variables defined in .env
    set -o allexport
    # shellcheck disable=SC1090
    source "${dotenv}"
    set +o allexport
  fi
}

# Ensure dotenv variables are available to any script sourcing this lib.
_load_dotenv

# Directory where test artefacts are written.
OUTPUT_DIR="$(abs_path "$(dirname "${BASH_SOURCE[0]}")/output")"
mkdir -p "${OUTPUT_DIR}"

# -----------------------------------------------------------------------------
# Helpers
# -----------------------------------------------------------------------------

# log_result <feature> <status>
#   Writes <status> ("OK" or "FAIL") to OUTPUT_DIR/<feature>.status.
log_result() {
  local feature="$1"
  local status="$2"
  printf '%s\n' "${status}" > "${OUTPUT_DIR}/${feature}.status"
}

# assert_ok <exit_code> <feature> [<message>]
#   Records result and exits non-zero if assertion fails.
assert_ok() {
  local exit_code="$1"
  local feature="$2"
  shift 2
  local message="${*:-}"

  if [[ "${exit_code}" -eq 0 ]]; then
    log_result "${feature}" "OK"
  else
    {
      printf 'Assertion failed (%s): %s\n' "${feature}" "${message}"
    } >&2
    log_result "${feature}" "FAIL"
    exit "${exit_code}"
  fi
}

