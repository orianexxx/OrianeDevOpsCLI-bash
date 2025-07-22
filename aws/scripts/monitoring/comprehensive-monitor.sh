#!/bin/bash
#
# Comprehensive AWS Monitoring Menu Script
# Provides a unified interface for AWS service monitoring, reporting, scheduling, and alerting
#
# Features:
# - Menu-driven interface for AWS services selection
# - Multiple report generation formats (HTML, CSV, JSON)
# - Scheduled monitoring setup and management
# - Alerting configuration and notifications
# - Historical analysis and trend tracking
# - Interactive dashboard generation
#

set -euo pipefail

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" &> /dev/null && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../../../aws-service-monitor" > /dev/null && pwd)"
AWS_WRAPPER_SCRIPT="$SCRIPT_DIR/aws-monitor-wrapper.sh"
SCHEDULE_SCRIPT="$PROJECT_ROOT/scripts/schedule_monitoring.sh"
PYTHON_CMD="python3"

# Load environment configuration
if [[ -f "$SCRIPT_DIR/../../../.env" ]]; then
    set -a
    source "$SCRIPT_DIR/../../../.env"
    set +a
fi

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
PURPLE='\033[0;35m'
WHITE='\033[1;37m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1" >&2
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1" >&2
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1" >&2
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1" >&2
}

log_section() {
    echo -e "\n${CYAN}===== $1 =====${NC}\n"
}

log_header() {
    echo -e "\n${PURPLE}$1${NC}\n"
}

# Configuration variables
SELECTED_SERVICES=()
SELECTED_REGIONS=()
OUTPUT_FORMAT="all"
OUTPUT_DIR="$PROJECT_ROOT/reports"
ENABLE_METRICS=true
PARALLEL_EXECUTION=true
PROFILE=""
DRY_RUN=false
SCHEDULE_ENABLED=false
ALERTS_ENABLED=true
HISTORICAL_DAYS=30

# Function to display the main header
show_header() {
    clear
    cat << 'EOF'
╔════════════════════════════════════════════════════════════════════════════════╗
║                    AWS COMPREHENSIVE MONITORING CENTER                         ║
║                                                                                ║
║   Unified interface for AWS service monitoring, reporting & analysis          ║
╚════════════════════════════════════════════════════════════════════════════════╝
EOF
    echo
}

# Function to display main menu
show_main_menu() {
    show_header
    
    echo -e "${WHITE}Main Menu:${NC}"
    echo "═══════════════════════════════════════════════════════════════════════════"
    echo "  1) 📊 Service Monitoring        - Monitor specific AWS services"
    echo "  2) 📈 Report Generation         - Generate monitoring reports"
    echo "  3) ⏰ Schedule Management       - Setup scheduled monitoring"
    echo "  4) 🔔 Alerting Configuration   - Configure alerts and notifications"
    echo "  5) 📉 Historical Analysis       - Analyze historical trends"
    echo "  6) 🎛️  Advanced Options         - Advanced monitoring settings"
    echo "  7) ℹ️  System Status            - View system and configuration status"
    echo "  8) ❓ Help & Documentation     - View help and examples"
    echo "  9) 🚪 Exit                     - Exit the application"
    echo "═══════════════════════════════════════════════════════════════════════════"
    echo
}

# Function to display service selection menu
show_service_menu() {
    log_section "AWS Service Selection"
    
    echo -e "${WHITE}Available AWS Services:${NC}"
    echo "═══════════════════════════════════════════════════════════════════════════"
    
    echo -e "${CYAN}Infrastructure Services:${NC}"
    echo "  1) EC2           - Elastic Compute Cloud instances"
    echo "  2) RDS           - Relational Database Service"
    echo "  3) S3            - Simple Storage Service buckets"
    echo "  4) VPC           - Virtual Private Cloud and networking"
    echo "  5) Route53       - DNS and domain management"
    echo "  6) IAM           - Identity and Access Management"
    echo "  7) Amplify       - AWS Amplify applications"
    echo
    
    echo -e "${CYAN}Serverless Services:${NC}"
    echo "  8) Lambda        - Lambda functions"
    echo "  9) Batch         - AWS Batch compute environments"
    echo " 10) SQS           - Simple Queue Service"
    echo
    
    echo -e "${CYAN}Container Services:${NC}"
    echo " 11) ECS           - Elastic Container Service"
    echo " 12) ECR           - Elastic Container Registry"
    echo " 13) EKS           - Elastic Kubernetes Service"
    echo
    
    echo -e "${CYAN}Database Services:${NC}"
    echo " 14) DynamoDB      - NoSQL database tables"
    echo " 15) Aurora SQL    - Aurora MySQL/PostgreSQL"
    echo " 16) Aurora NoSQL  - Aurora NoSQL databases"
    echo
    
    echo -e "${CYAN}Application Services:${NC}"
    echo " 17) App Runner    - AWS App Runner services"
    echo
    
    echo -e "${CYAN}Special Options:${NC}"
    echo " 18) All Services  - Monitor all available services"
    echo " 19) Quick Check   - Essential services only (EC2, Lambda, RDS)"
    echo " 20) Custom        - Enter custom service list"
    echo " 21) Back          - Return to main menu"
    echo "═══════════════════════════════════════════════════════════════════════════"
    
    if [[ ${#SELECTED_SERVICES[@]} -gt 0 ]]; then
        echo -e "\n${GREEN}Currently selected services:${NC} ${SELECTED_SERVICES[*]}"
    fi
    echo
}

# Function to handle service selection
handle_service_selection() {
    local choice
    local services_map=(
        ["1"]="ec2" ["2"]="rds" ["3"]="s3" ["4"]="vpc" ["5"]="route53" 
        ["6"]="iam" ["7"]="amplify" ["8"]="lambda" ["9"]="batch" ["10"]="sqs"
        ["11"]="ecs" ["12"]="ecr" ["13"]="eks" ["14"]="dynamodb" 
        ["15"]="aurora_sql" ["16"]="aurora_nosql" ["17"]="apprunner"
    )
    
    while true; do
        show_service_menu
        read -p "Select services (comma-separated numbers or choice): " choice
        
        case $choice in
            18)
                SELECTED_SERVICES=("all")
                log_success "Selected all services"
                break
                ;;
            19)
                SELECTED_SERVICES=("ec2" "lambda" "rds")
                log_success "Selected quick check services: EC2, Lambda, RDS"
                break
                ;;
            20)
                echo
                read -p "Enter custom service names (comma-separated): " custom_services
                IFS=',' read -ra SELECTED_SERVICES <<< "$custom_services"
                # Trim whitespace
                for i in "${!SELECTED_SERVICES[@]}"; do
                    SELECTED_SERVICES[i]=$(echo "${SELECTED_SERVICES[i]}" | xargs)
                done
                log_success "Selected custom services: ${SELECTED_SERVICES[*]}"
                break
                ;;
            21)
                return 0
                ;;
            *)
                # Handle comma-separated numbers
                SELECTED_SERVICES=()
                IFS=',' read -ra choices <<< "$choice"
                for num in "${choices[@]}"; do
                    num=$(echo "$num" | xargs) # Trim whitespace
                    if [[ -n "${services_map[$num]:-}" ]]; then
                        SELECTED_SERVICES+=("${services_map[$num]}")
                    else
                        log_warning "Invalid choice: $num"
                    fi
                done
                
                if [[ ${#SELECTED_SERVICES[@]} -gt 0 ]]; then
                    log_success "Selected services: ${SELECTED_SERVICES[*]}"
                    break
                else
                    log_error "No valid services selected. Please try again."
                    sleep 2
                fi
                ;;
        esac
    done
}

# Function to show region selection menu
show_region_menu() {
    log_section "AWS Region Selection"
    
    echo -e "${WHITE}Available AWS Regions:${NC}"
    echo "═══════════════════════════════════════════════════════════════════════════"
    
    echo -e "${CYAN}North America:${NC}"
    echo "  1) us-east-1      - US East (N. Virginia)"
    echo "  2) us-east-2      - US East (Ohio)"
    echo "  3) us-west-1      - US West (N. California)"
    echo "  4) us-west-2      - US West (Oregon)"
    echo "  5) ca-central-1   - Canada (Central)"
    echo
    
    echo -e "${CYAN}Europe:${NC}"
    echo "  6) eu-west-1      - Europe (Ireland)"
    echo "  7) eu-west-2      - Europe (London)"
    echo "  8) eu-west-3      - Europe (Paris)"
    echo "  9) eu-central-1   - Europe (Frankfurt)"
    echo " 10) eu-north-1     - Europe (Stockholm)"
    echo
    
    echo -e "${CYAN}Asia Pacific:${NC}"
    echo " 11) ap-northeast-1 - Asia Pacific (Tokyo)"
    echo " 12) ap-northeast-2 - Asia Pacific (Seoul)"
    echo " 13) ap-southeast-1 - Asia Pacific (Singapore)"
    echo " 14) ap-southeast-2 - Asia Pacific (Sydney)"
    echo " 15) ap-south-1     - Asia Pacific (Mumbai)"
    echo
    
    echo -e "${CYAN}Special Options:${NC}"
    echo " 16) All Regions    - Monitor all available regions"
    echo " 17) US Only        - US regions only"
    echo " 18) EU Only        - European regions only"
    echo " 19) Current        - Use current AWS CLI default region"
    echo " 20) Custom         - Enter custom region list"
    echo " 21) Back           - Return to main menu"
    echo "═══════════════════════════════════════════════════════════════════════════"
    
    if [[ ${#SELECTED_REGIONS[@]} -gt 0 ]]; then
        echo -e "\n${GREEN}Currently selected regions:${NC} ${SELECTED_REGIONS[*]}"
    fi
    echo
}

# Function to handle region selection
handle_region_selection() {
    local choice
    local regions_map=(
        ["1"]="us-east-1" ["2"]="us-east-2" ["3"]="us-west-1" ["4"]="us-west-2" 
        ["5"]="ca-central-1" ["6"]="eu-west-1" ["7"]="eu-west-2" ["8"]="eu-west-3"
        ["9"]="eu-central-1" ["10"]="eu-north-1" ["11"]="ap-northeast-1" 
        ["12"]="ap-northeast-2" ["13"]="ap-southeast-1" ["14"]="ap-southeast-2" ["15"]="ap-south-1"
    )
    
    while true; do
        show_region_menu
        read -p "Select regions (comma-separated numbers or choice): " choice
        
        case $choice in
            16)
                SELECTED_REGIONS=()
                log_success "Selected all regions (will use AWS CLI default behavior)"
                break
                ;;
            17)
                SELECTED_REGIONS=("us-east-1" "us-east-2" "us-west-1" "us-west-2" "ca-central-1")
                log_success "Selected US regions: ${SELECTED_REGIONS[*]}"
                break
                ;;
            18)
                SELECTED_REGIONS=("eu-west-1" "eu-west-2" "eu-west-3" "eu-central-1" "eu-north-1")
                log_success "Selected EU regions: ${SELECTED_REGIONS[*]}"
                break
                ;;
            19)
                local current_region
                current_region=$(aws configure get region 2>/dev/null || echo "us-east-1")
                SELECTED_REGIONS=("$current_region")
                log_success "Selected current region: $current_region"
                break
                ;;
            20)
                echo
                read -p "Enter custom region names (comma-separated): " custom_regions
                IFS=',' read -ra SELECTED_REGIONS <<< "$custom_regions"
                # Trim whitespace
                for i in "${!SELECTED_REGIONS[@]}"; do
                    SELECTED_REGIONS[i]=$(echo "${SELECTED_REGIONS[i]}" | xargs)
                done
                log_success "Selected custom regions: ${SELECTED_REGIONS[*]}"
                break
                ;;
            21)
                return 0
                ;;
            *)
                # Handle comma-separated numbers
                SELECTED_REGIONS=()
                IFS=',' read -ra choices <<< "$choice"
                for num in "${choices[@]}"; do
                    num=$(echo "$num" | xargs) # Trim whitespace
                    if [[ -n "${regions_map[$num]:-}" ]]; then
                        SELECTED_REGIONS+=("${regions_map[$num]}")
                    else
                        log_warning "Invalid choice: $num"
                    fi
                done
                
                if [[ ${#SELECTED_REGIONS[@]} -gt 0 ]]; then
                    log_success "Selected regions: ${SELECTED_REGIONS[*]}"
                    break
                else
                    log_error "No valid regions selected. Please try again."
                    sleep 2
                fi
                ;;
        esac
    done
}

# Function to show report generation menu
show_report_menu() {
    log_section "Report Generation Options"
    
    echo -e "${WHITE}Report Generation:${NC}"
    echo "═══════════════════════════════════════════════════════════════════════════"
    echo "  1) 📊 HTML Dashboard         - Interactive web dashboard"
    echo "  2) 📋 CSV Export             - Spreadsheet-compatible data"
    echo "  3) 🗂️  JSON Data              - Machine-readable format"
    echo "  4) 📄 All Formats            - Generate all report types"
    echo "  5) 🎨 Custom Dashboard       - Custom HTML with specific options"
    echo "  6) 📈 Trend Report           - Historical trend analysis"
    echo "  7) 💰 Cost Analysis Report   - AWS cost breakdown and insights"
    echo "  8) ⚠️  Alert Report           - Security and performance alerts"
    echo "  9) 🔍 Resource Inventory     - Complete resource listing"
    echo " 10) ⚡ Quick Report           - Fast essential metrics only"
    echo " 11) 🔧 Configure Output       - Set output directory and options"
    echo " 12) 🔙 Back                   - Return to main menu"
    echo "═══════════════════════════════════════════════════════════════════════════"
    
    echo -e "\n${GREEN}Current settings:${NC}"
    echo "  • Format: $OUTPUT_FORMAT"
    echo "  • Output Directory: $OUTPUT_DIR"
    if [[ ${#SELECTED_SERVICES[@]} -gt 0 ]]; then
        echo "  • Services: ${SELECTED_SERVICES[*]}"
    fi
    if [[ ${#SELECTED_REGIONS[@]} -gt 0 ]]; then
        echo "  • Regions: ${SELECTED_REGIONS[*]}"
    fi
    echo
}

# Function to handle report generation
handle_report_generation() {
    local choice
    
    while true; do
        show_report_menu
        read -p "Select report option: " choice
        
        case $choice in
            1)
                OUTPUT_FORMAT="html"
                generate_monitoring_report
                break
                ;;
            2)
                OUTPUT_FORMAT="csv"
                generate_monitoring_report
                break
                ;;
            3)
                OUTPUT_FORMAT="json"
                generate_monitoring_report
                break
                ;;
            4)
                OUTPUT_FORMAT="all"
                generate_monitoring_report
                break
                ;;
            5)
                configure_custom_dashboard
                ;;
            6)
                generate_trend_report
                break
                ;;
            7)
                generate_cost_analysis_report
                break
                ;;
            8)
                generate_alert_report
                break
                ;;
            9)
                generate_resource_inventory
                break
                ;;
            10)
                OUTPUT_FORMAT="html"
                generate_quick_report
                break
                ;;
            11)
                configure_output_settings
                ;;
            12)
                return 0
                ;;
            *)
                log_error "Invalid choice. Please select 1-12."
                sleep 1
                ;;
        esac
    done
}

# Function to configure custom dashboard
configure_custom_dashboard() {
    log_section "Custom Dashboard Configuration"
    
    local include_cost include_charts template_type
    
    echo "Dashboard customization options:"
    echo
    
    read -p "Include cost analysis? (y/n) [y]: " include_cost
    include_cost=${include_cost:-y}
    
    read -p "Include interactive charts? (y/n) [y]: " include_charts  
    include_charts=${include_charts:-y}
    
    echo
    echo "Template types:"
    echo "  1) comprehensive - Full-featured dashboard"
    echo "  2) executive     - High-level summary view"
    echo "  3) operational   - Operational metrics focus"
    echo "  4) security      - Security and compliance focus"
    echo
    read -p "Select template type [1]: " template_type
    template_type=${template_type:-1}
    
    case $template_type in
        1) template_type="comprehensive" ;;
        2) template_type="executive" ;;
        3) template_type="operational" ;;
        4) template_type="security" ;;
        *) template_type="comprehensive" ;;
    esac
    
    OUTPUT_FORMAT="html"
    generate_custom_dashboard "$template_type" "$include_cost" "$include_charts"
}

# Function to show schedule management menu
show_schedule_menu() {
    log_section "Schedule Management"
    
    echo -e "${WHITE}Scheduled Monitoring:${NC}"
    echo "═══════════════════════════════════════════════════════════════════════════"
    echo "  1) ⏰ Setup Scheduling        - Configure automated monitoring"
    echo "  2) 📋 View Schedule Status    - Check current scheduling status"
    echo "  3) 🔧 Modify Schedule         - Update existing schedule"
    echo "  4) ❌ Remove Schedule         - Disable scheduled monitoring"
    echo "  5) 🧪 Test Schedule           - Run scheduled monitoring manually"
    echo "  6) 📊 Schedule Templates      - Use predefined schedule templates"
    echo "  7) 📝 View Schedule Logs      - Check scheduling execution logs"
    echo "  8) 🔙 Back                    - Return to main menu"
    echo "═══════════════════════════════════════════════════════════════════════════"
    echo
}

# Function to handle schedule management
handle_schedule_management() {
    local choice
    
    while true; do
        show_schedule_menu
        read -p "Select schedule option: " choice
        
        case $choice in
            1)
                setup_scheduled_monitoring
                break
                ;;
            2)
                view_schedule_status
                break
                ;;
            3)
                modify_schedule
                break
                ;;
            4)
                remove_schedule
                break
                ;;
            5)
                test_schedule
                break
                ;;
            6)
                use_schedule_template
                break
                ;;
            7)
                view_schedule_logs
                break
                ;;
            8)
                return 0
                ;;
            *)
                log_error "Invalid choice. Please select 1-8."
                sleep 1
                ;;
        esac
    done
}

# Function to show alerting configuration menu
show_alerting_menu() {
    log_section "Alerting Configuration"
    
    echo -e "${WHITE}Alert Management:${NC}"
    echo "═══════════════════════════════════════════════════════════════════════════"
    echo "  1) 🔔 Configure Alerts        - Setup alert conditions and thresholds"
    echo "  2) 📧 Email Notifications     - Configure email alert recipients"
    echo "  3) 💬 Slack Integration       - Setup Slack webhook notifications"
    echo "  4) 📱 SNS Notifications       - Configure AWS SNS topic alerts"
    echo "  5) 🎯 Alert Filters           - Setup alert filtering rules"
    echo "  6) 📋 View Alert History      - Check past alerts and notifications"
    echo "  7) 🧪 Test Notifications      - Send test alerts to verify setup"
    echo "  8) ⚙️  Alert Templates         - Use predefined alert configurations"
    echo "  9) 📊 Alert Dashboard         - View alert metrics and trends"
    echo " 10) 🔙 Back                    - Return to main menu"
    echo "═══════════════════════════════════════════════════════════════════════════"
    echo
    
    echo -e "${GREEN}Current alert settings:${NC}"
    echo "  • Alerts Enabled: $ALERTS_ENABLED"
    if [[ -n "${ALERT_EMAIL:-}" ]]; then
        echo "  • Email: $ALERT_EMAIL"
    fi
    if [[ -n "${ALERT_SNS_TOPIC:-}" ]]; then
        echo "  • SNS Topic: $ALERT_SNS_TOPIC"
    fi
    echo
}

# Function to handle alerting configuration
handle_alerting_configuration() {
    local choice
    
    while true; do
        show_alerting_menu
        read -p "Select alerting option: " choice
        
        case $choice in
            1)
                configure_alerts
                break
                ;;
            2)
                configure_email_notifications
                break
                ;;
            3)
                configure_slack_integration
                break
                ;;
            4)
                configure_sns_notifications
                break
                ;;
            5)
                configure_alert_filters
                break
                ;;
            6)
                view_alert_history
                break
                ;;
            7)
                test_notifications
                break
                ;;
            8)
                use_alert_template
                break
                ;;
            9)
                show_alert_dashboard
                break
                ;;
            10)
                return 0
                ;;
            *)
                log_error "Invalid choice. Please select 1-10."
                sleep 1
                ;;
        esac
    done
}

# Function to show historical analysis menu
show_historical_menu() {
    log_section "Historical Analysis & Trends"
    
    echo -e "${WHITE}Historical Data Analysis:${NC}"
    echo "═══════════════════════════════════════════════════════════════════════════"
    echo "  1) 📈 Trend Analysis          - Analyze service usage trends over time"
    echo "  2) 💰 Cost Trend Analysis     - Track AWS spending patterns"
    echo "  3) 🔍 Resource Growth         - Monitor resource scaling and growth"
    echo "  4) ⚡ Performance Trends      - Track performance metrics over time"
    echo "  5) 📊 Comparative Analysis    - Compare periods and regions"
    echo "  6) 🎯 Anomaly Detection       - Identify unusual patterns and outliers"
    echo "  7) 📋 Historical Reports      - Generate historical summary reports"
    echo "  8) ⚙️  Configure Time Range    - Set analysis time period"
    echo "  9) 📤 Export Trend Data       - Export historical data for analysis"
    echo " 10) 🔙 Back                    - Return to main menu"
    echo "═══════════════════════════════════════════════════════════════════════════"
    echo
    
    echo -e "${GREEN}Current settings:${NC}"
    echo "  • Analysis Period: Last $HISTORICAL_DAYS days"
    echo "  • Data Source: $OUTPUT_DIR"
    echo
}

# Function to handle historical analysis
handle_historical_analysis() {
    local choice
    
    while true; do
        show_historical_menu
        read -p "Select analysis option: " choice
        
        case $choice in
            1)
                analyze_trends
                break
                ;;
            2)
                analyze_cost_trends
                break
                ;;
            3)
                analyze_resource_growth
                break
                ;;
            4)
                analyze_performance_trends
                break
                ;;
            5)
                perform_comparative_analysis
                break
                ;;
            6)
                detect_anomalies
                break
                ;;
            7)
                generate_historical_reports
                break
                ;;
            8)
                configure_time_range
                break
                ;;
            9)
                export_trend_data
                break
                ;;
            10)
                return 0
                ;;
            *)
                log_error "Invalid choice. Please select 1-10."
                sleep 1
                ;;
        esac
    done
}

# Function to show advanced options menu
show_advanced_menu() {
    log_section "Advanced Monitoring Options"
    
    echo -e "${WHITE}Advanced Configuration:${NC}"
    echo "═══════════════════════════════════════════════════════════════════════════"
    echo "  1) ⚙️  Global Settings         - Configure global monitoring parameters"
    echo "  2) 🔧 Performance Tuning     - Optimize monitoring performance"
    echo "  3) 🔒 Security Configuration - Setup security monitoring parameters"
    echo "  4) 🌐 Multi-Account Setup    - Configure cross-account monitoring"
    echo "  5) 📊 Custom Metrics          - Define custom monitoring metrics"
    echo "  6) 🔌 Integration Settings    - Configure third-party integrations"
    echo "  7) 💾 Data Retention         - Configure data retention policies"
    echo "  8) 🧪 Experimental Features  - Enable beta/experimental features"
    echo "  9) 🔍 Debug Options          - Configure debugging and troubleshooting"
    echo " 10) 📋 Export Configuration   - Export current configuration"
    echo " 11) 📥 Import Configuration   - Import configuration from file"
    echo " 12) 🔙 Back                   - Return to main menu"
    echo "═══════════════════════════════════════════════════════════════════════════"
    echo
    
    echo -e "${GREEN}Current advanced settings:${NC}"
    echo "  • Parallel Execution: $PARALLEL_EXECUTION"
    echo "  • Include Metrics: $ENABLE_METRICS"
    echo "  • Dry Run Mode: $DRY_RUN"
    echo "  • AWS Profile: ${PROFILE:-default}"
    echo
}

# Function to handle advanced options
handle_advanced_options() {
    local choice
    
    while true; do
        show_advanced_menu
        read -p "Select advanced option: " choice
        
        case $choice in
            1)
                configure_global_settings
                ;;
            2)
                configure_performance_tuning
                ;;
            3)
                configure_security_settings
                ;;
            4)
                configure_multi_account
                ;;
            5)
                configure_custom_metrics
                ;;
            6)
                configure_integrations
                ;;
            7)
                configure_data_retention
                ;;
            8)
                configure_experimental_features
                ;;
            9)
                configure_debug_options
                ;;
            10)
                export_configuration
                ;;
            11)
                import_configuration
                ;;
            12)
                return 0
                ;;
            *)
                log_error "Invalid choice. Please select 1-12."
                sleep 1
                ;;
        esac
    done
}

# Function to show system status
show_system_status() {
    log_section "System Status & Configuration"
    
    echo -e "${WHITE}System Status:${NC}"
    echo "═══════════════════════════════════════════════════════════════════════════"
    
    # Check AWS CLI
    if command -v aws &> /dev/null; then
        local aws_version
        aws_version=$(aws --version 2>&1)
        log_success "AWS CLI: $aws_version"
    else
        log_error "AWS CLI: Not installed"
    fi
    
    # Check Python3
    if command -v python3 &> /dev/null; then
        local python_version
        python_version=$(python3 --version 2>&1)
        log_success "Python: $python_version"
    else
        log_error "Python 3: Not installed"
    fi
    
    # Check monitoring wrapper script
    if [[ -f "$AWS_WRAPPER_SCRIPT" ]]; then
        log_success "Monitoring Wrapper: Available"
    else
        log_error "Monitoring Wrapper: Not found at $AWS_WRAPPER_SCRIPT"
    fi
    
    # Check project structure
    if [[ -d "$PROJECT_ROOT" ]]; then
        log_success "Project Root: $PROJECT_ROOT"
    else
        log_error "Project Root: Not found at $PROJECT_ROOT"
    fi
    
    # Check configuration
    if [[ -f "$SCRIPT_DIR/../../../.env" ]]; then
        log_success "Configuration: .env file found"
    else
        log_warning "Configuration: No .env file found"
    fi
    
    # Show current configuration
    echo
    echo -e "${CYAN}Current Configuration:${NC}"
    echo "  • Selected Services: ${SELECTED_SERVICES[*]:-none}"
    echo "  • Selected Regions: ${SELECTED_REGIONS[*]:-none}"
    echo "  • Output Format: $OUTPUT_FORMAT"
    echo "  • Output Directory: $OUTPUT_DIR"
    echo "  • Enable Metrics: $ENABLE_METRICS"
    echo "  • Parallel Execution: $PARALLEL_EXECUTION"
    echo "  • AWS Profile: ${PROFILE:-default}"
    echo "  • Alerts Enabled: $ALERTS_ENABLED"
    echo "  • Historical Days: $HISTORICAL_DAYS"
    
    echo
    read -p "Press Enter to continue..."
}

# Function to show help and documentation
show_help_documentation() {
    log_section "Help & Documentation"
    
    cat << 'EOF'
AWS COMPREHENSIVE MONITORING CENTER - HELP

OVERVIEW:
This tool provides a unified interface for AWS service monitoring, reporting,
scheduling, and alerting. It integrates with the existing AWS monitoring
infrastructure to provide comprehensive insights into your AWS resources.

KEY FEATURES:
• Service Monitoring: Monitor 17+ AWS services across multiple regions
• Report Generation: HTML dashboards, CSV exports, JSON data
• Scheduled Monitoring: Automated monitoring with cron integration
• Alerting: Email, Slack, and SNS notifications with custom thresholds
• Historical Analysis: Trend tracking and anomaly detection
• Advanced Options: Multi-account, custom metrics, performance tuning

QUICK START:
1. Select "Service Monitoring" from the main menu
2. Choose the AWS services you want to monitor
3. Select target regions
4. Generate reports in your preferred format

SCHEDULING:
Set up automated monitoring by choosing "Schedule Management":
• Predefined templates (hourly, daily, weekly)
• Custom cron expressions
• Automatic report generation and alerting

ALERTING:
Configure notifications through "Alerting Configuration":
• Set thresholds for CPU, memory, disk usage
• Configure email recipients
• Setup Slack webhooks or SNS topics
• Create custom alert rules

HISTORICAL ANALYSIS:
Analyze trends using past monitoring data:
• Track resource usage patterns over time
• Identify cost optimization opportunities
• Detect performance anomalies
• Compare different time periods

ADVANCED FEATURES:
• Multi-account monitoring across AWS organizations
• Custom metric definitions and collection
• Performance optimization for large-scale monitoring
• Debug and troubleshooting capabilities

EXAMPLES:
• Quick health check: Service Monitoring → Quick Check → All Formats
• Daily scheduled reports: Schedule Management → Setup → Daily template
• Cost monitoring: Historical Analysis → Cost Trend Analysis
• Security alerts: Alerting → Configure Alerts → Security template

SUPPORT:
• Check system status for configuration issues
• Review monitoring logs in the logs directory
• Consult AWS documentation for service-specific details
• Use dry-run mode to test configurations

EOF
    
    echo
    read -p "Press Enter to continue..."
}

# Core functionality functions

# Function to generate monitoring report
generate_monitoring_report() {
    if [[ ${#SELECTED_SERVICES[@]} -eq 0 ]]; then
        log_warning "No services selected. Selecting default services."
        handle_service_selection
    fi
    
    log_section "Generating Monitoring Report"
    
    # Build command arguments
    local args=()
    
    # Add services
    if [[ ${#SELECTED_SERVICES[@]} -gt 0 ]]; then
        local services_str
        printf -v services_str '%s,' "${SELECTED_SERVICES[@]}"
        services_str="${services_str%,}" # Remove trailing comma
        args+=(--service "$services_str")
    fi
    
    # Add regions
    if [[ ${#SELECTED_REGIONS[@]} -gt 0 ]]; then
        local regions_str
        printf -v regions_str '%s,' "${SELECTED_REGIONS[@]}"
        regions_str="${regions_str%,}" # Remove trailing comma
        args+=(--regions "$regions_str")
    fi
    
    # Add other options
    args+=(--output-format "$OUTPUT_FORMAT")
    args+=(--output-dir "$OUTPUT_DIR")
    
    if [[ "$PARALLEL_EXECUTION" == "true" ]]; then
        args+=(--parallel)
    else
        args+=(--sequential)
    fi
    
    if [[ "$ENABLE_METRICS" == "true" ]]; then
        args+=(--include-metrics)
    fi
    
    if [[ -n "$PROFILE" ]]; then
        args+=(--profile "$PROFILE")
    fi
    
    if [[ "$DRY_RUN" == "true" ]]; then
        args+=(--dry-run)
    fi
    
    # Execute monitoring
    log_info "Executing monitoring with command:"
    log_info "$AWS_WRAPPER_SCRIPT all ${args[*]}"
    
    if [[ "$DRY_RUN" == "true" ]]; then
        log_info "DRY RUN: Would execute monitoring with above parameters"
        return 0
    fi
    
    if "$AWS_WRAPPER_SCRIPT" all "${args[@]}"; then
        log_success "Monitoring report generated successfully!"
        log_info "Reports saved to: $OUTPUT_DIR"
        
        # Show generated files
        local latest_files
        latest_files=$(find "$OUTPUT_DIR" -type f -name "*$(date +%Y%m%d)*" 2>/dev/null | head -5)
        if [[ -n "$latest_files" ]]; then
            echo
            log_info "Generated files:"
            echo "$latest_files" | while read -r file; do
                echo "  • $(basename "$file")"
            done
        fi
    else
        log_error "Monitoring report generation failed!"
        return 1
    fi
    
    echo
    read -p "Press Enter to continue..."
}

# Function to generate custom dashboard
generate_custom_dashboard() {
    local template_type="$1"
    local include_cost="$2"
    local include_charts="$3"
    
    log_section "Generating Custom Dashboard"
    
    # First generate JSON data
    OUTPUT_FORMAT="json"
    if ! generate_monitoring_report; then
        return 1
    fi
    
    # Find latest JSON file
    local latest_json
    latest_json=$(find "$OUTPUT_DIR" -name "aws_monitor_report_*.json" -type f -printf '%T@ %p\n' 2>/dev/null | sort -nr | head -1 | cut -d' ' -f2-)
    
    if [[ -z "$latest_json" ]] || [[ ! -f "$latest_json" ]]; then
        log_error "No JSON report found for dashboard generation"
        return 1
    fi
    
    # Generate custom dashboard using Python
    log_info "Generating custom dashboard with template: $template_type"
    
    cd "$PROJECT_ROOT" || return 1
    
    local dashboard_args=()
    [[ "$include_cost" == "y" ]] && dashboard_args+=("--include-cost-analysis")
    [[ "$include_charts" == "y" ]] && dashboard_args+=("--include-charts")
    
    if $PYTHON_CMD - << PYTHON_EOF
import sys
import json
sys.path.insert(0, '$PROJECT_ROOT')

try:
    from reporting.dashboard_generator import DashboardGenerator
    
    # Load data
    with open('$latest_json', 'r') as f:
        data = json.load(f)
    
    # Generate dashboard
    generator = DashboardGenerator('$OUTPUT_DIR')
    dashboard_file = generator.generate_dashboard(
        data,
        template_type='$template_type',
        title='AWS Service Monitor - Custom Dashboard',
        include_cost_analysis=$([[ "$include_cost" == "y" ]] && echo "True" || echo "False"),
        include_charts=$([[ "$include_charts" == "y" ]] && echo "True" || echo "False")
    )
    
    print(f"Dashboard generated: {dashboard_file}")
    
except Exception as e:
    print(f"Failed to generate dashboard: {e}")
    sys.exit(1)
PYTHON_EOF
    then
        log_success "Custom dashboard generated successfully!"
    else
        log_error "Custom dashboard generation failed!"
        return 1
    fi
    
    echo
    read -p "Press Enter to continue..."
}

# Function to setup scheduled monitoring
setup_scheduled_monitoring() {
    log_section "Setting Up Scheduled Monitoring"
    
    echo "Schedule templates:"
    echo "  1) Every 15 minutes - Continuous monitoring"
    echo "  2) Hourly - Every hour"
    echo "  3) Every 4 hours - Reduced frequency monitoring"
    echo "  4) Daily at 9 AM - Business day reporting"
    echo "  5) Weekly - Sunday midnight"
    echo "  6) Custom - Enter custom cron expression"
    echo
    
    local choice schedule
    read -p "Select schedule template [2]: " choice
    choice=${choice:-2}
    
    case $choice in
        1) schedule="*/15 * * * *" ;;
        2) schedule="0 * * * *" ;;
        3) schedule="0 */4 * * *" ;;
        4) schedule="0 9 * * 1-5" ;;
        5) schedule="0 0 * * 0" ;;
        6)
            echo
            read -p "Enter custom cron expression (5 fields): " schedule
            ;;
        *) 
            log_error "Invalid choice"
            return 1
            ;;
    esac
    
    log_info "Selected schedule: $schedule"
    
    # Build schedule command arguments
    local schedule_args=(
        setup
        --schedule "$schedule"
        --output-dir "$OUTPUT_DIR"
    )
    
    if [[ ${#SELECTED_SERVICES[@]} -gt 0 ]]; then
        local services_str
        printf -v services_str '%s,' "${SELECTED_SERVICES[@]}"
        services_str="${services_str%,}"
        schedule_args+=(--services "$services_str")
    fi
    
    if [[ ${#SELECTED_REGIONS[@]} -gt 0 ]]; then
        local regions_str
        printf -v regions_str '%s,' "${SELECTED_REGIONS[@]}"
        regions_str="${regions_str%,}"
        schedule_args+=(--regions "$regions_str")
    fi
    
    if [[ -n "$PROFILE" ]]; then
        schedule_args+=(--profile "$PROFILE")
    fi
    
    if [[ "$ALERTS_ENABLED" == "false" ]]; then
        schedule_args+=(--no-alerts)
    fi
    
    # Execute schedule setup
    log_info "Setting up scheduled monitoring..."
    
    if "$SCHEDULE_SCRIPT" "${schedule_args[@]}"; then
        log_success "Scheduled monitoring configured successfully!"
        SCHEDULE_ENABLED=true
    else
        log_error "Failed to configure scheduled monitoring"
        return 1
    fi
    
    echo
    read -p "Press Enter to continue..."
}

# Function to view schedule status
view_schedule_status() {
    log_section "Schedule Status"
    
    if [[ -f "$SCHEDULE_SCRIPT" ]]; then
        "$SCHEDULE_SCRIPT" status
    else
        log_error "Schedule script not found: $SCHEDULE_SCRIPT"
    fi
    
    echo
    read -p "Press Enter to continue..."
}

# Function to configure alerts
configure_alerts() {
    log_section "Configuring Alert Thresholds"
    
    echo "Alert threshold configuration:"
    echo
    
    # CPU threshold
    local cpu_threshold="${ALERT_CPU_THRESHOLD:-80}"
    read -p "CPU usage alert threshold (%) [$cpu_threshold]: " new_cpu_threshold
    cpu_threshold=${new_cpu_threshold:-$cpu_threshold}
    
    # Memory threshold
    local memory_threshold="${ALERT_MEMORY_THRESHOLD:-85}"
    read -p "Memory usage alert threshold (%) [$memory_threshold]: " new_memory_threshold
    memory_threshold=${new_memory_threshold:-$memory_threshold}
    
    # Disk threshold
    local disk_threshold="${ALERT_DISK_THRESHOLD:-90}"
    read -p "Disk usage alert threshold (%) [$disk_threshold]: " new_disk_threshold
    disk_threshold=${new_disk_threshold:-$disk_threshold}
    
    # Error rate threshold
    local error_threshold="${ALERT_ERROR_THRESHOLD:-5}"
    read -p "Error rate alert threshold (%) [$error_threshold]: " new_error_threshold
    error_threshold=${new_error_threshold:-$error_threshold}
    
    # Update environment file
    local env_file="$SCRIPT_DIR/../../../.env"
    {
        echo "# Alert Thresholds (updated $(date))"
        echo "ALERT_CPU_THRESHOLD=$cpu_threshold"
        echo "ALERT_MEMORY_THRESHOLD=$memory_threshold"
        echo "ALERT_DISK_THRESHOLD=$disk_threshold"
        echo "ALERT_ERROR_THRESHOLD=$error_threshold"
    } >> "$env_file"
    
    log_success "Alert thresholds configured:"
    log_info "  • CPU: ${cpu_threshold}%"
    log_info "  • Memory: ${memory_threshold}%"
    log_info "  • Disk: ${disk_threshold}%"
    log_info "  • Error Rate: ${error_threshold}%"
    
    echo
    read -p "Press Enter to continue..."
}

# Function to configure email notifications
configure_email_notifications() {
    log_section "Email Notification Configuration"
    
    local current_email="${ALERT_EMAIL:-}"
    echo "Current email: ${current_email:-not configured}"
    echo
    
    read -p "Enter alert email address: " new_email
    
    if [[ -n "$new_email" ]]; then
        # Update environment file
        local env_file="$SCRIPT_DIR/../../../.env"
        echo "ALERT_EMAIL=$new_email" >> "$env_file"
        
        log_success "Email notifications configured: $new_email"
        ALERT_EMAIL="$new_email"
    else
        log_warning "Email configuration skipped"
    fi
    
    echo
    read -p "Press Enter to continue..."
}

# Function to analyze trends
analyze_trends() {
    log_section "Trend Analysis"
    
    log_info "Analyzing trends for the last $HISTORICAL_DAYS days..."
    
    # Use Python historical analyzer
    cd "$PROJECT_ROOT" || return 1
    
    if $PYTHON_CMD - << PYTHON_EOF
import sys
import os
from datetime import datetime, timedelta
sys.path.insert(0, '$PROJECT_ROOT')

try:
    from reporting.historical_analyzer import HistoricalAnalyzer
    
    analyzer = HistoricalAnalyzer('$OUTPUT_DIR')
    
    # Analyze trends
    end_date = datetime.now()
    start_date = end_date - timedelta(days=$HISTORICAL_DAYS)
    
    trends = analyzer.analyze_trends(
        start_date=start_date,
        end_date=end_date,
        services=${SELECTED_SERVICES:-[]},
        regions=${SELECTED_REGIONS:-[]}
    )
    
    print("Trend Analysis Results:")
    print("=" * 50)
    
    if trends:
        for service, trend_data in trends.items():
            print(f"\n{service.upper()} Trends:")
            if 'growth_rate' in trend_data:
                print(f"  Growth Rate: {trend_data['growth_rate']:.2f}%")
            if 'avg_utilization' in trend_data:
                print(f"  Avg Utilization: {trend_data['avg_utilization']:.1f}%")
            if 'trend_direction' in trend_data:
                print(f"  Trend: {trend_data['trend_direction']}")
    else:
        print("No trend data available. Generate some monitoring reports first.")
        
except ImportError:
    print("Historical analyzer not available. Using basic trend analysis...")
    
    # Basic file-based trend analysis
    import glob
    import json
    
    pattern = '$OUTPUT_DIR/aws_monitor_report_*.json'
    files = sorted(glob.glob(pattern))
    
    if len(files) >= 2:
        print(f"Found {len(files)} historical reports")
        print("Basic trend information:")
        
        # Show file dates and sizes
        for file in files[-5:]:  # Last 5 files
            stat = os.stat(file)
            size = stat.st_size
            mtime = datetime.fromtimestamp(stat.st_mtime)
            print(f"  {mtime.strftime('%Y-%m-%d %H:%M')} - {size:,} bytes")
    else:
        print("Insufficient historical data for trend analysis.")
        print("Generate more monitoring reports to enable trend analysis.")
    
except Exception as e:
    print(f"Error during trend analysis: {e}")
    sys.exit(1)
PYTHON_EOF
    then
        log_success "Trend analysis completed!"
    else
        log_error "Trend analysis failed!"
    fi
    
    echo
    read -p "Press Enter to continue..."
}

# Placeholder functions for features that require additional development

# Report generation functions
generate_trend_report() {
    log_section "Trend Report Generation"
    log_info "Generating trend report..."
    
    # Use existing trend analysis
    analyze_trends
}

generate_cost_analysis_report() {
    log_section "Cost Analysis Report"
    log_info "Cost analysis report functionality is under development."
    log_info "This feature will integrate with AWS Cost Explorer API."
    echo
    read -p "Press Enter to continue..."
}

generate_alert_report() {
    log_section "Alert Report"
    log_info "Generating alert summary report..."
    
    local alert_log="$OUTPUT_DIR/../logs/monitoring_errors.log"
    if [[ -f "$alert_log" ]]; then
        echo "Recent alerts and errors:"
        echo "========================"
        tail -20 "$alert_log" 2>/dev/null || echo "No recent alerts found."
    else
        log_info "No alert history found."
    fi
    
    echo
    read -p "Press Enter to continue..."
}

generate_resource_inventory() {
    log_section "Resource Inventory"
    
    # Generate comprehensive inventory using all services
    SELECTED_SERVICES=("all")
    OUTPUT_FORMAT="json"
    generate_monitoring_report
    
    log_info "Resource inventory report generated in JSON format."
    echo
    read -p "Press Enter to continue..."
}

generate_quick_report() {
    log_section "Quick Report Generation"
    
    # Use essential services for quick monitoring
    SELECTED_SERVICES=("ec2" "lambda" "rds")
    generate_monitoring_report
}

configure_output_settings() {
    log_section "Output Configuration"
    
    echo "Current output settings:"
    echo "  • Format: $OUTPUT_FORMAT"
    echo "  • Directory: $OUTPUT_DIR"
    echo
    
    # Output format
    echo "Output formats:"
    echo "  1) HTML - Interactive dashboard"
    echo "  2) CSV - Spreadsheet data"
    echo "  3) JSON - Machine readable"
    echo "  4) All - All formats"
    echo
    
    local format_choice
    read -p "Select output format [4]: " format_choice
    format_choice=${format_choice:-4}
    
    case $format_choice in
        1) OUTPUT_FORMAT="html" ;;
        2) OUTPUT_FORMAT="csv" ;;
        3) OUTPUT_FORMAT="json" ;;
        4) OUTPUT_FORMAT="all" ;;
        *) OUTPUT_FORMAT="all" ;;
    esac
    
    # Output directory
    read -p "Output directory [$OUTPUT_DIR]: " new_output_dir
    if [[ -n "$new_output_dir" ]]; then
        OUTPUT_DIR="$new_output_dir"
        mkdir -p "$OUTPUT_DIR"
    fi
    
    log_success "Output settings updated!"
    echo
    read -p "Press Enter to continue..."
}

# Schedule management functions
modify_schedule() {
    log_section "Modify Schedule"
    
    if [[ -f "$SCHEDULE_SCRIPT" ]]; then
        log_info "Current schedule setup will be removed and reconfigured."
        "$SCHEDULE_SCRIPT" remove
        setup_scheduled_monitoring
    else
        log_error "Schedule script not found: $SCHEDULE_SCRIPT"
    fi
    
    echo
    read -p "Press Enter to continue..."
}

remove_schedule() {
    log_section "Remove Schedule"
    
    if [[ -f "$SCHEDULE_SCRIPT" ]]; then
        "$SCHEDULE_SCRIPT" remove
        SCHEDULE_ENABLED=false
        log_success "Scheduled monitoring removed."
    else
        log_error "Schedule script not found: $SCHEDULE_SCRIPT"
    fi
    
    echo
    read -p "Press Enter to continue..."
}

test_schedule() {
    log_section "Test Schedule"
    
    if [[ -f "$SCHEDULE_SCRIPT" ]]; then
        "$SCHEDULE_SCRIPT" run
    else
        log_error "Schedule script not found: $SCHEDULE_SCRIPT"
    fi
    
    echo
    read -p "Press Enter to continue..."
}

use_schedule_template() {
    log_section "Schedule Templates"
    
    echo "Using schedule setup with predefined templates."
    setup_scheduled_monitoring
}

view_schedule_logs() {
    log_section "Schedule Logs"
    
    if [[ -f "$SCHEDULE_SCRIPT" ]]; then
        "$SCHEDULE_SCRIPT" logs
    else
        log_error "Schedule script not found: $SCHEDULE_SCRIPT"
    fi
    
    echo
    read -p "Press Enter to continue..."
}

# Alerting configuration functions
configure_slack_integration() {
    log_section "Slack Integration"
    
    local current_webhook="${SLACK_WEBHOOK_URL:-}"
    echo "Current Slack webhook: ${current_webhook:-not configured}"
    echo
    
    read -p "Enter Slack webhook URL: " new_webhook
    
    if [[ -n "$new_webhook" ]]; then
        local env_file="$SCRIPT_DIR/../../../.env"
        echo "SLACK_WEBHOOK_URL=$new_webhook" >> "$env_file"
        echo "SLACK_NOTIFICATIONS=true" >> "$env_file"
        
        log_success "Slack integration configured: $new_webhook"
        SLACK_WEBHOOK_URL="$new_webhook"
    else
        log_warning "Slack integration configuration skipped"
    fi
    
    echo
    read -p "Press Enter to continue..."
}

configure_sns_notifications() {
    log_section "SNS Notification Configuration"
    
    local current_topic="${ALERT_SNS_TOPIC:-}"
    echo "Current SNS topic: ${current_topic:-not configured}"
    echo
    
    read -p "Enter SNS topic ARN: " new_topic
    
    if [[ -n "$new_topic" ]]; then
        local env_file="$SCRIPT_DIR/../../../.env"
        echo "ALERT_SNS_TOPIC=$new_topic" >> "$env_file"
        echo "SNS_NOTIFICATIONS=true" >> "$env_file"
        
        log_success "SNS notifications configured: $new_topic"
        ALERT_SNS_TOPIC="$new_topic"
    else
        log_warning "SNS configuration skipped"
    fi
    
    echo
    read -p "Press Enter to continue..."
}

configure_alert_filters() {
    log_section "Alert Filters"
    
    echo "Alert filtering allows you to customize which alerts are sent."
    echo "This feature integrates with the Python alerting system."
    echo
    
    local filter_config="$PROJECT_ROOT/config/alert_filters.json"
    log_info "Alert filters can be configured in: $filter_config"
    log_info "This feature is under development."
    
    echo
    read -p "Press Enter to continue..."
}

view_alert_history() {
    log_section "Alert History"
    
    local alert_log="$OUTPUT_DIR/../logs/monitoring_errors.log"
    local monitoring_logs="$OUTPUT_DIR/../logs"
    
    if [[ -d "$monitoring_logs" ]]; then
        echo "Recent monitoring logs:"
        echo "======================"
        
        find "$monitoring_logs" -name "monitoring_*.log" -type f -mtime -7 | head -10 | while read -r log_file; do
            echo "$(basename "$log_file"):"
            echo "  Modified: $(stat -c '%y' "$log_file" 2>/dev/null || echo 'unknown')"
            echo "  Size: $(stat -c '%s' "$log_file" 2>/dev/null || echo 'unknown') bytes"
            echo
        done
        
        if [[ -f "$alert_log" ]]; then
            echo "Recent errors and alerts:"
            echo "========================"
            tail -10 "$alert_log"
        fi
    else
        log_info "No alert history found. Run some monitoring first."
    fi
    
    echo
    read -p "Press Enter to continue..."
}

test_notifications() {
    log_section "Test Notifications"
    
    log_info "Testing notification systems..."
    
    # Test email if configured
    if [[ -n "${ALERT_EMAIL:-}" ]]; then
        log_info "Testing email notification to: $ALERT_EMAIL"
        echo "AWS Monitoring Test Alert - $(date)" | mail -s "AWS Monitor Test" "$ALERT_EMAIL" 2>/dev/null || log_warning "Mail command failed"
    fi
    
    # Test Slack if configured  
    if [[ -n "${SLACK_WEBHOOK_URL:-}" ]]; then
        log_info "Testing Slack notification..."
        curl -X POST -H 'Content-type: application/json' \
            --data '{"text":"AWS Monitoring Test Alert - '$(date)'"}' \
            "$SLACK_WEBHOOK_URL" 2>/dev/null || log_warning "Slack test failed"
    fi
    
    # Test SNS if configured
    if [[ -n "${ALERT_SNS_TOPIC:-}" ]]; then
        log_info "Testing SNS notification..."
        aws sns publish --topic-arn "$ALERT_SNS_TOPIC" \
            --message "AWS Monitoring Test Alert - $(date)" \
            --subject "AWS Monitor Test" 2>/dev/null || log_warning "SNS test failed"
    fi
    
    log_success "Notification tests completed!"
    echo
    read -p "Press Enter to continue..."
}

use_alert_template() {
    log_section "Alert Templates"
    
    echo "Alert templates:"
    echo "  1) Basic - CPU, Memory, Disk alerts"
    echo "  2) Security - Security-focused alerts"
    echo "  3) Cost - Cost optimization alerts"
    echo "  4) Performance - Performance monitoring alerts"
    echo
    
    local template_choice
    read -p "Select alert template [1]: " template_choice
    template_choice=${template_choice:-1}
    
    case $template_choice in
        1)
            ALERT_CPU_THRESHOLD=80
            ALERT_MEMORY_THRESHOLD=85
            ALERT_DISK_THRESHOLD=90
            ;;
        2)
            ALERT_CPU_THRESHOLD=95
            ALERT_MEMORY_THRESHOLD=95
            ALERT_DISK_THRESHOLD=95
            ALERT_ERROR_THRESHOLD=1
            ;;
        3)
            ALERT_CPU_THRESHOLD=50
            ALERT_MEMORY_THRESHOLD=60
            ALERT_DISK_THRESHOLD=75
            ;;
        4)
            ALERT_CPU_THRESHOLD=70
            ALERT_MEMORY_THRESHOLD=75
            ALERT_DISK_THRESHOLD=80
            ALERT_ERROR_THRESHOLD=3
            ;;
    esac
    
    log_success "Alert template applied! Configure specific thresholds in Alert Configuration."
    echo
    read -p "Press Enter to continue..."
}

show_alert_dashboard() {
    log_section "Alert Dashboard"
    
    log_info "Alert dashboard shows alert trends and metrics."
    log_info "This feature will be implemented with the dashboard generator."
    
    view_alert_history
}

# Historical analysis functions
analyze_cost_trends() {
    log_section "Cost Trend Analysis"
    
    log_info "Cost trend analysis requires AWS Cost Explorer API integration."
    log_info "This feature is planned for future development."
    log_info "Current implementation shows basic resource trends."
    echo
    
    analyze_trends
}

analyze_resource_growth() {
    log_section "Resource Growth Analysis"
    
    log_info "Analyzing resource growth patterns..."
    
    # Show resource count trends from historical reports
    cd "$PROJECT_ROOT" || return 1
    
    if $PYTHON_CMD - << PYTHON_EOF
import sys
import os
import glob
import json
from datetime import datetime

pattern = '$OUTPUT_DIR/aws_monitor_report_*.json'
files = sorted(glob.glob(pattern))

if len(files) >= 2:
    print("Resource Growth Analysis:")
    print("=" * 40)
    
    resource_counts = []
    
    for file in files[-5:]:  # Last 5 reports
        try:
            with open(file, 'r') as f:
                data = json.load(f)
            
            # Extract timestamp from filename or data
            timestamp = os.path.basename(file).replace('aws_monitor_report_', '').replace('.json', '')
            
            # Count resources across services
            total_resources = 0
            service_counts = {}
            
            if 'service_results' in data:
                for service, results in data['service_results'].items():
                    if isinstance(results, dict) and 'resources' in results:
                        count = len(results['resources']) if isinstance(results['resources'], list) else 0
                        service_counts[service] = count
                        total_resources += count
            
            resource_counts.append({
                'timestamp': timestamp,
                'total': total_resources,
                'services': service_counts
            })
            
        except Exception as e:
            continue
    
    if resource_counts:
        print(f"Found {len(resource_counts)} historical data points")
        
        for i, count in enumerate(resource_counts):
            print(f"\n{count['timestamp'][:8]}: {count['total']} total resources")
            
            if i > 0:
                growth = count['total'] - resource_counts[i-1]['total']
                if growth > 0:
                    print(f"  Growth: +{growth} resources")
                elif growth < 0:
                    print(f"  Change: {growth} resources")
                else:
                    print(f"  No change")
    else:
        print("No resource data available for growth analysis.")
else:
    print("Insufficient historical data for resource growth analysis.")
    print("Generate more monitoring reports to enable this feature.")
PYTHON_EOF
    then
        log_success "Resource growth analysis completed!"
    else
        log_error "Resource growth analysis failed!"
    fi
    
    echo
    read -p "Press Enter to continue..."
}

analyze_performance_trends() {
    log_section "Performance Trends Analysis"
    
    log_info "Performance trend analysis functionality is under development."
    log_info "This will track metrics like response times, error rates, and throughput."
    
    # For now, show basic trend analysis
    analyze_trends
}

perform_comparative_analysis() {
    log_section "Comparative Analysis"
    
    echo "Comparative analysis options:"
    echo "  1) Compare different time periods"
    echo "  2) Compare different regions"
    echo "  3) Compare different services"
    echo
    
    local analysis_type
    read -p "Select comparison type [1]: " analysis_type
    analysis_type=${analysis_type:-1}
    
    case $analysis_type in
        1)
            log_info "Time period comparison requires historical data."
            analyze_trends
            ;;
        2)
            log_info "Regional comparison will analyze the same services across different regions."
            if [[ ${#SELECTED_REGIONS[@]} -gt 1 ]]; then
                log_info "Selected regions: ${SELECTED_REGIONS[*]}"
                generate_monitoring_report
            else
                log_warning "Please select multiple regions for comparison."
                handle_region_selection
            fi
            ;;
        3)
            log_info "Service comparison will analyze different services in the same region."
            if [[ ${#SELECTED_SERVICES[@]} -gt 1 ]]; then
                log_info "Selected services: ${SELECTED_SERVICES[*]}"
                generate_monitoring_report
            else
                log_warning "Please select multiple services for comparison."
                handle_service_selection
            fi
            ;;
    esac
    
    echo
    read -p "Press Enter to continue..."
}

detect_anomalies() {
    log_section "Anomaly Detection"
    
    log_info "Anomaly detection uses statistical analysis to identify unusual patterns."
    log_info "This feature is under development and will integrate with machine learning algorithms."
    
    # Basic anomaly detection using simple statistics
    analyze_trends
}

generate_historical_reports() {
    log_section "Historical Reports"
    
    log_info "Generating comprehensive historical report..."
    
    # Generate current report and compare with historical data
    OUTPUT_FORMAT="all"
    generate_monitoring_report
    
    log_success "Historical report generated! Check output directory for files."
    echo
    read -p "Press Enter to continue..."
}

configure_time_range() {
    log_section "Time Range Configuration"
    
    echo "Current analysis period: Last $HISTORICAL_DAYS days"
    echo
    
    local new_days
    read -p "Enter number of days for historical analysis [$HISTORICAL_DAYS]: " new_days
    
    if [[ -n "$new_days" ]] && [[ "$new_days" =~ ^[0-9]+$ ]]; then
        HISTORICAL_DAYS="$new_days"
        log_success "Time range updated to: $HISTORICAL_DAYS days"
    else
        log_info "Time range unchanged: $HISTORICAL_DAYS days"
    fi
    
    echo
    read -p "Press Enter to continue..."
}

export_trend_data() {
    log_section "Export Trend Data"
    
    local export_file="$OUTPUT_DIR/trend_data_export_$(date +%Y%m%d_%H%M%S).csv"
    
    log_info "Exporting trend data to: $export_file"
    
    # Create CSV export of historical data
    echo "timestamp,total_resources,total_services,file_size" > "$export_file"
    
    find "$OUTPUT_DIR" -name "aws_monitor_report_*.json" -type f | while read -r file; do
        timestamp=$(basename "$file" | sed 's/aws_monitor_report_//g' | sed 's/\.json//g')
        file_size=$(stat -c '%s' "$file" 2>/dev/null || echo "0")
        
        # Extract resource count if possible
        resource_count=$(python3 -c "import json; data=json.load(open('$file')); print(len(data.get('service_results', {})))" 2>/dev/null || echo "0")
        service_count=$(python3 -c "import json; data=json.load(open('$file')); print(len([s for s in data.get('service_results', {}).values() if not isinstance(s, dict) or not s.get('error')]))" 2>/dev/null || echo "0")
        
        echo "$timestamp,$resource_count,$service_count,$file_size" >> "$export_file"
    done
    
    log_success "Trend data exported to: $export_file"
    echo
    read -p "Press Enter to continue..."
}

# Advanced configuration functions
configure_performance_tuning() {
    log_section "Performance Tuning"
    
    echo "Performance optimization options:"
    echo "  • Parallel Execution: $PARALLEL_EXECUTION"
    echo "  • Include Metrics: $ENABLE_METRICS"
    echo
    
    local parallel metrics concurrent_regions memory_limit
    
    read -p "Enable parallel execution? (y/n) [$([[ "$PARALLEL_EXECUTION" == "true" ]] && echo "y" || echo "n")]: " parallel
    if [[ -n "$parallel" ]]; then
        PARALLEL_EXECUTION=$([[ "$parallel" == "y" ]] && echo "true" || echo "false")
    fi
    
    read -p "Include CloudWatch metrics? (y/n) [$([[ "$ENABLE_METRICS" == "true" ]] && echo "y" || echo "n")]: " metrics
    if [[ -n "$metrics" ]]; then
        ENABLE_METRICS=$([[ "$metrics" == "y" ]] && echo "true" || echo "false")
    fi
    
    read -p "Max concurrent regions [5]: " concurrent_regions
    concurrent_regions=${concurrent_regions:-5}
    
    read -p "Memory limit (GB) [2]: " memory_limit
    memory_limit=${memory_limit:-2}
    
    # Update environment file
    local env_file="$SCRIPT_DIR/../../../.env"
    {
        echo "# Performance Settings (updated $(date))"
        echo "MAX_CONCURRENT_REGIONS=$concurrent_regions"
        echo "MEMORY_LIMIT=${memory_limit}G"
        echo "PARALLEL_EXECUTION=$PARALLEL_EXECUTION"
        echo "ENABLE_METRICS=$ENABLE_METRICS"
    } >> "$env_file"
    
    log_success "Performance settings updated!"
    echo
    read -p "Press Enter to continue..."
}

configure_security_settings() {
    log_section "Security Configuration"
    
    echo "Security monitoring settings:"
    echo
    
    local security_scan compliance_check
    
    read -p "Enable security vulnerability scanning? (y/n) [n]: " security_scan
    security_scan=${security_scan:-n}
    
    read -p "Enable compliance checking? (y/n) [n]: " compliance_check
    compliance_check=${compliance_check:-n}
    
    # Update environment file
    local env_file="$SCRIPT_DIR/../../../.env"
    {
        echo "# Security Settings (updated $(date))"
        echo "SECURITY_SCANNING=$([[ "$security_scan" == "y" ]] && echo "true" || echo "false")"
        echo "COMPLIANCE_CHECKING=$([[ "$compliance_check" == "y" ]] && echo "true" || echo "false")"
    } >> "$env_file"
    
    log_success "Security settings configured!"
    echo
    read -p "Press Enter to continue..."
}

configure_multi_account() {
    log_section "Multi-Account Setup"
    
    echo "Multi-account monitoring allows monitoring across AWS Organizations."
    echo "This feature requires cross-account IAM roles and permissions."
    echo
    
    local org_master_account assume_roles
    
    read -p "Organization master account ID: " org_master_account
    read -p "Comma-separated assume role ARNs: " assume_roles
    
    if [[ -n "$org_master_account" ]] && [[ -n "$assume_roles" ]]; then
        # Update environment file
        local env_file="$SCRIPT_DIR/../../../.env"
        {
            echo "# Multi-Account Settings (updated $(date))"
            echo "ORG_MASTER_ACCOUNT=$org_master_account"
            echo "ASSUME_ROLE_ARNS=$assume_roles"
            echo "MULTI_ACCOUNT_ENABLED=true"
        } >> "$env_file"
        
        log_success "Multi-account configuration saved!"
        log_info "Note: Ensure cross-account IAM roles are properly configured."
    else
        log_warning "Multi-account setup requires both master account and role ARNs."
    fi
    
    echo
    read -p "Press Enter to continue..."
}

configure_custom_metrics() {
    log_section "Custom Metrics"
    
    echo "Custom metrics allow you to define additional monitoring parameters."
    echo "This feature integrates with CloudWatch custom metrics."
    echo
    
    local custom_namespace custom_metrics
    
    read -p "Custom metrics namespace [AWS/CustomMonitoring]: " custom_namespace
    custom_namespace=${custom_namespace:-AWS/CustomMonitoring}
    
    read -p "Comma-separated metric names: " custom_metrics
    
    if [[ -n "$custom_metrics" ]]; then
        # Update environment file
        local env_file="$SCRIPT_DIR/../../../.env"
        {
            echo "# Custom Metrics Settings (updated $(date))"
            echo "CUSTOM_METRICS_NAMESPACE=$custom_namespace"
            echo "CUSTOM_METRICS=$custom_metrics"
            echo "CUSTOM_METRICS_ENABLED=true"
        } >> "$env_file"
        
        log_success "Custom metrics configured!"
    else
        log_warning "No custom metrics specified."
    fi
    
    echo
    read -p "Press Enter to continue..."
}

configure_integrations() {
    log_section "Integration Settings"
    
    echo "Third-party integrations:"
    echo "  1) Datadog integration"
    echo "  2) New Relic integration"
    echo "  3) Splunk integration"
    echo "  4) Custom webhook"
    echo
    
    local integration_choice
    read -p "Select integration [4]: " integration_choice
    integration_choice=${integration_choice:-4}
    
    case $integration_choice in
        1)
            read -p "Datadog API key: " datadog_key
            if [[ -n "$datadog_key" ]]; then
                echo "DATADOG_API_KEY=$datadog_key" >> "$SCRIPT_DIR/../../../.env"
                log_success "Datadog integration configured!"
            fi
            ;;
        2)
            read -p "New Relic license key: " newrelic_key
            if [[ -n "$newrelic_key" ]]; then
                echo "NEWRELIC_LICENSE_KEY=$newrelic_key" >> "$SCRIPT_DIR/../../../.env"
                log_success "New Relic integration configured!"
            fi
            ;;
        3)
            read -p "Splunk HTTP Event Collector URL: " splunk_url
            read -p "Splunk HEC token: " splunk_token
            if [[ -n "$splunk_url" ]] && [[ -n "$splunk_token" ]]; then
                {
                    echo "SPLUNK_HEC_URL=$splunk_url"
                    echo "SPLUNK_HEC_TOKEN=$splunk_token"
                } >> "$SCRIPT_DIR/../../../.env"
                log_success "Splunk integration configured!"
            fi
            ;;
        4)
            read -p "Custom webhook URL: " webhook_url
            if [[ -n "$webhook_url" ]]; then
                echo "CUSTOM_WEBHOOK_URL=$webhook_url" >> "$SCRIPT_DIR/../../../.env"
                log_success "Custom webhook configured!"
            fi
            ;;
    esac
    
    echo
    read -p "Press Enter to continue..."
}

configure_data_retention() {
    log_section "Data Retention"
    
    local log_retention report_retention
    
    echo "Current data retention settings:"
    echo "  • Log files: ${LOG_RETENTION_DAYS:-30} days"
    echo "  • Reports: ${REPORT_RETENTION_DAYS:-90} days"
    echo
    
    read -p "Log retention days [30]: " log_retention
    log_retention=${log_retention:-30}
    
    read -p "Report retention days [90]: " report_retention  
    report_retention=${report_retention:-90}
    
    # Update environment file
    {
        echo "# Data Retention Settings (updated $(date))"
        echo "LOG_RETENTION_DAYS=$log_retention"
        echo "REPORT_RETENTION_DAYS=$report_retention"
    } >> "$SCRIPT_DIR/../../../.env"
    
    log_success "Data retention settings updated!"
    echo
    read -p "Press Enter to continue..."
}

configure_experimental_features() {
    log_section "Experimental Features"
    
    echo "Available experimental features:"
    echo "  1) Machine learning anomaly detection"
    echo "  2) Predictive scaling recommendations"
    echo "  3) Advanced cost optimization analysis"
    echo "  4) Real-time streaming monitoring"
    echo
    
    local features
    read -p "Enable experimental features? (y/n) [n]: " features
    
    if [[ "$features" == "y" ]]; then
        echo "EXPERIMENTAL_FEATURES=true" >> "$SCRIPT_DIR/../../../.env"
        log_success "Experimental features enabled!"
        log_warning "Note: Experimental features may be unstable."
    else
        log_info "Experimental features remain disabled."
    fi
    
    echo
    read -p "Press Enter to continue..."
}

configure_debug_options() {
    log_section "Debug Options"
    
    echo "Debug and troubleshooting options:"
    echo "  • Current Debug Mode: ${DEBUG:-false}"
    echo "  • Current Log Level: ${LOG_LEVEL:-INFO}"
    echo "  • Current Dry Run: $DRY_RUN"
    echo
    
    local debug_mode log_level dry_run
    
    read -p "Enable debug mode? (y/n) [$([[ "${DEBUG:-false}" == "true" ]] && echo "y" || echo "n")]: " debug_mode
    if [[ -n "$debug_mode" ]]; then
        DEBUG=$([[ "$debug_mode" == "y" ]] && echo "true" || echo "false")
    fi
    
    echo "Log levels: DEBUG, INFO, WARNING, ERROR"
    read -p "Log level [${LOG_LEVEL:-INFO}]: " log_level
    log_level=${log_level:-${LOG_LEVEL:-INFO}}
    
    read -p "Enable dry run mode? (y/n) [$([[ "$DRY_RUN" == "true" ]] && echo "y" || echo "n")]: " dry_run
    if [[ -n "$dry_run" ]]; then
        DRY_RUN=$([[ "$dry_run" == "y" ]] && echo "true" || echo "false")
    fi
    
    # Update environment file
    {
        echo "# Debug Settings (updated $(date))"
        echo "DEBUG=$DEBUG"
        echo "LOG_LEVEL=$log_level"
        echo "DRY_RUN=$DRY_RUN"
    } >> "$SCRIPT_DIR/../../../.env"
    
    log_success "Debug options updated!"
    echo
    read -p "Press Enter to continue..."
}

export_configuration() {
    log_section "Export Configuration"
    
    local export_file="$OUTPUT_DIR/monitoring_config_export_$(date +%Y%m%d_%H%M%S).json"
    
    log_info "Exporting configuration to: $export_file"
    
    # Create JSON export of current configuration
    cat > "$export_file" << JSON_EOF
{
  "version": "1.0",
  "timestamp": "$(date -Iseconds)",
  "configuration": {
    "selected_services": $(printf '%s\n' "${SELECTED_SERVICES[@]:-}" | jq -R . | jq -s .),
    "selected_regions": $(printf '%s\n' "${SELECTED_REGIONS[@]:-}" | jq -R . | jq -s .),
    "output_format": "$OUTPUT_FORMAT",
    "output_directory": "$OUTPUT_DIR",
    "enable_metrics": $ENABLE_METRICS,
    "parallel_execution": $PARALLEL_EXECUTION,
    "aws_profile": "${PROFILE:-default}",
    "alerts_enabled": $ALERTS_ENABLED,
    "historical_days": $HISTORICAL_DAYS,
    "schedule_enabled": $SCHEDULE_ENABLED
  },
  "environment": {
    "alert_email": "${ALERT_EMAIL:-}",
    "alert_sns_topic": "${ALERT_SNS_TOPIC:-}",
    "slack_webhook_url": "${SLACK_WEBHOOK_URL:-}",
    "debug_mode": "${DEBUG:-false}",
    "log_level": "${LOG_LEVEL:-INFO}"
  }
}
JSON_EOF
    
    log_success "Configuration exported to: $export_file"
    echo
    read -p "Press Enter to continue..."
}

import_configuration() {
    log_section "Import Configuration"
    
    read -p "Enter path to configuration JSON file: " config_file
    
    if [[ -f "$config_file" ]]; then
        log_info "Importing configuration from: $config_file"
        
        # Parse and apply configuration using Python
        if $PYTHON_CMD - << PYTHON_EOF
import json
import sys

try:
    with open('$config_file', 'r') as f:
        config = json.load(f)
    
    print("Configuration file loaded successfully")
    print(f"Version: {config.get('version', 'unknown')}")
    print(f"Timestamp: {config.get('timestamp', 'unknown')}")
    
    if 'configuration' in config:
        cfg = config['configuration']
        print("\nConfiguration settings:")
        for key, value in cfg.items():
            print(f"  {key}: {value}")
    
    print("\nNote: Manual application of imported settings required.")
    
except Exception as e:
    print(f"Error importing configuration: {e}")
    sys.exit(1)
PYTHON_EOF
        then
            log_success "Configuration import completed!"
            log_info "Review the settings above and manually apply as needed."
        else
            log_error "Configuration import failed!"
        fi
    else
        log_error "Configuration file not found: $config_file"
    fi
    
    echo
    read -p "Press Enter to continue..."
}

# Function to configure global settings
configure_global_settings() {
    log_section "Global Settings Configuration"
    
    echo "Current global settings:"
    echo "  • Parallel Execution: $PARALLEL_EXECUTION"
    echo "  • Include Metrics: $ENABLE_METRICS"
    echo "  • AWS Profile: ${PROFILE:-default}"
    echo "  • Output Directory: $OUTPUT_DIR"
    echo
    
    # Parallel execution
    local parallel
    read -p "Enable parallel execution? (y/n) [$([[ "$PARALLEL_EXECUTION" == "true" ]] && echo "y" || echo "n")]: " parallel
    if [[ -n "$parallel" ]]; then
        PARALLEL_EXECUTION=$([[ "$parallel" == "y" ]] && echo "true" || echo "false")
    fi
    
    # Include metrics
    local metrics
    read -p "Include CloudWatch metrics? (y/n) [$([[ "$ENABLE_METRICS" == "true" ]] && echo "y" || echo "n")]: " metrics
    if [[ -n "$metrics" ]]; then
        ENABLE_METRICS=$([[ "$metrics" == "y" ]] && echo "true" || echo "false")
    fi
    
    # AWS Profile
    read -p "AWS Profile [${PROFILE:-default}]: " new_profile
    if [[ -n "$new_profile" ]]; then
        PROFILE="$new_profile"
    fi
    
    # Output directory
    read -p "Output Directory [$OUTPUT_DIR]: " new_output_dir
    if [[ -n "$new_output_dir" ]]; then
        OUTPUT_DIR="$new_output_dir"
        mkdir -p "$OUTPUT_DIR"
    fi
    
    log_success "Global settings updated!"
    
    echo
    read -p "Press Enter to continue..."
}

# Main program loop
main() {
    local choice
    
    # Check prerequisites
    if ! command -v aws &> /dev/null; then
        log_error "AWS CLI is not installed. Please install AWS CLI first."
        exit 1
    fi
    
    if ! command -v python3 &> /dev/null; then
        log_error "Python 3 is not installed. Please install Python 3 first."
        exit 1
    fi
    
    if [[ ! -f "$AWS_WRAPPER_SCRIPT" ]]; then
        log_error "AWS monitor wrapper script not found: $AWS_WRAPPER_SCRIPT"
        log_info "Please ensure the monitoring infrastructure is properly installed."
        exit 1
    fi
    
    # Main program loop
    while true; do
        show_main_menu
        read -p "Select an option [1-9]: " choice
        
        case $choice in
            1)
                handle_service_selection
                ;;
            2)
                handle_report_generation
                ;;
            3)
                handle_schedule_management
                ;;
            4)
                handle_alerting_configuration
                ;;
            5)
                handle_historical_analysis
                ;;
            6)
                handle_advanced_options
                ;;
            7)
                show_system_status
                ;;
            8)
                show_help_documentation
                ;;
            9)
                log_info "Thank you for using AWS Comprehensive Monitoring Center!"
                exit 0
                ;;
            *)
                log_error "Invalid choice. Please select 1-9."
                sleep 1
                ;;
        esac
    done
}

# Execute main function
main "$@"
