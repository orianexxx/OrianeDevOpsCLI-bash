#!/bin/bash
#
# Comprehensive Reporting and Alerting Script for AWS Service Monitor
# Integrates all reporting features: dashboards, alerts, exports, and historical analysis
#

set -euo pipefail

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" > /dev/null && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." > /dev/null && pwd)"
PYTHON_CMD="python3"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m' # No Color

# Default configuration
DEFAULT_OUTPUT_DIR="$PROJECT_ROOT/reports/comprehensive"
DEFAULT_FORMATS="json,html,csv,pdf"
DEFAULT_DASHBOARD_TYPE="comprehensive"

# Global variables
OUTPUT_DIR=""
FORMATS=""
DASHBOARD_TYPE=""
INCLUDE_COST_ANALYSIS=true
INCLUDE_HISTORICAL=true
INCLUDE_ALERTS=true
SEND_NOTIFICATIONS=false
INPUT_FILE=""
GENERATE_FRESH=false
REGIONS=""
SERVICES=""
PROFILE=""
QUIET=false
OPEN_DASHBOARD=false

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

log_report() {
    echo -e "${MAGENTA}[REPORT]${NC} $1"
}

# Function to show usage
usage() {
    cat << EOF
AWS Service Monitor - Comprehensive Reporting and Alerting

Usage: $0 [OPTIONS]

Options:
    --input-file FILE          Use existing monitoring data file (JSON format)
    --output-dir DIR           Output directory for all reports (default: $DEFAULT_OUTPUT_DIR)
    --formats FORMATS          Export formats: json,html,csv,pdf,excel (default: $DEFAULT_FORMATS)
    --dashboard-type TYPE      Dashboard type: comprehensive, summary, detailed (default: $DEFAULT_DASHBOARD_TYPE)
    --no-cost-analysis         Disable cost analysis
    --no-historical            Disable historical analysis
    --no-alerts                Disable alerting analysis
    --send-notifications       Send alert notifications
    --generate-fresh           Generate fresh monitoring data
    --regions REGIONS          AWS regions for fresh monitoring
    --services SERVICES        AWS services for fresh monitoring
    --profile PROFILE          AWS profile for fresh monitoring
    --open-dashboard           Open generated dashboard in browser
    --quiet                    Suppress non-essential output
    --help                     Show this help message

Examples:
    $0                                                      # Generate reports from latest data
    $0 --generate-fresh                                     # Run fresh monitoring and generate reports
    $0 --input-file reports/aws_monitor_report_*.json      # Use specific input file
    $0 --formats html,pdf --open-dashboard                 # Generate HTML and PDF, open dashboard
    $0 --generate-fresh --send-notifications               # Fresh monitoring with notifications
    $0 --dashboard-type summary --no-cost-analysis         # Summary dashboard without cost analysis

Report Features:
    • Interactive HTML dashboards with charts and cost analysis
    • Multi-format exports (JSON, CSV, Excel, PDF, Markdown)
    • Threshold-based alerting with multiple notification channels
    • Historical trend analysis and performance comparison
    • Automated email, Slack, SNS, and Teams notifications
    • Cost optimization recommendations
    • Service reliability tracking

EOF
}

# Function to validate environment
validate_environment() {
    log_section "Environment Validation"
    
    # Check if in project directory
    if [ ! -f "$PROJECT_ROOT/main.py" ]; then
        log_error "Main script not found. Please run from project root directory."
        exit 1
    fi
    
    # Check Python
    if ! command -v $PYTHON_CMD &> /dev/null; then
        log_error "$PYTHON_CMD is not installed or not in PATH"
        exit 1
    fi
    
    # Check Python modules availability
    $PYTHON_CMD - << 'PYTHON_EOF'
import sys
sys.path.insert(0, '.')

required_modules = [
    ('reporting.dashboard_generator', 'DashboardGenerator'),
    ('reporting.alerting', 'AlertingSystem'),
    ('reporting.export_manager', 'ExportManager'),
    ('reporting.historical_analyzer', 'HistoricalAnalyzer'),
]

missing_modules = []
for module_name, class_name in required_modules:
    try:
        module = __import__(module_name, fromlist=[class_name])
        getattr(module, class_name)
    except (ImportError, AttributeError) as e:
        missing_modules.append(f"{module_name}.{class_name}: {str(e)}")

if missing_modules:
    print("Missing required modules:")
    for module in missing_modules:
        print(f"  - {module}")
    sys.exit(1)
else:
    print("All required modules are available")
PYTHON_EOF
    
    if [ $? -ne 0 ]; then
        log_error "Required Python modules are not available"
        exit 1
    fi
    
    # Load environment variables
    if [ -f "$PROJECT_ROOT/.env" ]; then
        set -a
        source "$PROJECT_ROOT/.env"
        set +a
        log_info "Environment variables loaded"
    fi
    
    log_success "Environment validation completed"
}

# Function to find latest monitoring data
find_latest_data() {
    local search_dirs=("$PROJECT_ROOT/reports" "$PROJECT_ROOT/reports/scheduled" "$DEFAULT_OUTPUT_DIR")
    
    log_info "Searching for latest monitoring data..."
    
    for dir in "${search_dirs[@]}"; do
        if [ -d "$dir" ]; then
            local latest_file
            latest_file=$(find "$dir" -name "aws_monitor_report_*.json" -type f -printf '%T@ %p\n' 2>/dev/null | sort -nr | head -1 | cut -d' ' -f2-)
            
            if [ -n "$latest_file" ] && [ -f "$latest_file" ]; then
                echo "$latest_file"
                return 0
            fi
        fi
    done
    
    log_warning "No existing monitoring data found"
    return 1
}

# Function to generate fresh monitoring data
generate_fresh_data() {
    log_section "Generating Fresh Monitoring Data"
    
    local args=(
        --output-dir "$OUTPUT_DIR"
        --output-format "json"
        --parallel
        --log-level "INFO"
    )
    
    if [ -n "$REGIONS" ]; then
        args+=(--regions "$REGIONS")
    fi
    
    if [ -n "$SERVICES" ]; then
        args+=(--service "$SERVICES")
    fi
    
    if [ -n "$PROFILE" ]; then
        args+=(--profile "$PROFILE")
    fi
    
    log_info "Running fresh monitoring with args: ${args[*]}"
    
    cd "$PROJECT_ROOT"
    
    if $PYTHON_CMD main.py "${args[@]}"; then
        log_success "Fresh monitoring data generated"
        
        # Find the generated JSON file
        local json_file
        json_file=$(find "$OUTPUT_DIR" -name "aws_monitor_report_*.json" -type f -printf '%T@ %p\n' 2>/dev/null | sort -nr | head -1 | cut -d' ' -f2-)
        
        if [ -n "$json_file" ]; then
            INPUT_FILE="$json_file"
            log_info "Using generated file: $INPUT_FILE"
        else
            log_error "No JSON file was generated"
            exit 1
        fi
    else
        log_error "Fresh monitoring failed"
        exit 1
    fi
}

# Function to generate comprehensive reports
generate_comprehensive_reports() {
    log_section "Generating Comprehensive Reports"
    
    local input_file="$1"
    local timestamp=$(date '+%Y%m%d_%H%M%S')
    
    log_info "Input file: $input_file"
    log_info "Output directory: $OUTPUT_DIR"
    log_info "Formats: $FORMATS"
    
    # Create comprehensive reporting script
    $PYTHON_CMD - << PYTHON_EOF
import sys
import json
import os
from pathlib import Path
from typing import Dict, List, Any

# Add project root to path
sys.path.insert(0, '$PROJECT_ROOT')

from reporting.dashboard_generator import DashboardGenerator
from reporting.export_manager import ExportManager, ExportOptions
from reporting.alerting import AlertingSystem
from reporting.historical_analyzer import HistoricalAnalyzer
from utils import format_timestamp

def main():
    print("Starting comprehensive report generation...")
    
    # Load monitoring data
    try:
        with open('$input_file', 'r') as f:
            data = json.load(f)
        print(f"Loaded monitoring data with {len(data.get('service_results', {}))} services")
    except Exception as e:
        print(f"Error loading input file: {e}")
        return False
    
    # Initialize components
    output_dir = '$OUTPUT_DIR'
    Path(output_dir).mkdir(parents=True, exist_ok=True)
    
    dashboard_generator = DashboardGenerator(output_dir)
    export_manager = ExportManager(output_dir)
    alerting_system = AlertingSystem()
    historical_analyzer = HistoricalAnalyzer(f"{output_dir}/historical")
    
    results = {
        'timestamp': format_timestamp(),
        'reports_generated': [],
        'alerts_generated': [],
        'historical_analysis': None,
        'dashboard_path': None
    }
    
    try:
        # 1. Generate HTML Dashboard
        print("\n1. Generating interactive HTML dashboard...")
        dashboard_path = dashboard_generator.generate_dashboard(
            data,
            template_type='$DASHBOARD_TYPE',
            title=f'AWS Service Monitor - Comprehensive Report ({format_timestamp()})',
            include_cost_analysis=$INCLUDE_COST_ANALYSIS,
            include_charts=True
        )
        results['dashboard_path'] = dashboard_path
        print(f"✓ Dashboard generated: {dashboard_path}")
        
        # 2. Generate Multi-format Exports
        print("\n2. Generating multi-format exports...")
        export_options = ExportOptions(
            include_metadata=True,
            include_raw_data=False,
            include_charts=True,
            include_recommendations=True,
            compress_output=False,
            custom_title="AWS Service Monitor - Comprehensive Report"
        )
        
        formats = [f.strip() for f in '$FORMATS'.split(',')]
        export_results = export_manager.batch_export(
            data, 
            formats, 
            base_filename=f"aws_monitor_comprehensive_$timestamp",
            options=export_options
        )
        
        for format_name, file_path in export_results.items():
            if not file_path.startswith('ERROR'):
                results['reports_generated'].append({
                    'format': format_name,
                    'path': file_path
                })
                print(f"✓ {format_name.upper()} report: {file_path}")
            else:
                print(f"✗ {format_name.upper()} export failed: {file_path}")
        
        # 3. Alerting Analysis
        if $INCLUDE_ALERTS:
            print("\n3. Running alerting analysis...")
            alerts = alerting_system.analyze_and_alert(data)
            results['alerts_generated'] = alerts
            
            if alerts:
                print(f"✓ Generated {len(alerts)} alerts:")
                for alert in alerts:
                    severity_icon = {
                        'critical': '🔴',
                        'warning': '🟡', 
                        'info': '🔵'
                    }.get(alert.get('severity', 'info'), '⚪')
                    print(f"  {severity_icon} {alert['title']} ({alert['severity']})")
            else:
                print("✓ No alerts - all systems healthy")
        
        # 4. Historical Analysis
        if $INCLUDE_HISTORICAL:
            print("\n4. Performing historical analysis...")
            
            # Store current data for historical tracking
            record_id = historical_analyzer.store_monitoring_data(data)
            print(f"✓ Stored monitoring data with ID: {record_id}")
            
            # Generate historical report
            historical_report = historical_analyzer.generate_historical_report(days=30)
            results['historical_analysis'] = historical_report
            
            # Export historical report
            historical_file = f"{output_dir}/historical_analysis_$timestamp.json"
            with open(historical_file, 'w') as f:
                json.dump(historical_report, f, indent=2, default=str)
            
            results['reports_generated'].append({
                'format': 'historical_json',
                'path': historical_file
            })
            
            print(f"✓ Historical analysis completed")
            
            # Show key insights
            insights = historical_report.get('key_insights', [])
            if insights:
                print("  Key Insights:")
                for insight in insights[:3]:
                    print(f"    • {insight}")
        
        # 5. Generate Summary Report
        print("\n5. Generating execution summary...")
        summary_file = f"{output_dir}/execution_summary_$timestamp.json"
        with open(summary_file, 'w') as f:
            json.dump(results, f, indent=2, default=str)
        
        print(f"✓ Execution summary saved: {summary_file}")
        
        # 6. Send Notifications (if enabled)
        if $SEND_NOTIFICATIONS and results['alerts_generated']:
            print("\n6. Sending notifications...")
            try:
                # Notifications are already sent by alerting_system.analyze_and_alert()
                print("✓ Notifications sent through configured channels")
            except Exception as e:
                print(f"✗ Notification sending failed: {e}")
        
        print(f"\n📊 Report generation completed successfully!")
        print(f"📁 Output directory: {output_dir}")
        print(f"📈 Dashboard: {dashboard_path}")
        print(f"📧 Alerts generated: {len(results['alerts_generated'])}")
        print(f"📄 Reports generated: {len(results['reports_generated'])}")
        
        return True
        
    except Exception as e:
        print(f"Error during report generation: {e}")
        import traceback
        traceback.print_exc()
        return False

if __name__ == "__main__":
    success = main()
    exit(0 if success else 1)
PYTHON_EOF
    
    if [ $? -eq 0 ]; then
        log_success "Comprehensive reports generated successfully"
        
        # Open dashboard if requested
        if [ "$OPEN_DASHBOARD" = true ]; then
            open_dashboard
        fi
        
        return 0
    else
        log_error "Report generation failed"
        return 1
    fi
}

# Function to open dashboard in browser
open_dashboard() {
    log_info "Opening dashboard in browser..."
    
    # Find the most recent HTML dashboard
    local dashboard_file
    dashboard_file=$(find "$OUTPUT_DIR" -name "aws_dashboard_*.html" -type f -printf '%T@ %p\n' 2>/dev/null | sort -nr | head -1 | cut -d' ' -f2-)
    
    if [ -n "$dashboard_file" ] && [ -f "$dashboard_file" ]; then
        if command -v xdg-open &> /dev/null; then
            xdg-open "$dashboard_file"
        elif command -v open &> /dev/null; then
            open "$dashboard_file"
        elif command -v start &> /dev/null; then
            start "$dashboard_file"
        else
            log_warning "Could not open browser automatically. Dashboard available at: $dashboard_file"
        fi
    else
        log_warning "Dashboard file not found"
    fi
}

# Function to show summary of generated reports
show_reports_summary() {
    log_section "Generated Reports Summary"
    
    if [ ! -d "$OUTPUT_DIR" ]; then
        log_warning "Output directory not found: $OUTPUT_DIR"
        return 1
    fi
    
    # Find all generated files
    local report_files
    report_files=$(find "$OUTPUT_DIR" -type f -newer "$OUTPUT_DIR" -o -name "*$(date +%Y%m%d)*" 2>/dev/null | sort)
    
    if [ -z "$report_files" ]; then
        log_warning "No recent reports found in $OUTPUT_DIR"
        return 1
    fi
    
    echo "Generated files:"
    while IFS= read -r file; do
        local filename=$(basename "$file")
        local size=$(du -h "$file" 2>/dev/null | cut -f1)
        local modified=$(stat -c '%y' "$file" 2>/dev/null | cut -d' ' -f1,2 | cut -d'.' -f1)
        
        echo "  📄 $filename ($size) - $modified"
    done <<< "$report_files"
    
    # Show dashboard URL if available
    local dashboard_file
    dashboard_file=$(echo "$report_files" | grep "\.html$" | head -1)
    if [ -n "$dashboard_file" ]; then
        echo
        log_report "Dashboard URL: file://$dashboard_file"
    fi
}

# Function to parse arguments
parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --input-file)
                INPUT_FILE="$2"
                shift 2
                ;;
            --output-dir)
                OUTPUT_DIR="$2"
                shift 2
                ;;
            --formats)
                FORMATS="$2"
                shift 2
                ;;
            --dashboard-type)
                DASHBOARD_TYPE="$2"
                shift 2
                ;;
            --no-cost-analysis)
                INCLUDE_COST_ANALYSIS=false
                shift
                ;;
            --no-historical)
                INCLUDE_HISTORICAL=false
                shift
                ;;
            --no-alerts)
                INCLUDE_ALERTS=false
                shift
                ;;
            --send-notifications)
                SEND_NOTIFICATIONS=true
                shift
                ;;
            --generate-fresh)
                GENERATE_FRESH=true
                shift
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
            --open-dashboard)
                OPEN_DASHBOARD=true
                shift
                ;;
            --quiet)
                QUIET=true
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
    
    # Set defaults
    OUTPUT_DIR="${OUTPUT_DIR:-$DEFAULT_OUTPUT_DIR}"
    FORMATS="${FORMATS:-$DEFAULT_FORMATS}"
    DASHBOARD_TYPE="${DASHBOARD_TYPE:-$DEFAULT_DASHBOARD_TYPE}"
}

# Main function
main() {
    log_section "AWS Service Monitor - Comprehensive Reporting"
    
    # Parse arguments
    parse_arguments "$@"
    
    # Validate environment
    validate_environment
    
    # Create output directory
    mkdir -p "$OUTPUT_DIR"
    
    # Determine input file
    if [ "$GENERATE_FRESH" = true ]; then
        generate_fresh_data
    elif [ -n "$INPUT_FILE" ]; then
        if [ ! -f "$INPUT_FILE" ]; then
            log_error "Input file not found: $INPUT_FILE"
            exit 1
        fi
    else
        if ! INPUT_FILE=$(find_latest_data); then
            log_error "No monitoring data found. Use --generate-fresh or --input-file"
            exit 1
        fi
        log_info "Using latest data file: $INPUT_FILE"
    fi
    
    # Generate comprehensive reports
    if generate_comprehensive_reports "$INPUT_FILE"; then
        # Show summary
        show_reports_summary
        
        log_success "🎉 Comprehensive reporting completed successfully!"
        log_info "All reports and dashboards are available in: $OUTPUT_DIR"
    else
        log_error "Report generation failed"
        exit 1
    fi
}

# Run main function
main "$@"
