#!/bin/bash
#
# Generate AWS Service Monitor Reports Script
# Creates formatted reports from existing monitoring data or runs fresh monitoring.
#

set -euo pipefail

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" > /dev/null && pwd)"
PYTHON_CMD="python3"
MAIN_SCRIPT="${SCRIPT_DIR}/main.py"
VENV_NAME="aws-monitor-env"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m' # No Color

# Default configuration
DEFAULT_OUTPUT_DIR="reports"
DEFAULT_FORMAT="all"
DEFAULT_INPUT_DIR="reports"

# Global variables
OUTPUT_DIR=""
INPUT_FILE=""
INPUT_DIR=""
FORMAT=""
TEMPLATE=""
FRESH_RUN=false
OPEN_REPORT=false
REGIONS=""
PROFILE=""
SERVICES=""
TITLE=""
QUIET=false
NON_INTERACTIVE=false
JSON_OUTPUT=false
EXIT_CODES=false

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
AWS Service Monitor - Report Generation Script

Usage: $0 [MODE] [OPTIONS]

Modes:
    generate                Generate reports from existing data (default)
    fresh                   Run fresh monitoring and generate reports
    convert                 Convert existing JSON to different formats
    merge                   Merge multiple report files

Options:
    --input-file FILE       Input file to process (JSON format)
    --input-dir DIR         Directory containing report files (default: $DEFAULT_INPUT_DIR)
    --output-dir DIR        Output directory for reports (default: $DEFAULT_OUTPUT_DIR)
    --format FORMAT         Output format: json, csv, html, pdf, all (default: $DEFAULT_FORMAT)
    --template TEMPLATE     HTML template: default, detailed, summary
    --title TITLE           Custom report title
    --open                  Open generated HTML report in browser
    --quiet                 Suppress non-essential output
    --non-interactive       Run in non-interactive mode for automation
    --json-output           Output status in JSON format for programmatic consumption
    --exit-codes            Enable proper exit codes for CI/CD integration

Fresh Mode Options:
    --regions REGIONS       Comma-separated list of AWS regions
    --profile PROFILE       AWS profile to use
    --services SERVICES     Specific services to monitor (comma-separated)

Examples:
    $0                                          # Generate reports from latest data
    $0 --format html --open                    # Generate HTML and open in browser
    $0 fresh --services lambda,ec2             # Fresh monitoring of specific services
    $0 convert --input-file data.json          # Convert JSON to all formats
    $0 --input-dir old_reports --format pdf    # Generate PDF from old reports
    $0 --template detailed --title "Production Monitor"  # Custom template and title

Available Formats:
    json    - JSON format (raw data)
    csv     - CSV format (tabular data)
    html    - HTML format (web report)
    pdf     - PDF format (requires wkhtmltopdf)
    all     - Generate all formats

HTML Templates:
    default - Standard report layout
    detailed - Comprehensive with charts
    summary - Executive summary format

EOF
}

# Function to validate environment
validate_environment() {
    log_section "Environment Validation"
    
    # Check if in project directory
    if [ ! -f "$MAIN_SCRIPT" ]; then
        log_error "Main script not found: $MAIN_SCRIPT"
        log_error "Please run this script from the project root directory"
        exit 1
    fi
    
    # Check virtual environment and activate if available
    if [ -d "$VENV_NAME" ]; then
        log_info "Activating virtual environment: $VENV_NAME"
        source "$VENV_NAME/bin/activate"
    fi
    
    # Check Python
    if ! command -v $PYTHON_CMD &> /dev/null; then
        log_error "$PYTHON_CMD is not installed or not in PATH"
        exit 1
    fi
    
    # Load environment variables
    if [ -f "$SCRIPT_DIR/config/.env" ]; then
        set -a
        source "$SCRIPT_DIR/config/.env"
        set +a
        log_info "Environment variables loaded"
    fi
    
    log_success "Environment validation completed"
}

# Function to find latest report file
find_latest_report() {
    local search_dir="${INPUT_DIR:-$DEFAULT_INPUT_DIR}"
    
    if [ ! -d "$search_dir" ]; then
        log_warning "Reports directory not found: $search_dir"
        return 1
    fi
    
    # Find the most recent JSON report
    local latest_file
    latest_file=$(find "$search_dir" -name "aws_monitor_report_*.json" -type f -printf '%T@ %p\n' 2>/dev/null | sort -nr | head -1 | cut -d' ' -f2-)
    
    if [ -n "$latest_file" ] && [ -f "$latest_file" ]; then
        echo "$latest_file"
        return 0
    else
        log_warning "No JSON report files found in $search_dir"
        return 1
    fi
}

# Function to run fresh monitoring
run_fresh_monitoring() {
    log_section "Running Fresh Monitoring"
    
    local args=()
    
    # Build monitoring arguments
    if [ -n "$REGIONS" ]; then
        args+=(--regions "$REGIONS")
    fi
    
    if [ -n "$PROFILE" ]; then
        args+=(--profile "$PROFILE")
    fi
    
    if [ -n "$SERVICES" ]; then
        args+=(--service "$SERVICES")
    fi
    
    args+=(--output-dir "${OUTPUT_DIR:-$DEFAULT_OUTPUT_DIR}")
    args+=(--output-format json)  # Always generate JSON for processing
    args+=(--parallel)
    
    log_info "Running: $PYTHON_CMD $MAIN_SCRIPT ${args[*]}"
    
    if $PYTHON_CMD "$MAIN_SCRIPT" "${args[@]}"; then
        log_success "Fresh monitoring completed"
        
        # Find the generated JSON file
        local json_file
        json_file=$(find "${OUTPUT_DIR:-$DEFAULT_OUTPUT_DIR}" -name "aws_monitor_report_*.json" -type f -printf '%T@ %p\n' 2>/dev/null | sort -nr | head -1 | cut -d' ' -f2-)
        
        if [ -n "$json_file" ]; then
            INPUT_FILE="$json_file"
            log_info "Using generated file: $INPUT_FILE"
            return 0
        else
            log_error "No JSON file generated"
            return 1
        fi
    else
        log_error "Fresh monitoring failed"
        return 1
    fi
}

# Function to generate HTML report with template
generate_html_report() {
    local input_file="$1"
    local output_file="$2"
    local template_type="${TEMPLATE:-default}"
    local report_title="${TITLE:-AWS Service Monitor Report}"
    
    log_info "Generating HTML report with $template_type template"
    
    # Create a Python script to generate the HTML report
    cat > "${SCRIPT_DIR}/temp_report_generator.py" << 'EOF'
import json
import sys
import os
from datetime import datetime
from pathlib import Path

def load_data(file_path):
    """Load JSON data from file."""
    try:
        with open(file_path, 'r') as f:
            return json.load(f)
    except Exception as e:
        print(f"Error loading data: {e}")
        sys.exit(1)

def generate_html_report(data, output_file, template_type, title):
    """Generate HTML report based on template type."""
    
    # Base HTML structure
    html_head = f"""
    <!DOCTYPE html>
    <html lang="en">
    <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>{title}</title>
        <style>
            body {{ font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; margin: 0; padding: 20px; background-color: #f5f5f5; }}
            .container {{ max-width: 1200px; margin: 0 auto; background-color: white; border-radius: 8px; box-shadow: 0 2px 10px rgba(0,0,0,0.1); }}
            .header {{ background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); color: white; padding: 30px; border-radius: 8px 8px 0 0; }}
            .header h1 {{ margin: 0; font-size: 2.5em; }}
            .header .meta {{ margin-top: 10px; opacity: 0.9; }}
            .content {{ padding: 30px; }}
            .summary-grid {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(200px, 1fr)); gap: 20px; margin-bottom: 30px; }}
            .metric-card {{ background: #f8f9fa; padding: 20px; border-radius: 8px; border-left: 4px solid #667eea; }}
            .metric-value {{ font-size: 2em; font-weight: bold; color: #333; }}
            .metric-label {{ color: #666; margin-top: 5px; }}
            .service-section {{ margin: 30px 0; }}
            .service-header {{ background: #e9ecef; padding: 15px; border-radius: 8px 8px 0 0; border-left: 4px solid #28a745; }}
            .service-content {{ background: white; border: 1px solid #dee2e6; border-top: none; border-radius: 0 0 8px 8px; padding: 20px; }}
            .status-success {{ color: #28a745; font-weight: bold; }}
            .status-error {{ color: #dc3545; font-weight: bold; }}
            .json-data {{ background: #f8f9fa; padding: 15px; border-radius: 4px; overflow-x: auto; font-family: monospace; font-size: 0.9em; }}
            .chart-placeholder {{ background: #e9ecef; height: 200px; display: flex; align-items: center; justify-content: center; border-radius: 8px; color: #6c757d; }}
        </style>
    </head>
    <body>
    """
    
    # Generate content based on template type
    if template_type == "summary":
        content = generate_summary_template(data)
    elif template_type == "detailed":
        content = generate_detailed_template(data)
    else:  # default
        content = generate_default_template(data)
    
    html_footer = """
        </div>
    </body>
    </html>
    """
    
    full_html = html_head + content + html_footer
    
    # Write to file
    os.makedirs(os.path.dirname(output_file) if os.path.dirname(output_file) else '.', exist_ok=True)
    with open(output_file, 'w', encoding='utf-8') as f:
        f.write(full_html)

def generate_default_template(data):
    """Generate default template content."""
    orchestrator_info = data.get('orchestrator_info', {})
    summary = data.get('summary', {})
    service_results = data.get('service_results', {})
    
    content = f"""
    <div class="container">
        <div class="header">
            <h1>AWS Service Monitor Report</h1>
            <div class="meta">
                <div>Generated: {orchestrator_info.get('timestamp', 'Unknown')}</div>
                <div>Regions: {', '.join(orchestrator_info.get('regions_monitored', []))}</div>
                <div>Profile: {orchestrator_info.get('profile_used', 'default')}</div>
            </div>
        </div>
        
        <div class="content">
            <div class="summary-grid">
                <div class="metric-card">
                    <div class="metric-value">{summary.get('total_services', 0)}</div>
                    <div class="metric-label">Total Services</div>
                </div>
                <div class="metric-card">
                    <div class="metric-value">{summary.get('successful_services', 0)}</div>
                    <div class="metric-label">Successful</div>
                </div>
                <div class="metric-card">
                    <div class="metric-value">{summary.get('failed_services', 0)}</div>
                    <div class="metric-label">Failed</div>
                </div>
                <div class="metric-card">
                    <div class="metric-value">{summary.get('success_rate', 0):.1f}%</div>
                    <div class="metric-label">Success Rate</div>
                </div>
            </div>
    """
    
    # Add service details
    for service, result in service_results.items():
        is_error = 'error' in result
        status_class = 'status-error' if is_error else 'status-success'
        status_text = 'Failed' if is_error else 'Success'
        
        content += f"""
            <div class="service-section">
                <div class="service-header">
                    <h3>{service.upper()} Monitor - <span class="{status_class}">{status_text}</span></h3>
                </div>
                <div class="service-content">
                    <div class="json-data">{json.dumps(result, indent=2, default=str)}</div>
                </div>
            </div>
        """
    
    content += """
        </div>
    """
    
    return content

def generate_summary_template(data):
    """Generate executive summary template."""
    summary = data.get('summary', {})
    orchestrator_info = data.get('orchestrator_info', {})
    
    return f"""
    <div class="container">
        <div class="header">
            <h1>AWS Monitor Executive Summary</h1>
            <div class="meta">Generated: {orchestrator_info.get('timestamp', 'Unknown')}</div>
        </div>
        
        <div class="content">
            <div class="summary-grid">
                <div class="metric-card">
                    <div class="metric-value">{summary.get('success_rate', 0):.1f}%</div>
                    <div class="metric-label">Overall Health</div>
                </div>
                <div class="metric-card">
                    <div class="metric-value">{summary.get('total_services', 0)}</div>
                    <div class="metric-label">Services Monitored</div>
                </div>
                <div class="metric-card">
                    <div class="metric-value">{len(orchestrator_info.get('regions_monitored', []))}</div>
                    <div class="metric-label">Regions</div>
                </div>
            </div>
            
            <div class="service-section">
                <div class="service-header">
                    <h3>Service Status Summary</h3>
                </div>
                <div class="service-content">
                    <p><strong>Successful Services:</strong> {', '.join(summary.get('successful_service_list', []))}</p>
                    <p><strong>Failed Services:</strong> {', '.join(summary.get('failed_service_list', []))}</p>
                </div>
            </div>
        </div>
    """

def generate_detailed_template(data):
    """Generate detailed template with charts."""
    content = generate_default_template(data)
    
    # Add chart placeholder
    chart_section = """
            <div class="service-section">
                <div class="service-header">
                    <h3>Performance Charts</h3>
                </div>
                <div class="service-content">
                    <div class="chart-placeholder">
                        Charts would be rendered here with a JavaScript library like Chart.js
                    </div>
                </div>
            </div>
    """
    
    # Insert chart section before the closing content div
    content = content.replace('</div>\n    ', chart_section + '</div>\n    ')
    
    return content

if __name__ == "__main__":
    if len(sys.argv) < 3:
        print("Usage: python temp_report_generator.py <input_file> <output_file> [template] [title]")
        sys.exit(1)
    
    input_file = sys.argv[1]
    output_file = sys.argv[2]
    template_type = sys.argv[3] if len(sys.argv) > 3 else "default"
    title = sys.argv[4] if len(sys.argv) > 4 else "AWS Service Monitor Report"
    
    data = load_data(input_file)
    generate_html_report(data, output_file, template_type, title)
    print(f"HTML report generated: {output_file}")
EOF
    
    # Run the Python script
    if $PYTHON_CMD "${SCRIPT_DIR}/temp_report_generator.py" "$input_file" "$output_file" "$template_type" "$report_title"; then
        # Clean up temporary script
        rm -f "${SCRIPT_DIR}/temp_report_generator.py"
        return 0
    else
        # Clean up temporary script
        rm -f "${SCRIPT_DIR}/temp_report_generator.py"
        return 1
    fi
}

# Function to convert JSON to CSV
convert_to_csv() {
    local input_file="$1"
    local output_file="$2"
    
    log_info "Converting to CSV format"
    
    # Create Python script for CSV conversion
    cat > "${SCRIPT_DIR}/temp_csv_converter.py" << 'EOF'
import json
import csv
import sys
from pathlib import Path

def convert_to_csv(input_file, output_file):
    """Convert JSON monitoring data to CSV."""
    try:
        with open(input_file, 'r') as f:
            data = json.load(f)
        
        service_results = data.get('service_results', {})
        
        # Prepare CSV data
        csv_data = []
        for service, result in service_results.items():
            row = {
                'service': service,
                'status': 'failed' if 'error' in result else 'success',
                'timestamp': result.get('timestamp', ''),
            }
            
            if 'error' in result:
                row['error_type'] = result.get('error_type', 'unknown')
                row['error_message'] = result.get('error_message', 'unknown')
            else:
                row['message'] = result.get('message', 'success')
            
            csv_data.append(row)
        
        # Write CSV
        Path(output_file).parent.mkdir(parents=True, exist_ok=True)
        with open(output_file, 'w', newline='', encoding='utf-8') as f:
            if csv_data:
                fieldnames = csv_data[0].keys()
                writer = csv.DictWriter(f, fieldnames=fieldnames)
                writer.writeheader()
                writer.writerows(csv_data)
        
        print(f"CSV file generated: {output_file}")
        return True
        
    except Exception as e:
        print(f"Error converting to CSV: {e}")
        return False

if __name__ == "__main__":
    if len(sys.argv) != 3:
        print("Usage: python temp_csv_converter.py <input_file> <output_file>")
        sys.exit(1)
    
    success = convert_to_csv(sys.argv[1], sys.argv[2])
    sys.exit(0 if success else 1)
EOF
    
    if $PYTHON_CMD "${SCRIPT_DIR}/temp_csv_converter.py" "$input_file" "$output_file"; then
        rm -f "${SCRIPT_DIR}/temp_csv_converter.py"
        return 0
    else
        rm -f "${SCRIPT_DIR}/temp_csv_converter.py"
        return 1
    fi
}

# Function to generate reports
generate_reports() {
    local input_file="$1"
    local output_dir="${OUTPUT_DIR:-$DEFAULT_OUTPUT_DIR}"
    local format="${FORMAT:-$DEFAULT_FORMAT}"
    
    log_section "Generating Reports"
    
    if [ ! -f "$input_file" ]; then
        log_error "Input file not found: $input_file"
        return 1
    fi
    
    # Create output directory
    mkdir -p "$output_dir"
    
    # Generate timestamp for output files
    local timestamp=$(date +%Y%m%d_%H%M%S)
    local reports_generated=()
    
    # Generate based on format
    if [ "$format" = "all" ] || [ "$format" = "json" ]; then
        local json_output="$output_dir/aws_monitor_report_${timestamp}.json"
        cp "$input_file" "$json_output"
        log_success "JSON report: $json_output"
        reports_generated+=("$json_output")
    fi
    
    if [ "$format" = "all" ] || [ "$format" = "csv" ]; then
        local csv_output="$output_dir/aws_monitor_report_${timestamp}.csv"
        if convert_to_csv "$input_file" "$csv_output"; then
            log_success "CSV report: $csv_output"
            reports_generated+=("$csv_output")
        fi
    fi
    
    if [ "$format" = "all" ] || [ "$format" = "html" ]; then
        local html_output="$output_dir/aws_monitor_report_${timestamp}.html"
        if generate_html_report "$input_file" "$html_output"; then
            log_success "HTML report: $html_output"
            reports_generated+=("$html_output")
            
            # Open in browser if requested
            if [ "$OPEN_REPORT" = true ]; then
                log_info "Opening HTML report in browser"
                if command -v xdg-open &> /dev/null; then
                    xdg-open "$html_output"
                elif command -v open &> /dev/null; then
                    open "$html_output"
                else
                    log_warning "Could not open browser. Report available at: $html_output"
                fi
            fi
        fi
    fi
    
    if [ "$format" = "pdf" ]; then
        log_warning "PDF generation requires wkhtmltopdf - not implemented in this version"
    fi
    
    # Summary
    if [ ${#reports_generated[@]} -gt 0 ]; then
        log_report "Generated ${#reports_generated[@]} report(s):"
        for report in "${reports_generated[@]}"; do
            echo "  - $report"
        done
        return 0
    else
        log_error "No reports generated"
        return 1
    fi
}

# Function to parse arguments
parse_arguments() {
    local mode="generate"
    
    # Check if first argument is a mode
    if [[ $# -gt 0 ]] && [[ "$1" =~ ^(generate|fresh|convert|merge)$ ]]; then
        mode="$1"
        shift
    fi
    
    while [[ $# -gt 0 ]]; do
        case $1 in
            --input-file)
                INPUT_FILE="$2"
                shift 2
                ;;
            --input-dir)
                INPUT_DIR="$2"
                shift 2
                ;;
            --output-dir)
                OUTPUT_DIR="$2"
                shift 2
                ;;
            --format)
                FORMAT="$2"
                shift 2
                ;;
            --template)
                TEMPLATE="$2"
                shift 2
                ;;
            --title)
                TITLE="$2"
                shift 2
                ;;
            --regions)
                REGIONS="$2"
                shift 2
                ;;
            --profile)
                PROFILE="$2"
                shift 2
                ;;
            --services)
                SERVICES="$2"
                shift 2
                ;;
            --open)
                OPEN_REPORT=true
                shift
                ;;
            --quiet)
                QUIET=true
                shift
                ;;
            --non-interactive)
                NON_INTERACTIVE=true
                shift
                ;;
            --json-output)
                JSON_OUTPUT=true
                shift
                ;;
            --exit-codes)
                EXIT_CODES=true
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
    
    # Set mode-specific flags
    case $mode in
        fresh)
            FRESH_RUN=true
            ;;
        generate)
            FRESH_RUN=false
            ;;
        convert)
            FRESH_RUN=false
            ;;
        merge)
            log_error "Merge mode not implemented yet"
            exit 1
            ;;
    esac
}

# Main function
main() {
    log_section "AWS Service Monitor - Report Generator"
    
    # Parse arguments
    parse_arguments "$@"
    
    # Validate environment
    validate_environment
    
    # Determine input file
    local input_file="$INPUT_FILE"
    
    if [ "$FRESH_RUN" = true ]; then
        # Run fresh monitoring
        if ! run_fresh_monitoring; then
            log_error "Fresh monitoring failed"
            exit 1
        fi
    else
        # Find input file if not specified
        if [ -z "$input_file" ]; then
            if ! input_file=$(find_latest_report); then
                log_error "No input file specified and no recent reports found"
                log_info "Run with 'fresh' mode to generate new monitoring data"
                exit 1
            fi
            log_info "Using latest report: $input_file"
        fi
    fi
    
    # Generate reports
    if generate_reports "$input_file"; then
        log_success "Report generation completed successfully"
        exit 0
    else
        log_error "Report generation failed"
        exit 1
    fi
}

# Run main function
main "$@"
