#!/bin/bash

# ================================================================
#                    RETRO THEME INSTALLER SCRIPT
# ================================================================
# Sets up retro theme as default configuration

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
RETRO_ENV="$PROJECT_ROOT/.env.retro"
MAIN_ENV="$PROJECT_ROOT/.env"

# Import retro styling if available
RETRO_STYLE_SCRIPT="$PROJECT_ROOT/aws/scripts/utils/retro-style.sh"
if [[ -f "$RETRO_STYLE_SCRIPT" ]]; then
    source "$RETRO_STYLE_SCRIPT"
fi

# Function to display installation header
show_install_header() {
    echo
    if command -v retro_banner &>/dev/null; then
        retro_banner "Retro Theme Installer" "Setting up retro theme as default"
    else
        echo "======================================"
        echo "      RETRO THEME INSTALLER"
        echo "  Setting up retro theme as default"
        echo "======================================"
        echo
    fi
}

# Function to check if files exist
check_prerequisites() {
    local errors=0
    
    if [[ ! -f "$RETRO_ENV" ]]; then
        echo "❌ Error: Retro environment file not found at: $RETRO_ENV"
        ((errors++))
    fi
    
    if [[ ! -f "$MAIN_ENV" ]]; then
        echo "❌ Error: Main environment file not found at: $MAIN_ENV"
        ((errors++))
    fi
    
    if [[ $errors -gt 0 ]]; then
        echo
        echo "Please ensure the retro theme files are properly installed."
        return 1
    fi
    
    return 0
}

# Function to backup current configuration
backup_config() {
    local backup_dir="$PROJECT_ROOT/backups"
    local timestamp=$(date +"%Y%m%d_%H%M%S")
    local backup_file="$backup_dir/.env.backup_$timestamp"
    
    mkdir -p "$backup_dir"
    
    if cp "$MAIN_ENV" "$backup_file"; then
        echo "✅ Configuration backed up to: $backup_file"
        return 0
    else
        echo "❌ Failed to backup configuration"
        return 1
    fi
}

# Function to install retro theme configuration
install_retro_theme() {
    echo "📦 Installing retro theme configuration..."
    
    # Load retro theme environment variables
    if ! source "$RETRO_ENV"; then
        echo "❌ Failed to load retro environment variables"
        return 1
    fi
    
    # Add RETRO_THEME to main .env if it doesn't exist
    if ! grep -q "^RETRO_THEME=" "$MAIN_ENV"; then
        echo "" >> "$MAIN_ENV"
        echo "# Retro Theme Configuration" >> "$MAIN_ENV"
        echo "RETRO_THEME=${RETRO_THEME:-green}" >> "$MAIN_ENV"
        echo "RETRO_ENABLED=true" >> "$MAIN_ENV"
    else
        # Update existing RETRO_THEME
        sed -i "s/^RETRO_THEME=.*/RETRO_THEME=${RETRO_THEME:-green}/" "$MAIN_ENV"
    fi
    
    # Ensure RETRO_ENABLED is set
    if ! grep -q "^RETRO_ENABLED=" "$MAIN_ENV"; then
        echo "RETRO_ENABLED=true" >> "$MAIN_ENV"
    else
        sed -i "s/^RETRO_ENABLED=.*/RETRO_ENABLED=true/" "$MAIN_ENV"
    fi
    
    echo "✅ Retro theme '${RETRO_THEME:-green}' installed successfully"
    return 0
}

# Function to verify installation
verify_installation() {
    echo "🔍 Verifying installation..."
    
    local theme_value=$(grep "^RETRO_THEME=" "$MAIN_ENV" | cut -d'=' -f2)
    local enabled_value=$(grep "^RETRO_ENABLED=" "$MAIN_ENV" | cut -d'=' -f2)
    
    if [[ -n "$theme_value" && "$enabled_value" == "true" ]]; then
        echo "✅ Installation verified successfully"
        echo "   Theme: $theme_value"
        echo "   Status: Enabled"
        return 0
    else
        echo "❌ Installation verification failed"
        return 1
    fi
}

# Main installation process
main() {
    show_install_header
    
    # Check prerequisites
    if ! check_prerequisites; then
        exit 1
    fi
    
    # Backup current configuration
    if ! backup_config; then
        echo "⚠️  Warning: Could not backup configuration, continuing anyway..."
    fi
    
    # Install retro theme
    if ! install_retro_theme; then
        echo "❌ Installation failed"
        exit 1
    fi
    
    # Verify installation
    if ! verify_installation; then
        echo "❌ Installation verification failed"
        exit 1
    fi
    
    echo
    if command -v retro_padded_text &>/dev/null; then
        retro_padded_text "Installation Complete" "★"
    else
        echo "★★★ Installation Complete ★★★"
    fi
    
    echo "Retro theme has been installed and enabled."
    echo "You can now enjoy the retro experience in your CLI!"
    echo
    echo "To test the installation, run:"
    echo "  ./scripts/retro/test-retro-menus.sh"
    echo "  ./scripts/retro/demo-retro-styles.sh"
    echo
}

# Run main function
main "$@"

