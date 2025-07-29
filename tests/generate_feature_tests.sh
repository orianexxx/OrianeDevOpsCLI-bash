#!/usr/bin/env bash
# tests/new-tests/generate_feature_tests.sh
# -----------------------------------------------------------------------------
# Utility that (re-)generates wrapper test scripts for every entry found in
# tests/new-tests/features_list.txt so that CI systems that rely on the naming
# convention test_*.sh automatically pick them up.
# -----------------------------------------------------------------------------
set -euo pipefail

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FEATURES_FILE="${SELF_DIR}/features_list.txt"

if [[ ! -f "${FEATURES_FILE}" ]]; then
  echo "Missing ${FEATURES_FILE}" >&2
  exit 1
fi

sanitize() {
  local s="$1"
  # Replace non-alnum characters with underscore, collapse repeats, trim edges.
  echo "${s}" | tr -c 'A-Za-z0-9' '_' | sed -E 's/_+/_/g; s/^_//; s/_$//'
}

while IFS= read -r feature || [[ -n "${feature}" ]]; do
  # Skip blank lines
  [[ -z "${feature}" ]] && continue

  safe="$(sanitize "${feature}")"
  test_script="${SELF_DIR}/test_${safe}.sh"

{
    echo '#!/usr/bin/env bash'
    echo '# Auto-generated wrapper. Do NOT edit manually.'
    echo "# Original feature string: ${feature}"
    echo 'set -euo pipefail'
    echo ''
    echo 'SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"'
    echo ''
    echo '# shellcheck disable=SC1091'
    echo "source \"\${SCRIPT_DIR}/run_feature_test.sh\" \"${feature}\""
  } > "${test_script}"

  chmod +x "${test_script}"
done < "${FEATURES_FILE}"
