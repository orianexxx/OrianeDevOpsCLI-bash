#!/bin/bash
#
# Scheduled Monitoring Script for AWS Service Monitor
# Provides automated scheduling with cron integration and flexible configuration
#

set -euo pipefail

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" > /dev/null && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." > /dev/null && pwd)"
PYTHON_CMD="python3"
MAIN_SCRIPT="$PROJECT_ROOT/main.py"
CRON_USER="${CRON_USER:-$(whoami)}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Default configuration
DEFAULT_SCHEDULE="*/15 * * * *"  # Every 15 minutes
DEFAULT_OUTPUT_DIR="$PROJECT_ROOT/reports/scheduled"
DEFAULT_LOG_DIR="$PROJECT_ROOT/logs"
DEFAULT_CONFIG_FILE="$PROJECT_ROOT/config/monitoring_schedule.conf"

# Global variables
SCHEDULE=""
OUTPUT_DIR=""
LOG_DIR=""
CONFIG_FILE=""
ENABLE_ALERTS=true
ENABLE_DASHBOARD=true
REGIONS=""
SERVICES=""
PROFILE=""
QUIET=false
DRY_RUN=false

# Function to print colored output
log_info() {
    [ "$QUIET" = false ] && echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_section() {
    [ "$QUIET" = false ] && echo -e "\n${CYAN}[SECTION]${NC} $1"
    [ "$QUIET" = false ] && echo "=================================================="
}

# Function to show usage
usage() {
    cat << EOF
AWS Service Monitor - Scheduled Monitoring Setup

Usage: $0 [COMMAND] [OPTIONS]

Commands:
    setup                   Set up scheduled monitoring with cron
    remove                  Remove scheduled monitoring from cron
    status                  Show current scheduling status
    run                     Run monitoring manually (for testing)
    logs                    Show recent monitoring logs

Setup Options:
    --schedule CRON         Cron schedule expression (default: $DEFAULT_SCHEDULE)
    --output-dir DIR        Output directory for reports (default: $DEFAULT_OUTPUT_DIR)
    --log-dir DIR          Log directory (default: $DEFAULT_LOG_DIR)
    --config-file FILE     Configuration file (default: $DEFAULT_CONFIG_FILE)
    --regions REGIONS      Comma-separated regions to monitor
    --services SERVICES    Comma-separated services to monitor
    --profile PROFILE      AWS profile to use
    --no-alerts            Disable alerting
    --no-dashboard         Disable dashboard generation
    --user USER            Cron user (default: current user)

Global Options:
    --quiet                Suppress non-essential output
    --dry-run              Show what would be done without making changes
    --help                 Show this help message

Schedule Examples:
    "*/15 * * * *"         Every 15 minutes
    "0 */2 * * *"          Every 2 hours
    "0 9,17 * * 1-5"       9 AM and 5 PM on weekdays
    "0 0 * * 0"            Weekly on Sunday at midnight
    "0 0 1 * *"            Monthly on the 1st at midnight

Examples:
    $0 setup                                    # Setup with defaults
    $0 setup --schedule "0 */4 * * *"          # Every 4 hours
    $0 setup --regions "us-east-1,eu-west-1"   # Specific regions only
    $0 remove                                   # Remove scheduling
    $0 status                                   # Check current status
    $0 run                                      # Manual test run

EOF
}

# Function to validate cron expression
validate_cron_expression() {
    local cron_expr="$1"
    
    # Basic validation of cron expression format
    local fields
    IFS=' ' read -ra fields <<< "$cron_expr"
    
    if [ ${#fields[@]} -ne 5 ]; then
        log_error "Invalid cron expression: '$cron_expr' - must have exactly 5 fields"
        return 1
    fi
    
    return 0
}

# Function to create configuration file
create_config_file() {
    local config_file="$1"
    
    log_info "Creating configuration file: $config_file"
    
    mkdir -p "$(dirname "$config_file")"
    
    cat > "$config_file" << EOF
# AWS Service Monitor - Scheduled Monitoring Configuration
# Generated on $(date)

# Scheduling Configuration
SCHEDULE="$SCHEDULE"
OUTPUT_DIR="$OUTPUT_DIR"
LOG_DIR="$LOG_DIR"
ENABLE_ALERTS=$ENABLE_ALERTS
ENABLE_DASHBOARD=$ENABLE_DASHBOARD

# AWS Configuration
REGIONS="$REGIONS"
SERVICES="$SERVICES"
PROFILE="$PROFILE"

# Monitoring Options
INCLUDE_METRICS=true
PARALLEL_EXECUTION=true
MAX_RETRIES=3
TIMEOUT=300

# Retention Settings
LOG_RETENTION_DAYS=30
REPORT_RETENTION_DAYS=90

# Notification Settings
SLACK_NOTIFICATIONS=${SLACK_NOTIFICATIONS:-false}
EMAIL_NOTIFICATIONS=${EMAIL_NOTIFICATIONS:-false}
SNS_NOTIFICATIONS=${SNS_NOTIFICATIONS:-false}

# Performance Settings
MAX_CONCURRENT_REGIONS=5
MEMORY_LIMIT="2G"
CPU_LIMIT="2"

EOF
    
    if [ "$DRY_RUN" = false ]; then
        log_success "Configuration file created: $config_file"
    fi
}

# Function to create monitoring wrapper script
create_monitoring_script() {
    local script_path="$LOG_DIR/run_scheduled_monitoring.sh"
    
    log_info "Creating monitoring wrapper script: $script_path"
    
    mkdir -p "$(dirname "$script_path")"
    
    cat > "$script_path" << 'EOF'
#!/bin/bash
#
# Scheduled Monitoring Wrapper Script
# This script is executed by cron and handles logging, error handling, and cleanup
#

set -euo pipefail

# Load configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" > /dev/null && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." > /dev/null && pwd)"
CONFIG_FILE="$PROJECT_ROOT/config/monitoring_schedule.conf"

# Source configuration if it exists
if [ -f "$CONFIG_FILE" ]; then
    source "$CONFIG_FILE"
else
    echo "Configuration file not found: $CONFIG_FILE"
    exit 1
fi

# Set defaults
OUTPUT_DIR="${OUTPUT_DIR:-$PROJECT_ROOT/reports/scheduled}"
LOG_DIR="${LOG_DIR:-$PROJECT_ROOT/logs}"
PYTHON_CMD="${PYTHON_CMD:-python3}"
MAIN_SCRIPT="$PROJECT_ROOT/main.py"

# Create necessary directories
mkdir -p "$OUTPUT_DIR" "$LOG_DIR"

# Set up logging
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')
LOG_FILE="$LOG_DIR/monitoring_${TIMESTAMP}.log"
ERROR_LOG="$LOG_DIR/monitoring_errors.log"

# Function to log with timestamp
log_with_timestamp() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# Function to handle errors
handle_error() {
    local exit_code=$?
    local line_number=$1
    log_with_timestamp "ERROR: Script failed at line $line_number with exit code $exit_code"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERROR: Scheduled monitoring failed at line $line_number" >> "$ERROR_LOG"
    
    # Send failure notification if configured
    if [ "${ENABLE_ALERTS:-true}" = true ]; then
        send_failure_notification $exit_code $line_number
    fi
    
    exit $exit_code
}

# Set up error handling
trap 'handle_error $LINENO' ERR

# Function to send failure notification
send_failure_notification() {
    local exit_code=$1
    local line_number=$2
    
    # Try to send notification via Python alerting system
    if [ -f "$PROJECT_ROOT/reporting/alerting.py" ]; then
        $PYTHON_CMD - << PYTHON_EOF
import sys
sys.path.insert(0, '$PROJECT_ROOT')
from reporting.alerting import AlertingSystem
from utils import format_timestamp

alerting = AlertingSystem()
alert_data = {
    'summary': {
        'success_rate': 0.0,
        'total_services': 1,
        'failed_services': 1,
        'total_execution_time_seconds': 0
    },
    'service_results': {
        'scheduler': {
            'error': True,
            'error_type': 'SchedulingError',
            'error_message': f'Scheduled monitoring failed with exit code $exit_code at line $line_number',
            'timestamp': format_timestamp()
        }
    },
    'orchestrator_info': {
        'timestamp': format_timestamp(),
        'regions_monitored': ['scheduler'],
        'profile_used': '${PROFILE:-default}'
    }
}

try:
    alerting.analyze_and_alert(alert_data)
    print("Failure notification sent")
except Exception as e:
    print(f"Failed to send notification: {e}")
PYTHON_EOF
    fi
}

# Function to cleanup old files
cleanup_old_files() {
    local retention_days=${LOG_RETENTION_DAYS:-30}
    local report_retention_days=${REPORT_RETENTION_DAYS:-90}
    
    log_with_timestamp "Cleaning up files older than $retention_days days (logs) and $report_retention_days days (reports)"
    
    # Clean old log files
    find "$LOG_DIR" -name "monitoring_*.log" -type f -mtime +$retention_days -delete 2>/dev/null || true
    
    # Clean old report files
    find "$OUTPUT_DIR" -name "aws_monitor_report_*.json" -type f -mtime +$report_retention_days -delete 2>/dev/null || true
    find "$OUTPUT_DIR" -name "aws_monitor_report_*.html" -type f -mtime +$report_retention_days -delete 2>/dev/null || true
    find "$OUTPUT_DIR" -name "aws_dashboard_*.html" -type f -mtime +$report_retention_days -delete 2>/dev/null || true
}

# Main execution
main() {
    log_with_timestamp "Starting scheduled AWS monitoring"
    
    # Check if main script exists
    if [ ! -f "$MAIN_SCRIPT" ]; then
        log_with_timestamp "ERROR: Main script not found: $MAIN_SCRIPT"
        exit 1
    fi
    
    # Build monitoring arguments
    local args=(
        --output-dir "$OUTPUT_DIR"
        --output-format "all"
        --parallel
        --log-level INFO
    )
    
    if [ -n "${REGIONS:-}" ]; then
        args+=(--regions "$REGIONS")
    fi
    
    if [ -n "${SERVICES:-}" ]; then
        args+=(--service "$SERVICES")
    fi
    
    if [ -n "${PROFILE:-}" ]; then
        args+=(--profile "$PROFILE")
    fi
    
    if [ "${INCLUDE_METRICS:-true}" = true ]; then
        args+=(--include-metrics)
    fi
    
    # Change to project directory
    cd "$PROJECT_ROOT"
    
    # Load environment variables if .env file exists
    if [ -f ".env" ]; then
        set -a
        source .env
        set +a
    fi
    
    # Run monitoring
    log_with_timestamp "Executing: $PYTHON_CMD $MAIN_SCRIPT ${args[*]}"
    
    if $PYTHON_CMD "$MAIN_SCRIPT" "${args[@]}" >> "$LOG_FILE" 2>&1; then
        log_with_timestamp "Monitoring completed successfully"
        
        # Generate dashboard if enabled
        if [ "${ENABLE_DASHBOARD:-true}" = true ]; then
            generate_dashboard
        fi
        
        # Run alerts if enabled
        if [ "${ENABLE_ALERTS:-true}" = true ]; then
            run_alerting
        fi
        
        # Cleanup old files
        cleanup_old_files
        
        log_with_timestamp "Scheduled monitoring completed successfully"
        
    else
        log_with_timestamp "ERROR: Monitoring failed"
        exit 1
    fi
}

# Function to generate dashboard
generate_dashboard() {
    log_with_timestamp "Generating dashboard"
    
    # Find the most recent JSON report
    local latest_json
    latest_json=$(find "$OUTPUT_DIR" -name "aws_monitor_report_*.json" -type f -printf '%T@ %p\n' 2>/dev/null | sort -nr | head -1 | cut -d' ' -f2-)
    
    if [ -n "$latest_json" ] && [ -f "$latest_json" ]; then
        $PYTHON_CMD - << PYTHON_EOF
import sys
sys.path.insert(0, '$PROJECT_ROOT')

try:
    import json
    from reporting.dashboard_generator import DashboardGenerator
    
    # Load data
    with open('$latest_json', 'r') as f:
        data = json.load(f)
    
    # Generate dashboard
    generator = DashboardGenerator('$OUTPUT_DIR')
    dashboard_file = generator.generate_dashboard(
        data,
        template_type='comprehensive',
        title='AWS Service Monitor - Scheduled Report',
        include_cost_analysis=True,
        include_charts=True
    )
    
    print(f"Dashboard generated: {dashboard_file}")
    
except Exception as e:
    print(f"Failed to generate dashboard: {e}")
    sys.exit(1)
PYTHON_EOF
    else
        log_with_timestamp "No JSON report found for dashboard generation"
    fi
}

# Function to run alerting
run_alerting() {
    log_with_timestamp "Running alerting analysis"
    
    # Find the most recent JSON report
    local latest_json
    latest_json=$(find "$OUTPUT_DIR" -name "aws_monitor_report_*.json" -type f -printf '%T@ %p\n' 2>/dev/null | sort -nr | head -1 | cut -d' ' -f2-)
    
    if [ -n "$latest_json" ] && [ -f "$latest_json" ]; then
        $PYTHON_CMD - << PYTHON_EOF
import sys
sys.path.insert(0, '$PROJECT_ROOT')

try:
    import json
    from reporting.alerting import AlertingSystem
    
    # Load data
    with open('$latest_json', 'r') as f:
        data = json.load(f)
    
    # Run alerting
    alerting = AlertingSystem()
    alerts = alerting.analyze_and_alert(data)
    
    if alerts:
        print(f"Generated {len(alerts)} alerts")
        for alert in alerts:
            print(f"- {alert['title']} ({alert['severity']})")
    else:
        print("No alerts generated - all systems healthy")
    
except Exception as e:
    print(f"Failed to run alerting: {e}")
    sys.exit(1)
PYTHON_EOF
    else
        log_with_timestamp "No JSON report found for alerting analysis"
    fi
}

# Execute main function
main "$@"
EOF
    
    if [ "$DRY_RUN" = false ]; then
        chmod +x "$script_path"
        log_success "Monitoring wrapper script created: $script_path"
    fi
}

# Function to setup cron job
setup_cron() {
    local script_path="$LOG_DIR/run_scheduled_monitoring.sh"
    local cron_comment="# AWS Service Monitor - Scheduled Monitoring"
    
    log_section "Setting up cron job"
    
    # Check if cron job already exists
    if crontab -u "$CRON_USER" -l 2>/dev/null | grep -q "$script_path"; then
        log_warning "Cron job already exists for $CRON_USER"
        return 0
    fi
    
    # Create new cron job
    local cron_line="$SCHEDULE $script_path >> $LOG_DIR/cron.log 2>&1"
    
    if [ "$DRY_RUN" = true ]; then
        log_info "Would add cron job:"
        echo "  $cron_comment"
        echo "  $cron_line"
        return 0
    fi
    
    # Add to crontab
    (
        crontab -u "$CRON_USER" -l 2>/dev/null || true
        echo "$cron_comment"
        echo "$cron_line"
    ) | crontab -u "$CRON_USER" -
    
    log_success "Cron job added for user $CRON_USER"
    log_info "Schedule: $SCHEDULE"
    log_info "Script: $script_path"
}

# Function to remove cron job
remove_cron() {
    local script_path="$LOG_DIR/run_scheduled_monitoring.sh"
    
    log_section "Removing cron job"
    
    if [ "$DRY_RUN" = true ]; then
        log_info "Would remove cron job containing: $script_path"
        return 0
    fi
    
    # Remove cron job
    crontab -u "$CRON_USER" -l 2>/dev/null | grep -v "$script_path" | crontab -u "$CRON_USER" -
    
    log_success "Cron job removed for user $CRON_USER"
}

# Function to show status
show_status() {
    log_section "Scheduled Monitoring Status"
    
    # Check cron jobs
    local cron_jobs
    cron_jobs=$(crontab -u "$CRON_USER" -l 2>/dev/null | grep -E "(AWS Service Monitor|run_scheduled_monitoring)" || true)
    
    if [ -n "$cron_jobs" ]; then
        log_success "Scheduled monitoring is ACTIVE for user $CRON_USER"
        echo "Cron jobs:"
        echo "$cron_jobs" | sed 's/^/  /'
    else
        log_warning "No scheduled monitoring found for user $CRON_USER"
    fi
    
    # Check configuration file
    if [ -f "$DEFAULT_CONFIG_FILE" ]; then
        log_info "Configuration file exists: $DEFAULT_CONFIG_FILE"
        echo "Configuration:"
        grep -E "^(SCHEDULE|REGIONS|SERVICES|ENABLE_)" "$DEFAULT_CONFIG_FILE" 2>/dev/null | sed 's/^/  /' || true
    else
        log_warning "Configuration file not found: $DEFAULT_CONFIG_FILE"
    fi
    
    # Check recent logs
    if [ -d "$DEFAULT_LOG_DIR" ]; then
        local recent_logs
        recent_logs=$(find "$DEFAULT_LOG_DIR" -name "monitoring_*.log" -type f -mtime -1 2>/dev/null | wc -l)
        log_info "Recent monitoring logs (last 24h): $recent_logs"
    fi
    
    # Check recent reports
    if [ -d "$DEFAULT_OUTPUT_DIR" ]; then
        local recent_reports
        recent_reports=$(find "$DEFAULT_OUTPUT_DIR" -name "aws_monitor_report_*.json" -type f -mtime -1 2>/dev/null | wc -l)
        log_info "Recent reports generated (last 24h): $recent_reports"
    fi
}

# Function to run monitoring manually
run_monitoring() {
    log_section "Running Monitoring Manually"
    
    local script_path="$DEFAULT_LOG_DIR/run_scheduled_monitoring.sh"
    
    if [ ! -f "$script_path" ]; then
        log_error "Monitoring script not found: $script_path"
        log_info "Please run 'setup' first to create the monitoring script"
        exit 1
    fi
    
    log_info "Executing monitoring script: $script_path"
    
    if [ "$DRY_RUN" = true ]; then
        log_info "Would execute: $script_path"
        return 0
    fi
    
    bash "$script_path"
}

# Function to show logs
show_logs() {
    local log_files
    local lines=${1:-50}
    
    log_section "Recent Monitoring Logs (last $lines lines)"
    
    if [ ! -d "$DEFAULT_LOG_DIR" ]; then
        log_warning "Log directory not found: $DEFAULT_LOG_DIR"
        return 1
    fi
    
    # Find recent log files
    log_files=$(find "$DEFAULT_LOG_DIR" -name "monitoring_*.log" -type f -mtime -7 | sort -r | head -5)
    
    if [ -z "$log_files" ]; then
        log_warning "No recent log files found in $DEFAULT_LOG_DIR"
        return 1
    fi
    
    echo "Recent log files:"
    for log_file in $log_files; do
        echo "  $(basename "$log_file") ($(stat -c '%y' "$log_file"))"
    done
    
    echo
    echo "Latest log content:"
    echo "===================="
    
    # Show latest log
    local latest_log
    latest_log=$(echo "$log_files" | head -1)
    tail -n "$lines" "$latest_log" 2>/dev/null || log_error "Failed to read log file: $latest_log"
}

# Function to parse arguments
parse_arguments() {
    local command=""
    
    # Check if first argument is a command
    if [[ $# -gt 0 ]] && [[ "$1" =~ ^(setup|remove|status|run|logs)$ ]]; then
        command="$1"
        shift
    fi
    
    # Set defaults
    SCHEDULE="$DEFAULT_SCHEDULE"
    OUTPUT_DIR="$DEFAULT_OUTPUT_DIR"
    LOG_DIR="$DEFAULT_LOG_DIR"
    CONFIG_FILE="$DEFAULT_CONFIG_FILE"
    
    while [[ $# -gt 0 ]]; do
        case $1 in
            --schedule)
                SCHEDULE="$2"
                shift 2
                ;;
            --output-dir)
                OUTPUT_DIR="$2"
                shift 2
                ;;
            --log-dir)
                LOG_DIR="$2"
                shift 2
                ;;
            --config-file)
                CONFIG_FILE="$2"
                shift 2
                ;;
            --regions)
                REGIONS="$2"
                shift 2
                ;;
            --services)
                SERVICES="$2"
                shift 2
                ;;
            --profile)
                PROFILE="$2"
                shift 2
                ;;
            --no-alerts)
                ENABLE_ALERTS=false
                shift
                ;;
            --no-dashboard)
                ENABLE_DASHBOARD=false
                shift
                ;;
            --user)
                CRON_USER="$2"
                shift 2
                ;;
            --quiet)
                QUIET=true
                shift
                ;;
            --dry-run)
                DRY_RUN=true
                shift
                ;;
            --help|-h)
                usage
                exit 0
                ;;
            *)
                log_error "Unknown option: $1"
                usage
                exit 1
                ;;
        esac
    done
    
    # Execute command
    case $command in
        setup)
            setup_scheduled_monitoring
            ;;
        remove)
            remove_scheduled_monitoring
            ;;
        status)
            show_status
            ;;
        run)
            run_monitoring
            ;;
        logs)
            show_logs
            ;;
        "")
            log_error "No command specified"
            usage
            exit 1
            ;;
        *)
            log_error "Unknown command: $command"
            usage
            exit 1
            ;;
    esac
}

# Function to setup scheduled monitoring
setup_scheduled_monitoring() {
    log_section "Setting up Scheduled Monitoring"
    
    # Validate inputs
    if ! validate_cron_expression "$SCHEDULE"; then
        exit 1
    fi
    
    log_info "Configuration:"
    log_info "  Schedule: $SCHEDULE"
    log_info "  Output Directory: $OUTPUT_DIR"
    log_info "  Log Directory: $LOG_DIR"
    log_info "  Config File: $CONFIG_FILE"
    log_info "  Regions: ${REGIONS:-all}"
    log_info "  Services: ${SERVICES:-all}"
    log_info "  Profile: ${PROFILE:-default}"
    log_info "  Alerts Enabled: $ENABLE_ALERTS"
    log_info "  Dashboard Enabled: $ENABLE_DASHBOARD"
    log_info "  Cron User: $CRON_USER"
    
    if [ "$DRY_RUN" = true ]; then
        log_info "DRY RUN - No changes will be made"
    fi
    
    # Create directories
    if [ "$DRY_RUN" = false ]; then
        mkdir -p "$OUTPUT_DIR" "$LOG_DIR" "$(dirname "$CONFIG_FILE")"
    fi
    
    # Create configuration file
    create_config_file "$CONFIG_FILE"
    
    # Create monitoring wrapper script
    create_monitoring_script
    
    # Setup cron job
    setup_cron
    
    if [ "$DRY_RUN" = false ]; then
        log_success "Scheduled monitoring setup complete!"
        log_info "Monitoring will run according to schedule: $SCHEDULE"
        log_info "Reports will be saved to: $OUTPUT_DIR"
        log_info "Logs will be saved to: $LOG_DIR"
        log_info ""
        log_info "To check status: $0 status"
        log_info "To view logs: $0 logs"
        log_info "To test manually: $0 run"
    fi
}

# Function to remove scheduled monitoring
remove_scheduled_monitoring() {
    log_section "Removing Scheduled Monitoring"
    
    if [ "$DRY_RUN" = true ]; then
        log_info "DRY RUN - No changes will be made"
    fi
    
    # Remove cron job
    remove_cron
    
    if [ "$DRY_RUN" = false ]; then
        log_success "Scheduled monitoring removed"
        log_info "Configuration files and logs are preserved"
        log_info "To completely clean up, manually remove:"
        log_info "  - $CONFIG_FILE"
        log_info "  - $LOG_DIR"
        log_info "  - $OUTPUT_DIR"
    fi
}

# Main function
main() {
    # Check if running as root (generally not recommended for cron jobs)
    if [ "$EUID" -eq 0 ] && [ "$CRON_USER" = "root" ]; then
        log_warning "Running as root - consider using a dedicated user for monitoring"
    fi
    
    # Check dependencies
    if ! command -v "$PYTHON_CMD" &> /dev/null; then
        log_error "$PYTHON_CMD is not installed or not in PATH"
        exit 1
    fi
    
    if ! command -v crontab &> /dev/null; then
        log_error "crontab is not installed or not in PATH"
        exit 1
    fi
    
    # Parse arguments and execute
    parse_arguments "$@"
}

# Run main function
main "$@"
