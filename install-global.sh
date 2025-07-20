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
readonly MAIN_CLI_SOURCE="${SCRIPT_DIR}/oriane-devops-cli"
readonly AWS_CLI_SOURCE="${SCRIPT_DIR}/aws/oriane-aws-cli"
readonly INSTALL_DIR="/usr/local/bin"
readonly MAIN_CLI_TARGET="${INSTALL_DIR}/oriane-devops-cli"
readonly AWS_CLI_TARGET="${INSTALL_DIR}/oriane-aws-cli"

main() {
    echo -e "${GREEN}Installing Oriane DevOps CLI globally...${NC}"
    echo ""
    
    # Check if source files exist
    if [[ ! -f "$MAIN_CLI_SOURCE" ]]; then
        echo -e "${RED}Error: Main CLI file not found at $MAIN_CLI_SOURCE${NC}"
        echo "Please run this script from the OrianeDevOpsCLI-bash directory."
        exit 1
    fi
    
    if [[ ! -f "$AWS_CLI_SOURCE" ]]; then
        echo -e "${RED}Error: AWS CLI file not found at $AWS_CLI_SOURCE${NC}"
        echo "Please run this script from the OrianeDevOpsCLI-bash directory."
        exit 1
    fi
    
    # Check if we have write permissions to /usr/local/bin
    if [[ ! -w "$INSTALL_DIR" ]]; then
        echo -e "${YELLOW}Installing to $INSTALL_DIR requires sudo privileges...${NC}"
        
        # Copy main CLI with sudo
        sudo cp "$MAIN_CLI_SOURCE" "$MAIN_CLI_TARGET"
        sudo chmod +x "$MAIN_CLI_TARGET"
        echo -e "${GREEN}✓ Successfully installed oriane-devops-cli to $MAIN_CLI_TARGET${NC}"
        
        # Copy AWS CLI with sudo
        sudo cp "$AWS_CLI_SOURCE" "$AWS_CLI_TARGET"
        sudo chmod +x "$AWS_CLI_TARGET"
        echo -e "${GREEN}✓ Successfully installed oriane-aws-cli to $AWS_CLI_TARGET${NC}"
    else
        # Copy main CLI without sudo
        cp "$MAIN_CLI_SOURCE" "$MAIN_CLI_TARGET"
        chmod +x "$MAIN_CLI_TARGET"
        echo -e "${GREEN}✓ Successfully installed oriane-devops-cli to $MAIN_CLI_TARGET${NC}"
        
        # Copy AWS CLI without sudo
        cp "$AWS_CLI_SOURCE" "$AWS_CLI_TARGET"
        chmod +x "$AWS_CLI_TARGET"
        echo -e "${GREEN}✓ Successfully installed oriane-aws-cli to $AWS_CLI_TARGET${NC}"
    fi
    
    echo ""
    echo -e "${GREEN}Installation complete!${NC}"
    echo "You can now run these commands from anywhere:"
    echo "  ${YELLOW}oriane-devops-cli${NC}       # Main CLI with cloud selection"
    echo "  ${YELLOW}oriane-aws-cli${NC}          # Direct AWS CLI access"
    echo ""
    echo "Examples:"
    echo "  oriane-devops-cli           # Interactive cloud selection"
    echo "  oriane-devops-cli aws       # Direct AWS CLI access"
    echo "  oriane-aws-cli              # Direct AWS operations"
    echo "  oriane-aws-cli build-image  # Build Docker image"
    echo "  oriane-devops-cli --help    # Show help"
    echo ""
}

main "$@"
