#!/bin/bash

# Oriane Global Installer
# Installs the Oriane DevOps CLI with both AWS and GCP components

set -euo pipefail

# Configuration
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly INSTALL_DIR="/usr/local/lib/oriane-devops-cli"
readonly WRAPPER_SCRIPT="/usr/local/bin/oriane-devops-cli"

# Create directories and copy files
install_components() {
    echo "Installing Oriane DevOps CLI..."
    
    # Create directory for all CLI files
    mkdir -p "$INSTALL_DIR"
    
    # Copy main CLI script
    cp "$SCRIPT_DIR/oriane-devops-cli.sh" "$INSTALL_DIR/"
    chmod +x "$INSTALL_DIR/oriane-devops-cli.sh"
    
    # Copy AWS CLI
    cp -r "$SCRIPT_DIR/aws" "$INSTALL_DIR/"
    chmod +x "$INSTALL_DIR/aws/oriane-aws-cli.sh"

    # Copy GCP placeholder (if existing, practical for future use)
    cp -r "$SCRIPT_DIR/gcp" "$INSTALL_DIR/" || true # Skip if doesn't exist
    
    # Create wrapper script to make CLI globally accessible
    echo -e "#!/bin/bash\n$INSTALL_DIR/oriane-devops-cli.sh \"$@\"" > "$WRAPPER_SCRIPT"
    chmod +x "$WRAPPER_SCRIPT"

    echo "Installation complete. Use 'oriane-devops-cli' to start the CLI."
}

uninstall_components() {
    echo "Uninstalling Oriane DevOps CLI..."
    
    # Remove main installation directory
    rm -rf "$INSTALL_DIR"
    
    # Remove wrapper script
    rm -f "$WRAPPER_SCRIPT"

    echo "Uninstallation complete."
}

case "${1:-}" in
    "--uninstall")
        uninstall_components
        ;;
    *)
        install_components
        ;;
esac

