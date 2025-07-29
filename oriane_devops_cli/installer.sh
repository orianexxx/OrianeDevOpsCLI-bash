#!/bin/bash

# =============================================================================
# Oriane DevOps CLI Global Installer
# =============================================================================
# Comprehensive installer for Oriane DevOps CLI with AWS monitoring support.
# Installs Python dependencies, sets up monitoring environment, and
# configures the CLI for global access.
# =============================================================================

set -euo pipefail

# Colors
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly RED='\033[0;31m'
readonly BLUE='\033[0;34m'
readonly CYAN='\033[0;36m'
readonly BOLD='\033[1m'
readonly NC='\033[0m' # No Color

# Configuration
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly MAIN_CLI_SOURCE="${SCRIPT_DIR}/oriane-devops-cli"
readonly AWS_CLI_SOURCE="${SCRIPT_DIR}/aws/oriane-aws-cli"
readonly INSTALL_DIR="/usr/local/bin"
readonly LIB_DIR="/usr/local/lib/oriane-devops-cli"
readonly MAIN_CLI_TARGET="${INSTALL_DIR}/oriane-devops-cli"
readonly AWS_CLI_TARGET="${INSTALL_DIR}/oriane-aws-cli"

# Show welcome banner
show_banner() {
    echo -e "${CYAN}${BOLD}"
    cat << 'EOF'
    ██████╗ ██████╗ ██╗ █████╗ ███╗   ██╗███████╗
   ██╔═══██╗██╔══██╗██║██╔══██╗████╗  ██║██╔════╝
   ██║   ██║██████╔╝██║███████║██╔██╗ ██║█████╗  
   ██║   ██║██╔══██╗██║██╔══██║██║╚██╗██║██╔══╝  
   ╚██████╔╝██║  ██║██║██║  ██║██║ ╚████║███████╗
    ╚═════╝ ╚═╝  ╚═╝╚═╝╚═╝  ╚═╝╚═╝  ╚═══╝╚══════╝
EOF
    echo -e "${NC}"
    echo -e "${BOLD}${GREEN}     Global installer for Oriane DevOps CLI${NC}"
    echo ""
}

# Check system requirements
check_requirements() {
    echo -e "${BLUE}Checking system requirements...${NC}"
    
    # Check if running on supported OS
    if [[ "$OSTYPE" != "linux-gnu"* ]] && [[ "$OSTYPE" != "darwin"* ]]; then
        echo -e "${RED}Error: This installer supports Linux and macOS only.${NC}"
        exit 1
    fi
    
    # Check for curl
    if ! command -v curl &> /dev/null; then
        echo -e "${YELLOW}Installing curl...${NC}"
        if [[ "$OSTYPE" == "linux-gnu"* ]]; then
            sudo apt-get update && sudo apt-get install -y curl
        elif [[ "$OSTYPE" == "darwin"* ]]; then
            echo -e "${RED}Please install curl manually using Homebrew: brew install curl${NC}"
            exit 1
        fi
    fi
    
    echo -e "${GREEN}✓ System requirements satisfied${NC}"
}

# Install Python if not available
install_python() {
    echo -e "${BLUE}Checking Python installation...${NC}"
    
    if command -v python3 &> /dev/null; then
        PYTHON_VERSION=$(python3 --version | cut -d' ' -f2 | cut -d'.' -f1,2)
        echo -e "${GREEN}✓ Python $PYTHON_VERSION found${NC}"
        
        # Check if version is 3.8 or higher
        if [[ "$(echo "$PYTHON_VERSION >= 3.8" | bc -l 2>/dev/null || echo "0")" == "1" ]] || python3 -c "import sys; exit(0 if sys.version_info >= (3, 8) else 1)" 2>/dev/null; then
            echo -e "${GREEN}✓ Python version is compatible${NC}"
        else
            echo -e "${YELLOW}Warning: Python 3.8+ recommended for optimal performance${NC}"
        fi
    else
        echo -e "${YELLOW}Python3 not found. Installing Python3...${NC}"
        
        if [[ "$OSTYPE" == "linux-gnu"* ]]; then
            # Detect Linux distribution
            if command -v apt-get &> /dev/null; then
                sudo apt-get update
                sudo apt-get install -y python3 python3-pip python3-venv
            elif command -v yum &> /dev/null; then
                sudo yum install -y python3 python3-pip
            elif command -v dnf &> /dev/null; then
                sudo dnf install -y python3 python3-pip
            else
                echo -e "${RED}Error: Unsupported Linux distribution. Please install Python3 manually.${NC}"
                exit 1
            fi
        elif [[ "$OSTYPE" == "darwin"* ]]; then
            if command -v brew &> /dev/null; then
                brew install python3
            else
                echo -e "${RED}Error: Homebrew not found. Please install Python3 manually.${NC}"
                exit 1
            fi
        fi
        
        echo -e "${GREEN}✓ Python3 installed successfully${NC}"
    fi
    
    # Check pip
    if ! command -v pip3 &> /dev/null; then
        echo -e "${YELLOW}Installing pip3...${NC}"
        python3 -m ensurepip --default-pip || curl https://bootstrap.pypa.io/get-pip.py | python3
        echo -e "${GREEN}✓ pip3 installed${NC}"
    else
        echo -e "${GREEN}✓ pip3 found${NC}"
    fi
}

# Install AWS CLI if not available
install_aws_cli() {
    echo -e "${BLUE}Checking AWS CLI installation...${NC}"
    
    if command -v aws &> /dev/null; then
        AWS_VERSION=$(aws --version 2>&1 | cut -d' ' -f1 | cut -d'/' -f2)
        echo -e "${GREEN}✓ AWS CLI $AWS_VERSION found${NC}"
    else
        echo -e "${YELLOW}AWS CLI not found. Installing AWS CLI v2...${NC}"
        
        if [[ "$OSTYPE" == "linux-gnu"* ]]; then
            curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
            unzip -q awscliv2.zip
            sudo ./aws/install
            rm -rf awscliv2.zip aws/
        elif [[ "$OSTYPE" == "darwin"* ]]; then
            curl "https://awscli.amazonaws.com/AWSCLIV2.pkg" -o "AWSCLIV2.pkg"
            sudo installer -pkg AWSCLIV2.pkg -target /
            rm AWSCLIV2.pkg
        fi
        
        echo -e "${GREEN}✓ AWS CLI installed successfully${NC}"
    fi
}

# Setup library directory and copy comprehensive project
setup_library() {
    echo -e "${BLUE}Setting up library directory...${NC}"
    
    # Create library directory
    if [[ ! -w "/usr/local/lib" ]]; then
        sudo mkdir -p "$LIB_DIR"
        sudo cp -r "$SCRIPT_DIR"/* "$LIB_DIR/"
        sudo chown -R $(whoami) "$LIB_DIR"
    else
        mkdir -p "$LIB_DIR"
        cp -r "$SCRIPT_DIR"/* "$LIB_DIR/"
    fi
    
    echo -e "${GREEN}✓ Project files copied to $LIB_DIR${NC}"
}

# Setup Kubernetes defaults from .env.k8s
setup_kubernetes_defaults() {
    echo -e "${BLUE}Setting up Kubernetes defaults...${NC}"
    
    local k8s_env_source="${SCRIPT_DIR}/.env.k8s"
    local k8s_env_target="${LIB_DIR}/.env.k8s"
    
    if [[ -f "${k8s_env_source}" ]]; then
        if [[ ! -w "${LIB_DIR}" ]]; then
            sudo cp "${k8s_env_source}" "${k8s_env_target}"
        else
            cp "${k8s_env_source}" "${k8s_env_target}"
        fi
        echo -e "${GREEN}✓ Kubernetes defaults copied to ${k8s_env_target}${NC}"
    else
        echo -e "${YELLOW}Warning: .env.k8s not found. Skipping Kubernetes default setup.${NC}"
    fi
}

# Setup Python monitoring environment
setup_python_monitoring() {
    echo -e "${BLUE}Setting up Python monitoring environment...${NC}"
    
    cd "$LIB_DIR"
    
    # Setup AWS service monitor
    if [[ -d "aws-service-monitor" ]]; then
        cd aws-service-monitor
        
        # Create virtual environment
        echo -e "${CYAN}Creating Python virtual environment...${NC}"
        python3 -m venv venv
        source venv/bin/activate
        
        # Install requirements
        echo -e "${CYAN}Installing Python dependencies...${NC}"
        pip install --upgrade pip
        pip install -r requirements.txt
        
        # Create .env if it doesn't exist
        if [[ ! -f ".env" ]]; then
            if [[ -f ".env.template" ]]; then
                cp .env.template .env
                echo -e "${YELLOW}✓ Created .env file from template${NC}"
                echo -e "${YELLOW}  Please configure your AWS credentials and settings in:${NC}"
                echo -e "  ${CYAN}$LIB_DIR/aws-service-monitor/.env${NC}"
            fi
        fi
        
        deactivate
        cd ..
        echo -e "${GREEN}✓ Python monitoring environment ready${NC}"
    fi
    
    # Setup monitoring scripts
    if [[ -d "aws/scripts/monitoring" ]]; then
        chmod +x aws/scripts/monitoring/*.sh
        echo -e "${GREEN}✓ Monitoring scripts configured${NC}"
    fi
}

# Install CLI executables
install_cli() {
    echo -e "${BLUE}Installing CLI executables...${NC}"
    
    # Check source files
    if [[ ! -f "$MAIN_CLI_SOURCE" ]]; then
        echo -e "${RED}Error: Main CLI file not found at $MAIN_CLI_SOURCE${NC}"
        exit 1
    fi
    
    if [[ ! -f "$AWS_CLI_SOURCE" ]]; then
        echo -e "${RED}Error: AWS CLI file not found at $AWS_CLI_SOURCE${NC}"
        exit 1
    fi
    
    # Install with appropriate permissions
    if [[ ! -w "$INSTALL_DIR" ]]; then
        echo -e "${YELLOW}Installing to $INSTALL_DIR requires sudo privileges...${NC}"
        
        # Create wrapper scripts that point to library versions
        echo "#!/bin/bash" | sudo tee "$MAIN_CLI_TARGET" > /dev/null
        echo "exec \"$LIB_DIR/oriane-devops-cli\" \"\$@\"" | sudo tee -a "$MAIN_CLI_TARGET" > /dev/null
        sudo chmod +x "$MAIN_CLI_TARGET"
        
        echo "#!/bin/bash" | sudo tee "$AWS_CLI_TARGET" > /dev/null
        echo "exec \"$LIB_DIR/aws/oriane-aws-cli\" \"\$@\"" | sudo tee -a "$AWS_CLI_TARGET" > /dev/null
        sudo chmod +x "$AWS_CLI_TARGET"
    else
        # Create wrapper scripts without sudo
        echo "#!/bin/bash" > "$MAIN_CLI_TARGET"
        echo "exec \"$LIB_DIR/oriane-devops-cli\" \"\$@\"" >> "$MAIN_CLI_TARGET"
        chmod +x "$MAIN_CLI_TARGET"
        
        echo "#!/bin/bash" > "$AWS_CLI_TARGET"
        echo "exec \"$LIB_DIR/aws/oriane-aws-cli\" \"\$@\"" >> "$AWS_CLI_TARGET"
        chmod +x "$AWS_CLI_TARGET"
    fi
    
    echo -e "${GREEN}✓ CLI executables installed${NC}"
}

# Show installation summary
show_summary() {
    echo ""
    echo -e "${BOLD}${GREEN}🎉 Installation Complete!${NC}"
    echo ""
    echo -e "${BOLD}Available Commands:${NC}"
    echo -e "  ${YELLOW}oriane-devops-cli${NC}       # Main CLI with cloud selection"
    echo -e "  ${YELLOW}oriane-aws-cli${NC}          # Direct AWS CLI access"
    echo ""
    echo -e "${BOLD}Key Features Installed:${NC}"
    echo -e "  ${GREEN}✓${NC} Docker & ECR operations"
    echo -e "  ${GREEN}✓${NC} EKS Kubernetes deployment"
    echo -e "  ${GREEN}✓${NC} App Runner serverless containers"
    echo -e "  ${GREEN}✓${NC} SSL Certificate & DNS management"
    echo -e "  ${GREEN}✓${NC} Advanced AWS monitoring with Python integration"
    echo -e "  ${GREEN}✓${NC} Comprehensive reporting and alerting"
    echo -e "  ${GREEN}✓${NC} Automated scheduling and CI/CD support"
    echo ""
    echo -e "${BOLD}Getting Started:${NC}"
    echo -e "  ${CYAN}oriane-devops-cli${NC}           # Interactive cloud selection"
    echo -e "  ${CYAN}oriane-devops-cli aws${NC}       # Direct AWS CLI access"
    echo -e "  ${CYAN}oriane-aws-cli${NC}              # Direct AWS operations"
    echo -e "  ${CYAN}oriane-aws-cli --help${NC}       # Show help"
    echo ""
    echo -e "${BOLD}Configuration:${NC}"
    echo -e "  ${YELLOW}AWS Monitor Config:${NC} ${CYAN}$LIB_DIR/aws-service-monitor/.env${NC}"
    echo -e "  ${YELLOW}Main Project Config:${NC} ${CYAN}$LIB_DIR/.env${NC}"
    echo -e "  ${YELLOW}Kubernetes Config:${NC} ${CYAN}$LIB_DIR/.env.k8s${NC}"
    echo ""
    echo -e "${BOLD}Documentation:${NC}"
    echo -e "  ${CYAN}$LIB_DIR/README.md${NC}"
    echo -e "  ${CYAN}$LIB_DIR/aws-service-monitor/README.md${NC}"
    echo ""
    echo -e "${GREEN}Ready to use! 🚀${NC}"
}

# Main installation function
main() {
    show_banner
    
    echo -e "${BLUE}Starting Oriane DevOps CLI installation...${NC}"
    echo ""
    
    check_requirements
    install_python
    install_aws_cli
setup_library
    setup_kubernetes_defaults
    setup_python_monitoring
    install_cli
    
    show_summary
}

main "$@"
