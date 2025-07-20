#!/bin/bash

# oriane-aws-cli Installation Script
# This script installs or uninstalls the oriane-aws-cli tool

set -euo pipefail

# Configuration
readonly INSTALL_DIR="/usr/local/bin/oriane-aws-cli-files"
readonly WRAPPER_SCRIPT="/usr/local/bin/oriane-aws-cli"
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SOURCE_SCRIPT="${SCRIPT_DIR}/oriane-aws-cli.sh"
readonly SOURCE_SCRIPTS_DIR="${SCRIPT_DIR}/scripts"

# Colors for output
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly NC='\033[0m' # No Color

# Functions
print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}" >&2
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_info() {
    echo "ℹ $1"
}

check_root_permissions() {
    if [[ $EUID -ne 0 ]]; then
        print_error "This script must be run as root or with sudo privileges"
        print_info "Please run: sudo $0 $*"
        exit 1
    fi
}

validate_source_files() {
    if [[ ! -f "$SOURCE_SCRIPT" ]]; then
        print_error "Source script not found: $SOURCE_SCRIPT"
        print_info "Please ensure you're running this script from the correct directory"
        exit 1
    fi

    if [[ ! -d "$SOURCE_SCRIPTS_DIR" ]]; then
        print_error "Source scripts directory not found: $SOURCE_SCRIPTS_DIR"
        print_info "Please ensure the scripts directory exists"
        exit 1
    fi
}

create_wrapper_script() {
    local wrapper_content="#!/bin/bash
# oriane-aws-cli wrapper script
exec \"${INSTALL_DIR}/oriane-aws-cli.sh\" \"\$@\"
"
    echo "$wrapper_content" > "$WRAPPER_SCRIPT"
    chmod 755 "$WRAPPER_SCRIPT"
    print_success "Created wrapper script at $WRAPPER_SCRIPT"
}

install_oriane_cli() {
    print_info "Starting oriane-aws-cli installation..."

    # Validate source files exist
    validate_source_files

    # Create installation directory
    print_info "Creating installation directory: $INSTALL_DIR"
    mkdir -p "$INSTALL_DIR"
    print_success "Created directory $INSTALL_DIR"

    # Copy main script
    print_info "Copying main script..."
    cp "$SOURCE_SCRIPT" "${INSTALL_DIR}/oriane-aws-cli.sh"
    chmod 755 "${INSTALL_DIR}/oriane-aws-cli.sh"
    print_success "Copied oriane-aws-cli.sh to $INSTALL_DIR"

    # Copy scripts directory
    print_info "Copying scripts directory..."
    cp -r "$SOURCE_SCRIPTS_DIR" "$INSTALL_DIR/"
    # Set permissions on all script files
    find "${INSTALL_DIR}/scripts" -type f -name "*.sh" -exec chmod 755 {} \;
    print_success "Copied scripts directory to $INSTALL_DIR"

    # Create wrapper script
    print_info "Creating wrapper script..."
    create_wrapper_script

    # Verify installation
    print_info "Verifying installation..."
    if command -v oriane-aws-cli >/dev/null 2>&1; then
        if oriane-aws-cli --help >/dev/null 2>&1; then
            print_success "Installation verification successful"
            print_success "oriane-aws-cli has been installed successfully!"
            print_info "You can now use 'oriane-aws-cli' command from anywhere"
        else
            print_error "Installation verification failed: --help command failed"
            exit 1
        fi
    else
        print_error "Installation verification failed: command not found in PATH"
        print_info "You may need to restart your shell or source your profile"
        exit 1
    fi
}

uninstall_oriane_cli() {
    print_info "Starting oriane-aws-cli uninstallation..."

    local removed_something=false

    # Remove wrapper script
    if [[ -f "$WRAPPER_SCRIPT" ]]; then
        print_info "Removing wrapper script..."
        rm -f "$WRAPPER_SCRIPT"
        print_success "Removed $WRAPPER_SCRIPT"
        removed_something=true
    fi

    # Remove installation directory
    if [[ -d "$INSTALL_DIR" ]]; then
        print_info "Removing installation directory..."
        rm -rf "$INSTALL_DIR"
        print_success "Removed $INSTALL_DIR"
        removed_something=true
    fi

    if [[ "$removed_something" == true ]]; then
        print_success "oriane-aws-cli has been uninstalled successfully!"
    else
        print_warning "oriane-aws-cli was not found - nothing to uninstall"
    fi
}

show_usage() {
    cat << EOF
Usage: $0 [OPTIONS]

OPTIONS:
    --uninstall    Uninstall oriane-aws-cli
    --help, -h     Show this help message

Without options, the script will install oriane-aws-cli.

EXAMPLES:
    sudo $0                 # Install oriane-aws-cli
    sudo $0 --uninstall     # Uninstall oriane-aws-cli
    $0 --help              # Show this help
EOF
}

# Main execution
main() {
    case "${1:-}" in
        --help|-h)
            show_usage
            exit 0
            ;;
        --uninstall)
            check_root_permissions "$@"
            uninstall_oriane_cli
            ;;
        "")
            check_root_permissions "$@"
            install_oriane_cli
            ;;
        *)
            print_error "Unknown option: $1"
            show_usage
            exit 1
            ;;
    esac
}

# Error handling
trap 'print_error "An error occurred. Installation/uninstallation failed."' ERR

# Run main function with all arguments
main "$@"
