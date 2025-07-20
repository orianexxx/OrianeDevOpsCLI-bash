#!/bin/bash

# =============================================================================
# Oriane DevOps CLI - Main Program
# =============================================================================
# Multi-cloud DevOps CLI with interactive cloud provider selection.
# Provides unified interface for AWS and GCP operations.
#
# Usage:
#   ./oriane-devops-cli.sh           # Interactive cloud selection
#   ./oriane-devops-cli.sh aws       # Direct AWS CLI
#   ./oriane-devops-cli.sh gcp       # Direct GCP CLI (Coming Soon)
# =============================================================================

set -euo pipefail

# Configuration
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly AWS_CLI_PATH="${SCRIPT_DIR}/aws/oriane-aws-cli"
readonly GCP_CLI_PATH="${SCRIPT_DIR}/gcp/oriane-gcp-cli.sh"

# Colors
readonly CYAN='\033[0;36m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly RED='\033[0;31m'
readonly BOLD='\033[1m'
readonly NC='\033[0m' # No Color

# ASCII Art
show_welcome() {
    echo -e "${CYAN}"
    cat << 'EOF'
    ██████╗ ██████╗ ██╗ █████╗ ███╗   ██╗███████╗
   ██╔═══██╗██╔══██╗██║██╔══██╗████╗  ██║██╔════╝
   ██║   ██║██████╔╝██║███████║██╔██╗ ██║█████╗  
   ██║   ██║██╔══██╗██║██╔══██║██║╚██╗██║██╔══╝  
   ╚██████╔╝██║  ██║██║██║  ██║██║ ╚████║███████╗
    ╚═════╝ ╚═╝  ╚═╝╚═╝╚═╝  ╚═╝╚═╝  ╚═══╝╚══════╝
                                                  
   ██████╗ ███████╗██╗   ██╗ ██████╗ ██████╗ ███████╗
   ██╔══██╗██╔════╝██║   ██║██╔═══██╗██╔══██╗██╔════╝
   ██║  ██║█████╗  ██║   ██║██║   ██║██████╔╝███████╗
   ██║  ██║██╔══╝  ╚██╗ ██╔╝██║   ██║██╔═══╝ ╚════██║
   ██████╔╝███████╗ ╚████╔╝ ╚██████╔╝██║     ███████║
   ╚═════╝ ╚══════╝  ╚═══╝   ╚═════╝ ╚═╝     ╚══════╝
EOF
    echo -e "${NC}"
    echo -e "${BOLD}${GREEN}    Production-grade DevOps CLI for Multi-Cloud Operations${NC}"
    echo -e "${YELLOW}                    by Alex Colls${NC}"
    echo ""
}

# Usage information
show_usage() {
    echo "Usage: $(basename "$0") [CLOUD] [OPTIONS]"
    echo ""
    echo "Multi-cloud DevOps CLI with interactive cloud provider selection."
    echo ""
    echo "Commands:"
    echo "  aws        Launch AWS operations CLI"
    echo "  gcp        Launch GCP operations CLI (Coming Soon)"
    echo "  --help     Show this help message"
    echo ""
    echo "Examples:"
    echo "  $(basename "$0")           # Interactive cloud selection menu"
    echo "  $(basename "$0") aws       # Direct AWS CLI access"
    echo "  $(basename "$0") gcp       # Direct GCP CLI access"
    echo ""
}

# Interactive cloud selection menu
show_cloud_menu() {
    show_welcome
    
    echo -e "${BOLD}Select your cloud provider:${NC}"
    echo ""
    echo -e "  ${GREEN}1)${NC} ${BOLD}AWS${NC} - Amazon Web Services"
    echo "     • Docker & ECR operations"
    echo "     • EKS Kubernetes deployment"
    echo "     • App Runner serverless containers"
    echo "     • Kubernetes config generation"
    echo ""
    echo -e "  ${YELLOW}2)${NC} ${BOLD}GCP${NC} - Google Cloud Platform ${RED}(Coming Soon)${NC}"
    echo "     • AI model training workflows"
    echo "     • Vertex AI integration"
    echo "     • GKE ML workload orchestration"
    echo "     • Cloud Run deployments"
    echo ""
    echo -e "  ${RED}0)${NC} Exit"
    echo ""
    echo -n "Select an option [0-2]: "
}

# Handle cloud selection
handle_cloud_selection() {
    local choice="$1"
    
    case "$choice" in
        1|aws)
            if [[ -f "$AWS_CLI_PATH" ]]; then
                echo -e "${GREEN}Launching AWS CLI...${NC}"
                echo ""
                shift 2>/dev/null || true
                bash "$AWS_CLI_PATH" "$@"
            else
                echo -e "${RED}Error: AWS CLI not found at $AWS_CLI_PATH${NC}"
                exit 1
            fi
            ;;
        2|gcp)
            echo -e "${YELLOW}GCP CLI is coming soon!${NC}"
            echo "This feature is currently in development and will include:"
            echo "• AI model training workflows for Oriane AI models"
            echo "• Vertex AI pipeline automation"
            echo "• Advanced ML workload orchestration on GKE"
            echo ""
            if [[ -f "$GCP_CLI_PATH" ]]; then
                bash "$GCP_CLI_PATH" "$@"
            else
                echo "Stay tuned for updates!"
            fi
            ;;
        0)
            echo -e "${GREEN}Thanks for using Oriane DevOps CLI!${NC}"
            exit 0
            ;;
        *)
            echo -e "${RED}Invalid selection: $choice${NC}"
            echo "Please choose 0, 1, or 2."
            exit 1
            ;;
    esac
}

# Main function
main() {
    # Handle direct cloud selection
    if [[ $# -gt 0 ]]; then
        case "$1" in
            aws)
                handle_cloud_selection "aws" "$@"
                ;;
            gcp)
                handle_cloud_selection "gcp" "$@"
                ;;
            --help|-h)
                show_usage
                exit 0
                ;;
            *)
                echo -e "${RED}Unknown command: $1${NC}"
                echo ""
                show_usage
                exit 1
                ;;
        esac
    else
        # Interactive mode
        show_cloud_menu
        local choice
        read -r choice
        handle_cloud_selection "$choice"
    fi
}

# Run main function with all arguments
main "$@"

