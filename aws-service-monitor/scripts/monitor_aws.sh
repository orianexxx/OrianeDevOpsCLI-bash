#!/bin/bash

# Load environment variables from .env file
if [ -f "config/.env" ]; then
    set -a  # automatically export all variables
    source config/.env
    set +a  # stop automatically exporting
fi

# Infrastructure monitoring functions
function monitor_vpc() {
    echo "Monitoring VPC infrastructure..."
    python3 monitors/vpc/vpc_monitor.py "$@"
}

function monitor_route53() {
    echo "Monitoring Route53 hosted zones..."
    python3 monitors/route53/route53_monitor.py "$@"
}

function monitor_amplify() {
    echo "Monitoring Amplify applications..."
    python3 monitors/amplify/amplify_monitor.py "$@"
}

# All infrastructure monitoring
function monitor_infrastructure() {
    echo "Starting comprehensive infrastructure monitoring..."
    echo "===================================================="
    
    echo "1. Monitoring VPC infrastructure..."
    monitor_vpc "$@"
    
    echo "2. Monitoring Route53 DNS..."
    monitor_route53 "$@"
    
    echo "3. Monitoring Amplify applications..."
    monitor_amplify "$@"
    
    echo "Infrastructure monitoring complete."
}

# Example AWS monitor script (legacy)
function monitor_aws_services() {
    echo "Running infrastructure monitoring..."
    monitor_infrastructure "$@"
}

# Display help
function show_help() {
    echo "AWS Infrastructure Monitor"
    echo "Usage: $0 [COMMAND] [OPTIONS]"
    echo ""
    echo "Commands:"
    echo "  vpc                Monitor VPC infrastructure (VPCs, subnets, security groups)"
    echo "  route53            Monitor Route53 hosted zones and records"
    echo "  amplify            Monitor Amplify applications and branches"
    echo "  infrastructure     Monitor all infrastructure services"
    echo "  help               Show this help message"
    echo ""
    echo "Options:"
    echo "  --regions REGIONS  Specify AWS regions (space-separated)"
    echo "  --profile PROFILE  AWS profile to use"
    echo "  --help             Show detailed help for specific monitor"
    echo ""
    echo "Examples:"
    echo "  $0 vpc --regions us-east-1 us-west-2"
    echo "  $0 route53 --profile production"
    echo "  $0 amplify --no-branches"
    echo "  $0 infrastructure --regions us-east-1"
}

# Main function
main() {
    case "${1:-infrastructure}" in
        "vpc")
            shift
            monitor_vpc "$@"
            ;;
        "route53")
            shift
            monitor_route53 "$@"
            ;;
        "amplify")
            shift
            monitor_amplify "$@"
            ;;
        "infrastructure")
            shift
            monitor_infrastructure "$@"
            ;;
        "help" | "--help" | "-h")
            show_help
            ;;
        *)
            echo "Unknown command: $1"
            echo "Use 'help' to see available commands."
            exit 1
            ;;
    esac
}

main "$@"

