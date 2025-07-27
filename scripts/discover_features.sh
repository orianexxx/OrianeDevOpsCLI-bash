#!/usr/bin/env bash
# discover_features.sh - Generate a deduplicated feature list for Oriane DevOps CLI
#
# 1. Scans README.md (specific lines) for bullet-points & headings that describe features.
# 2. Calls the main Oriane CLI and every detected sub-CLI with --help to scrape advertised
#    commands.
# 3. Searches core script directories for bash scripts whose filenames match feature names.
# 4. Outputs the combined, deduplicated list to tests/new-tests/features_list.txt
#
# This helper can be re-run at any time to refresh the feature catalogue used by tests.
set -euo pipefail

ROOT_DIR=$(dirname "$(realpath "$0")")/..
cd "$ROOT_DIR"

OUTPUT_FILE="tests/new-tests/features_list.txt"
mkdir -p "$(dirname "$OUTPUT_FILE")"

tmpfile=$(mktemp)
trap 'rm -f "$tmpfile"' EXIT

#######################################
# 1. Extract feature names from README #
#######################################
if [[ -f README.md ]]; then
    sed -n '7,46p;207,292p' README.md \
      | grep -E '^(#|##|###|-|\*)' \
      | sed -E 's/^[-#*[:space:]]+//' \
      | sed -E 's/:.*$//' \
      | sed -E 's/\s+$//' \
      >> "$tmpfile"
fi

###################################
# 2. Capture commands from --help #
###################################
# Detect main CLI entry point (fallback logic)
if [[ -x ./oriane.sh ]]; then
    MAIN_CLI="./oriane.sh"
elif [[ -x ./oriane-devops-cli ]]; then
    MAIN_CLI="./oriane-devops-cli"
else
    MAIN_CLI=$(find . -maxdepth 2 -type f -perm -111 -name "*oriane*-cli" | head -n1 || true)
fi

collect_help_commands() {
    local cli=$1
    "$cli" --help 2>/dev/null | \
        grep -Eo '^[[:space:]]*[a-zA-Z0-9_-]+' | \
        awk '{$1=$1};1'                     # trim
}

if [[ -n "${MAIN_CLI:-}" ]]; then
    collect_help_commands "$MAIN_CLI" >> "$tmpfile"

    # Gather additional sub-CLI binaries advertised inside repo (exec bit set)
    mapfile -t SUB_CLIS < <(find . -type f -perm -111 -name "*oriane*-cli*" ! -path "*/.git/*")
    for sub in "${SUB_CLIS[@]}"; do
        # Skip main cli if already processed
        [[ "$sub" == "$MAIN_CLI" ]] && continue
        collect_help_commands "$sub" >> "$tmpfile" || true
    done
fi

############################################################
# 3. List bash scripts whose names resemble discovered keys #
############################################################
# Create a pattern list from the current tmpfile contents
mapfile -t FEATURES < <(sort -u "$tmpfile")

for dir in bin scripts ci; do
    [[ -d $dir ]] || continue
    find "$dir" -type f -name "*.sh" | while read -r f; do
        base=$(basename "$f" .sh)
        for feat in "${FEATURES[@]}"; do
            if [[ "$base" == *"$feat"* ]]; then
                echo "$base" >> "$tmpfile"
            fi
        done
    done
done

############################
# 4. Write deduplicated list
############################
sort -u "$tmpfile" | grep -v '^$' > "$OUTPUT_FILE"

echo "Generated $(wc -l < "$OUTPUT_FILE") features in $OUTPUT_FILE"

