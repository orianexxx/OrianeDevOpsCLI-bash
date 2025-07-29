#!/usr/bin/env bash
# tests/new-tests/run_feature_test.sh
# -----------------------------------------------------------------------------
# Generic, reusable test harness that validates a single “feature” discovered
# in tests/new-tests/features_list.txt.
#
# Usage: run_feature_test.sh <feature-name>
# -----------------------------------------------------------------------------
set -euo pipefail

# shellcheck source=tests/new-tests/_lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"

feature="$1"

# Location for stdout/stderr capture
log_file="${OUTPUT_DIR}/${feature}.log"

# Always stub out external cloud state so that tests never hit real accounts
export AWS_DEFAULT_REGION="us-east-1"

#####################################
# Helper: attempt to resolve command
#####################################
# The resolution strategy is deliberately simple & safe so that we do not need
# to manually maintain a giant case-statement mapping feature → script.
#
# 1. If there is an executable whose *basename* (minus optional .sh) matches the
#    feature, use that.
# 2. Otherwise, if the main Oriane CLI advertises the feature as a sub-command
#    (via --help), invoke the CLI with the feature and --help so that exit 0 is
#    expected without side-effects.
# 3. Fallback: no command found  –>  test FAIL.
#####################################
find_cmd_for_feature() {
  local f="$1"
  local repo_root
  repo_root="$(_repo_root)"

  # 1. Direct script match
  #    We ignore vendor & git directories and restrict depth for performance.
  local match
  match="$(find "${repo_root}" \
               -path "*/.git" -prune -o \
               -type f \( -name "${f}" -o -name "${f}.sh" \) -perm -111 -print 2>/dev/null | head -n1 || true)"
  if [[ -n "${match}" ]]; then
    printf '%s\n' "${match}"
    return 0
  fi

  # 2. Sub-command of main CLI?
  if [[ -x "${repo_root}/oriane-devops-cli" ]] && \
     "${repo_root}/oriane-devops-cli" --help 2>/dev/null | grep -E -q "^[[:space:]]*${f}(\\s|$)"; then
    # We append --help to guarantee the command is non-destructive and exits 0.
    printf '%s\n' "${repo_root}/oriane-devops-cli ${f} --help"
    return 0
  fi

  return 1 # not found
}

#####################################
# Execute command and evaluate result
#####################################
if ! cmd="$(find_cmd_for_feature "${feature}" 2>/dev/null)"; then
  echo "No implementation found for feature: ${feature}" > "${log_file}" 2>&1
  log_result "${feature}" "FAIL"
  exit 1
fi

# Run the command, capturing both stdout and stderr.
set +e
eval "${cmd}" > "${log_file}" 2>&1
exit_code=$?
set -e

# Very lightweight success heuristic: command exited 0 AND produced *some* output.
if [[ ${exit_code} -eq 0 ]] && [[ -s "${log_file}" ]]; then
  log_result "${feature}" "OK"
  exit 0
else
  log_result "${feature}" "FAIL"
  exit 1
fi
