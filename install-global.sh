#!/bin/bash

# =============================================================================
# Install Oriane DevOps CLI Globally
# =============================================================================
# This script installs the Oriane DevOps CLI globally so it can be called
# from anywhere without the .sh extension.
# =============================================================================

set -euo pipefail

# Colors
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly RED='\033[0;31m'
readonly NC='\033[0m' # No Color

# Configuration
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly CLI_SOURCE="${SCRIPT_DIR}/oriane-devops-cli"
readonly INSTALL_DIR="/usr/local/bin"
readonly CLI_TARGET="${INSTALL_DIR}/oriane-devops-cli"

main() {
    echo -e "${GREEN}Installing Oriane DevOps CLI globally...${NC}"
    echo ""
    
    # Check if source file exists
    if [[ ! -f "$CLI_SOURCE" ]]; then
        echo -e "${RED}Error: Source CLI file not found at $CLI_SOURCE${NC}"
        echo "Please run this script from the OrianeDevOpsCLI-bash directory."
        exit 1
    fi
    
    # Check if we have write permissions to /usr/local/bin
    if [[ ! -w "$INSTALL_DIR" ]]; then
        echo -e "${YELLOW}Installing to $INSTALL_DIR requires sudo privileges...${NC}"
        
        # Copy with sudo
        sudo cp "$CLI_SOURCE" "$CLI_TARGET"
        sudo chmod +x "$CLI_TARGET"
        
        echo -e "${GREEN}✓ Successfully installed oriane-devops-cli to $CLI_TARGET${NC}"
    else
        # Copy without sudo
        cp "$CLI_SOURCE" "$CLI_TARGET"
        chmod +x "$CLI_TARGET"
        
        echo -e "${GREEN}✓ Successfully installed oriane-devops-cli to $CLI_TARGET${NC}"
    fi
    
    echo ""
    echo -e "${GREEN}Installation complete!${NC}"
    echo "You can now run: ${YELLOW}oriane-devops-cli${NC} from anywhere"
    echo ""
    echo "Examples:"
    echo "  oriane-devops-cli           # Interactive cloud selection"
    echo "  oriane-devops-cli aws       # Direct AWS CLI access"
    echo "  oriane-devops-cli --help    # Show help"
    echo ""
}

main "$@"
