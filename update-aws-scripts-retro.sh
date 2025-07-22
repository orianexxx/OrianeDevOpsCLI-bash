#!/bin/bash

# =============================================================================
# AWS Scripts Retro Style Updater
# =============================================================================
# Automatically updates existing AWS operation scripts to use retro styling
# utilities for consistent user experience across all interactive elements.
# =============================================================================

set -euo pipefail

# Script directory and utilities
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AWS_SCRIPTS_DIR="${SCRIPT_DIR}/aws/scripts"
UTILS_DIR="${AWS_SCRIPTS_DIR}/utils"

# Source retro utilities
source "${UTILS_DIR}/retro-style.sh"
source "${UTILS_DIR}/retro-messages.sh"
source "${UTILS_DIR}/retro-prompts.sh"

# Configuration
UPDATE_MODE="preview"  # preview, apply, force
BACKUP_ENABLED="true"
SCRIPT_FILTER="*.sh"
EXCLUDE_PATTERNS=("*retro*" "*example*" "*test*")

usage() {
    retro_banner "AWS SCRIPTS RETRO UPDATER" "Modernize scripts with retro styling"
    
    cat << 'EOF'

Usage: ./update-aws-scripts-retro.sh [OPTIONS]

Updates existing AWS operation scripts to use retro styling utilities.
Ensures consistent user experience across all interactive elements.

Options:
    --mode MODE          Update mode: preview, apply, force [default: preview]
    --no-backup          Disable automatic backups before updates
    --filter PATTERN     Script filter pattern [default: *.sh]
    --exclude PATTERN    Patterns to exclude (can be repeated)
    --scripts-dir DIR    AWS scripts directory [default: ./aws/scripts]
    -f, --force          Force updates without confirmation
    -y, --yes            Auto-confirm all prompts
    -d, --debug          Enable debug output
    -h, --help           Show this help message

Update Modes:
    preview             Show what would be changed (dry run)
    apply               Apply changes with confirmation
    force               Apply all changes without confirmation

Examples:
    ./update-aws-scripts-retro.sh --mode preview
    ./update-aws-scripts-retro.sh --mode apply --no-backup
    ./update-aws-scripts-retro.sh --mode force --filter "deploy*.sh"

EOF
}

# Parse command line arguments
parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --mode)
                UPDATE_MODE="$2"
                shift 2
                ;;
            --no-backup)
                BACKUP_ENABLED="false"
                shift
                ;;
            --filter)
                SCRIPT_FILTER="$2"
                shift 2
                ;;
            --exclude)
                EXCLUDE_PATTERNS+=("$2")
                shift 2
                ;;
            --scripts-dir)
                AWS_SCRIPTS_DIR="$2"
                UTILS_DIR="${AWS_SCRIPTS_DIR}/utils"
                shift 2
                ;;
            -f|--force)
                UPDATE_MODE="force"
                shift
                ;;
            -y|--yes)
                export YES=true
                shift
                ;;
            -d|--debug)
                export DEBUG=true
                shift
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                retro_error "Unknown option: $1"
                usage
                exit 1
                ;;
        esac
    done
}

# Check if script should be excluded
should_exclude_script() {
    local script_path="$1"
    local script_name=$(basename "$script_path")
    
    for pattern in "${EXCLUDE_PATTERNS[@]}"; do
        case "$script_name" in
            $pattern)
                return 0
                ;;
        esac
    done
    return 1
}

# Find all AWS operation scripts
find_aws_scripts() {
    local scripts=()
    
    if [[ ! -d "$AWS_SCRIPTS_DIR" ]]; then
        return 1
    fi
    
    while IFS= read -r -d '' script; do
        if [[ -f "$script" && -r "$script" ]]; then
            if ! should_exclude_script "$script"; then
                # Check if it's actually a bash script
                if head -n 1 "$script" 2>/dev/null | grep -q "bash" 2>/dev/null; then
                    scripts+=("$script")
                elif [[ "${DEBUG:-false}" == "true" ]]; then
                    echo "DEBUG: Skipping non-bash script: $script" >&2
                fi
            elif [[ "${DEBUG:-false}" == "true" ]]; then
                echo "DEBUG: Excluded script: $script" >&2
            fi
        fi
    done < <(find "$AWS_SCRIPTS_DIR" -name "$SCRIPT_FILTER" -type f -print0 2>/dev/null || true)
    
    if [[ ${#scripts[@]} -gt 0 ]]; then
        printf '%s\n' "${scripts[@]}"
    fi
}

# Backup script if enabled
backup_script() {
    local script_path="$1"
    
    if [[ "$BACKUP_ENABLED" == "true" ]]; then
        local backup_path="${script_path}.bak.$(date +%Y%m%d_%H%M%S)"
        cp "$script_path" "$backup_path"
        retro_info "Backup created: $backup_path"
    fi
}

# Check if script needs retro styling updates
needs_retro_update() {
    local script_path="$1"
    local needs_update=false
    
    # Check for old-style echo statements that could be retro-ized
    if grep -q -E "(echo -e.*\\\033|printf.*\\\033)" "$script_path" 2>/dev/null; then
        needs_update=true
    fi
    
    # Check for basic confirmation prompts
    if grep -q -E "(read -.*[yY].*[nN]|read.*[Yy]es.*[Nn]o)" "$script_path" 2>/dev/null; then
        needs_update=true
    fi
    
    # Check for progress indicators
    if grep -q -E "(spinner|loading|progress|\.\.\.)" "$script_path" 2>/dev/null; then
        needs_update=true
    fi
    
    # Check if already using retro utilities
    if grep -q "retro_" "$script_path" 2>/dev/null; then
        needs_update=false
    fi
    
    # Check if sourcing retro utilities
    if grep -q "retro-.*\.sh" "$script_path" 2>/dev/null; then
        needs_update=false
    fi
    
    [[ "$needs_update" == "true" ]]
}

# Generate retro styling updates for a script
generate_updates() {
    local script_path="$1"
    local updates=()
    
    # Add retro utilities sourcing if not present
    if ! grep -q "retro-.*\.sh" "$script_path" 2>/dev/null && ! grep -q "common\.sh" "$script_path" 2>/dev/null; then
        updates+=("Add retro utilities sourcing")
    fi
    
    # Check for color codes that can be replaced
    if grep -q -E "\\\\033\[.*m" "$script_path" 2>/dev/null; then
        updates+=("Replace hardcoded color codes with retro colors")
    fi
    
    # Check for basic echo statements that can be enhanced
    if grep -q -E "echo.*\[.*\].*ERROR" "$script_path" 2>/dev/null; then
        updates+=("Replace error messages with retro_error_banner")
    fi
    
    if grep -q -E "echo.*\[.*\].*SUCCESS" "$script_path" 2>/dev/null; then
        updates+=("Replace success messages with retro_success_banner")
    fi
    
    if grep -q -E "echo.*\[.*\].*WARNING" "$script_path" 2>/dev/null; then
        updates+=("Replace warning messages with retro_warning_banner")
    fi
    
    # Check for confirmation prompts
    if grep -q -E "read.*[yY].*[nN]" "$script_path" 2>/dev/null; then
        updates+=("Replace confirmation prompts with retro_confirm")
    fi
    
    # Check for progress indicators
    if grep -q -E "(spinner|loading|\.\.\.)" "$script_path" 2>/dev/null; then
        updates+=("Replace progress indicators with retro progress utilities")
    fi
    
    printf '%s\n' "${updates[@]}"
}

# Apply retro styling updates to a script
apply_updates() {
    local script_path="$1"
    local temp_file=$(mktemp)
    
    retro_info "Applying updates to: $(basename "$script_path")"
    
    # Create updated version
    cp "$script_path" "$temp_file"
    
    # Add retro utilities sourcing if not present
    if ! grep -q -E "(retro-.*\.sh|common\.sh)" "$temp_file" 2>/dev/null; then
        # Find the line after shebang and set statements to insert sourcing
        local insert_line=$(grep -n -E "^(set -|#!/)" "$temp_file" | tail -1 | cut -d: -f1)
        if [[ -n "$insert_line" ]]; then
            ((insert_line++))
            sed -i "${insert_line}i\\
\\
# Source retro utilities\\
SCRIPT_DIR=\"\$(cd \"\$(dirname \"\${BASH_SOURCE[0]}\")\" && pwd)\"\\
UTILS_DIR=\"\$(cd \"\${SCRIPT_DIR}/utils\" && pwd)\"\\
source \"\${UTILS_DIR}/common.sh\"\\
" "$temp_file"
        fi
    fi
    
    # Replace common color codes with retro constants
    sed -i 's/\\033\[0;31m/${RETRO_AMBER}/g' "$temp_file"        # Red -> Amber (error)
    sed -i 's/\\033\[0;32m/${RETRO_GREEN_PHOSPHOR}/g' "$temp_file"  # Green -> Retro green
    sed -i 's/\\033\[1;33m/${RETRO_ORANGE}/g' "$temp_file"       # Yellow -> Orange (warning)
    sed -i 's/\\033\[0;34m/${RETRO_CYAN}/g' "$temp_file"         # Blue -> Cyan (info)
    sed -i 's/\\033\[0m/${RETRO_RESET}/g' "$temp_file"           # Reset color
    
    # Replace basic error messages
    sed -i 's/echo -e.*ERROR.*\${.*}/retro_error_banner "ERROR" "Check the logs for details"/g' "$temp_file"
    
    # Replace success messages  
    sed -i 's/echo -e.*SUCCESS.*\${.*}/retro_success_banner "SUCCESS" "Operation completed successfully"/g' "$temp_file"
    
    # Replace warning messages
    sed -i 's/echo -e.*WARNING.*\${.*}/retro_warning_banner "WARNING" "Please review the output"/g' "$temp_file"
    
    # Replace simple confirmation prompts (basic pattern)
    sed -i 's/read -p.*\[y\/N\].*/if retro_confirm "Continue?" "n"; then/g' "$temp_file"
    
    # Move temp file back to original
    mv "$temp_file" "$script_path"
    
    retro_success "Updates applied to: $(basename "$script_path")"
}

# Preview updates for a script
preview_updates() {
    local script_path="$1"
    local updates
    
    retro_info "Analyzing: ${RETRO_BOLD}$(basename "$script_path")${RETRO_RESET}"
    
    if needs_retro_update "$script_path"; then
        readarray -t updates < <(generate_updates "$script_path")
        
        if [[ ${#updates[@]} -gt 0 ]]; then
            for update in "${updates[@]}"; do
                printf "  ${RETRO_CYAN}•${RETRO_RESET} %s\n" "$update"
            done
            return 0
        else
            printf "  ${RETRO_DIM}No specific updates identified${RETRO_RESET}\n"
            return 1
        fi
    else
        printf "  ${RETRO_GREEN_PHOSPHOR}✓ Already using retro styling or no updates needed${RETRO_RESET}\n"
        return 1
    fi
}

# Process all found scripts
process_scripts() {
    local scripts=()
    local script_list
    script_list=$(find_aws_scripts)
    
    if [[ -n "$script_list" ]]; then
        readarray -t scripts <<< "$script_list"
    fi
    
    if [[ ${#scripts[@]} -eq 0 ]]; then
        retro_error_banner "No scripts found" "No AWS scripts found matching pattern: $SCRIPT_FILTER"
        return 1
    fi
    
    retro_info_banner "Found ${#scripts[@]} AWS scripts" "Analyzing scripts for retro styling opportunities"
    
    local updated_count=0
    local total_count=0
    
    for script in "${scripts[@]}"; do
        ((total_count++))
        
        case "$UPDATE_MODE" in
            "preview")
                if preview_updates "$script"; then
                    ((updated_count++))
                fi
                echo
                ;;
            "apply"|"force")
                if needs_retro_update "$script"; then
                    if [[ "$UPDATE_MODE" == "apply" ]]; then
                        if retro_confirm "Update $(basename "$script")?" "y" "simple"; then
                            backup_script "$script"
                            apply_updates "$script"
                            ((updated_count++))
                        fi
                    else
                        backup_script "$script"
                        apply_updates "$script"
                        ((updated_count++))
                    fi
                else
                    retro_info "Skipping $(basename "$script") - no updates needed"
                fi
                ;;
        esac
    done
    
    # Final summary
    if [[ "$UPDATE_MODE" == "preview" ]]; then
        retro_info_banner "Preview Summary" "$updated_count of $total_count scripts can be updated"
        retro_notice_box "Run with --mode apply to make changes, or --mode force to apply all updates automatically." "tip"
    else
        retro_success_banner "Update Complete" "$updated_count of $total_count scripts updated with retro styling"
    fi
}

# Main execution
main() {
    # Parse arguments
    parse_args "$@"
    
    # Validate update mode
    case "$UPDATE_MODE" in
        "preview"|"apply"|"force")
            # Valid modes
            ;;
        *)
            retro_error_banner "Invalid update mode: $UPDATE_MODE"
            usage
            exit 1
            ;;
    esac
    
    # Check if AWS scripts directory exists
    if [[ ! -d "$AWS_SCRIPTS_DIR" ]]; then
        retro_error_banner "AWS scripts directory not found: $AWS_SCRIPTS_DIR"
        exit 1
    fi
    
    # Check if utils directory exists
    if [[ ! -d "$UTILS_DIR" ]]; then
        retro_error_banner "Utils directory not found: $UTILS_DIR"
        exit 1
    fi
    
    # Show configuration
    retro_banner "AWS SCRIPTS RETRO UPDATER" "Configuration"
    echo "Update Mode: $UPDATE_MODE"
    echo "Backup Enabled: $BACKUP_ENABLED"
    echo "Script Filter: $SCRIPT_FILTER"
    echo "AWS Scripts Dir: $AWS_SCRIPTS_DIR"
    echo "Exclude Patterns: ${EXCLUDE_PATTERNS[*]}"
    echo
    
    # Process scripts
    process_scripts
}

# Run main function
main "$@"
