#!/bin/bash

# ================================================================
#                    RETRO THEME ROLLBACK SCRIPT
# ================================================================
# Reverts to original styling if needed

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
MAIN_ENV="$PROJECT_ROOT/.env"
BACKUP_DIR="$PROJECT_ROOT/backups"

# Import retro styling if available for nice output
RETRO_STYLE_SCRIPT="$PROJECT_ROOT/aws/scripts/utils/retro-style.sh"
if [[ -f "$RETRO_STYLE_SCRIPT" ]]; then
    source "$RETRO_STYLE_SCRIPT"
fi

# Function to display rollback header
show_rollback_header() {
    echo
    if command -v retro_banner &>/dev/null; then
        retro_banner "Retro Theme Rollback" "Reverting to original styling"
    else
        echo "======================================"
        echo "      RETRO THEME ROLLBACK"
        echo "  Reverting to original styling"
        echo "======================================"
        echo
    fi
}

# Function to list available backups
list_backups() {
    if [[ ! -d "$BACKUP_DIR" ]]; then
        echo "❌ No backup directory found at: $BACKUP_DIR"
        return 1
    fi
    
    local backups=("$BACKUP_DIR"/.env.backup_*)
    
    if [[ ! -e "${backups[0]}" ]]; then
        echo "ℹ️  No configuration backups found"
        return 1
    fi
    
    echo "📁 Available configuration backups:"
    local i=1
    for backup in "${backups[@]}"; do
        if [[ -f "$backup" ]]; then
            local basename=$(basename "$backup")
            local timestamp=${basename#.env.backup_}
            local date_formatted=$(date -d "${timestamp:0:8} ${timestamp:9:2}:${timestamp:11:2}:${timestamp:13:2}" "+%Y-%m-%d %H:%M:%S" 2>/dev/null || echo "$timestamp")
            echo "  $i. $basename (Created: $date_formatted)"
            ((i++))
        fi
    done
    
    return 0
}

# Function to restore from backup
restore_from_backup() {
    local backup_choice="$1"
    
    if ! list_backups; then
        return 1
    fi
    
    local backups=("$BACKUP_DIR"/.env.backup_*)
    local backup_count=${#backups[@]}
    
    if [[ -z "$backup_choice" ]]; then
        echo
        echo -n "Enter backup number to restore (1-$backup_count, or 0 to cancel): "
        read -r backup_choice
    fi
    
    if [[ "$backup_choice" == "0" ]]; then
        echo "Backup restore cancelled."
        return 1
    fi
    
    if [[ "$backup_choice" -ge 1 && "$backup_choice" -le "$backup_count" ]]; then
        local selected_backup="${backups[$((backup_choice-1))]}"
        
        echo "🔄 Restoring from backup: $(basename "$selected_backup")"
        
        if cp "$selected_backup" "$MAIN_ENV"; then
            echo "✅ Configuration restored successfully from backup"
            return 0
        else
            echo "❌ Failed to restore from backup"
            return 1
        fi
    else
        echo "❌ Invalid backup selection: $backup_choice"
        return 1
    fi
}

# Function to perform simple rollback
perform_simple_rollback() {
    echo "🔄 Performing simple theme rollback..."
    
    # Disable retro theme
    if grep -q "^RETRO_ENABLED=" "$MAIN_ENV"; then
        sed -i 's/^RETRO_ENABLED=.*/RETRO_ENABLED=false/' "$MAIN_ENV"
        echo "✅ Retro theme disabled"
    fi
    
    # Set theme to default
    if grep -q "^RETRO_THEME=" "$MAIN_ENV"; then
        sed -i 's/^RETRO_THEME=.*/RETRO_THEME=default/' "$MAIN_ENV"
        echo "✅ Theme set to default"
    fi
    
    return 0
}

# Function to remove all retro configuration
perform_complete_rollback() {
    echo "🧹 Performing complete rollback (removing all retro configuration)..."
    
    # Remove retro-related lines from .env
    sed -i '/^# Retro Theme Configuration/d' "$MAIN_ENV"
    sed -i '/^RETRO_THEME=/d' "$MAIN_ENV"
    sed -i '/^RETRO_ENABLED=/d' "$MAIN_ENV"
    
    echo "✅ All retro configuration removed from .env"
    return 0
}

# Function to verify rollback
verify_rollback() {
    echo "🔍 Verifying rollback..."
    
    local retro_enabled=$(grep "^RETRO_ENABLED=" "$MAIN_ENV" | cut -d'=' -f2)
    local retro_theme=$(grep "^RETRO_THEME=" "$MAIN_ENV" | cut -d'=' -f2)
    
    if [[ "$retro_enabled" == "false" || -z "$retro_enabled" ]]; then
        echo "✅ Retro theme is disabled"
    else
        echo "⚠️  Retro theme is still enabled"
    fi
    
    if [[ "$retro_theme" == "default" || -z "$retro_theme" ]]; then
        echo "✅ Theme set to default"
    else
        echo "⚠️  Theme is still set to: $retro_theme"
    fi
}

# Function to show rollback options
show_rollback_options() {
    echo "Choose rollback option:"
    echo "1. Simple rollback (disable retro theme)"
    echo "2. Complete rollback (remove all retro configuration)"
    echo "3. Restore from backup"
    echo "4. Cancel"
    echo
    echo -n "Enter your choice (1-4): "
}

# Function to show usage
show_usage() {
    echo "Usage: $0 [options]"
    echo
    echo "Options:"
    echo "  --simple          Perform simple rollback (disable retro theme)"
    echo "  --complete        Perform complete rollback (remove all retro config)"
    echo "  --backup [num]    Restore from backup (optionally specify backup number)"
    echo "  --interactive     Show interactive rollback menu (default)"
    echo "  --help           Show this help message"
    echo
}

# Main rollback function
main() {
    local mode="interactive"
    local backup_choice=""
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --simple|-s)
                mode="simple"
                shift
                ;;
            --complete|-c)
                mode="complete"
                shift
                ;;
            --backup|-b)
                mode="backup"
                if [[ -n "$2" && "$2" =~ ^[0-9]+$ ]]; then
                    backup_choice="$2"
                    shift 2
                else
                    shift
                fi
                ;;
            --interactive|-i)
                mode="interactive"
                shift
                ;;
            --help|-h)
                show_usage
                exit 0
                ;;
            *)
                echo "Unknown option: $1"
                show_usage
                exit 1
                ;;
        esac
    done
    
    show_rollback_header
    
    # Check if main .env file exists
    if [[ ! -f "$MAIN_ENV" ]]; then
        echo "❌ Main environment file not found at: $MAIN_ENV"
        exit 1
    fi
    
    # Execute rollback based on mode
    case "$mode" in
        "simple")
            if perform_simple_rollback; then
                verify_rollback
                echo
                if command -v retro_padded_text &>/dev/null; then
                    retro_padded_text "Simple Rollback Complete" "✓"
                else
                    echo "✓✓✓ Simple Rollback Complete ✓✓✓"
                fi
            else
                echo "❌ Simple rollback failed"
                exit 1
            fi
            ;;
        "complete")
            if perform_complete_rollback; then
                echo
                echo "✓✓✓ Complete Rollback Successful ✓✓✓"
                echo "All retro configuration has been removed."
            else
                echo "❌ Complete rollback failed"
                exit 1
            fi
            ;;
        "backup")
            if restore_from_backup "$backup_choice"; then
                verify_rollback
                echo
                echo "✓✓✓ Backup Restore Complete ✓✓✓"
            else
                echo "❌ Backup restore failed"
                exit 1
            fi
            ;;
        "interactive")
            while true; do
                echo
                show_rollback_options
                read -r choice
                
                case "$choice" in
                    1)
                        if perform_simple_rollback; then
                            verify_rollback
                            echo
                            if command -v retro_padded_text &>/dev/null; then
                                retro_padded_text "Simple Rollback Complete" "✓"
                            else
                                echo "✓✓✓ Simple Rollback Complete ✓✓✓"
                            fi
                            break
                        else
                            echo "❌ Simple rollback failed"
                            exit 1
                        fi
                        ;;
                    2)
                        echo
                        echo "⚠️  This will completely remove all retro configuration."
                        echo -n "Are you sure? (y/N): "
                        read -r confirm
                        if [[ "$confirm" =~ ^[Yy]$ ]]; then
                            if perform_complete_rollback; then
                                echo
                                echo "✓✓✓ Complete Rollback Successful ✓✓✓"
                                break
                            else
                                echo "❌ Complete rollback failed"
                                exit 1
                            fi
                        else
                            echo "Complete rollback cancelled."
                        fi
                        ;;
                    3)
                        if restore_from_backup; then
                            verify_rollback
                            echo
                            echo "✓✓✓ Backup Restore Complete ✓✓✓"
                            break
                        else
                            echo "Backup restore failed or cancelled."
                        fi
                        ;;
                    4)
                        echo "Rollback cancelled."
                        exit 0
                        ;;
                    *)
                        echo "Invalid choice. Please enter 1-4."
                        ;;
                esac
            done
            ;;
    esac
    
    echo
    echo "Rollback complete! The retro theme has been reverted."
    echo "You can re-enable it anytime by running: ./scripts/retro/install-retro-theme.sh"
}

# Run main function with all arguments
main "$@"
