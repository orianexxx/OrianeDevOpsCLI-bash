#!/bin/bash

# Common utility functions for operational scripts
# Source this file from all scripts to ensure consistency and avoid duplication
# Usage: source "$(dirname "${BASH_SOURCE[0]}")/utils/common.sh" || source "$(pwd)/scripts/utils/common.sh"

set -euo pipefail

# Color constants for better terminal output
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly PURPLE='\033[0;35m'
readonly CYAN='\033[0;36m'
readonly WHITE='\033[1;37m'
readonly NC='\033[0m' # No Color

# Global script directory (absolute path)
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# For AWS CLI structure, go up two more levels to get to the real project root
readonly PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
readonly UTILS_DIR="${SCRIPT_DIR}/utils"

# Logging functions
log() {
    local level="${1:-INFO}"
    local message="${2:-}"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    
    case "${level}" in
        "ERROR")
            echo -e "${RED}[${timestamp}] [ERROR] ${message}${NC}" >&2
            ;;
        "WARN"|"WARNING")
            echo -e "${YELLOW}[${timestamp}] [WARN] ${message}${NC}" >&2
            ;;
        "SUCCESS")
            echo -e "${GREEN}[${timestamp}] [SUCCESS] ${message}${NC}"
            ;;
        "INFO")
            echo -e "${BLUE}[${timestamp}] [INFO] ${message}${NC}"
            ;;
        "DEBUG")
            if [[ "${DEBUG:-}" == "true" ]]; then
                echo -e "${PURPLE}[${timestamp}] [DEBUG] ${message}${NC}" >&2
            fi
            ;;
        *)
            echo -e "${WHITE}[${timestamp}] ${level} ${message}${NC}"
            ;;
    esac
}

# Convenience logging functions
error() {
    log "ERROR" "$1"
}

warn() {
    log "WARN" "$1"
}

success() {
    log "SUCCESS" "$1"
}

info() {
    log "INFO" "$1"
}

debug() {
    log "DEBUG" "$1"
}

# Fatal error function - logs error and exits
fatal() {
    local message="${1:-Unknown error occurred}"
    local exit_code="${2:-1}"
    error "${message}"
    exit "${exit_code}"
}

# Load environment variables from .env files
load_env() {
    local env_file="${1:-${PROJECT_ROOT}/.env}"
    local required="${2:-false}"
    
    debug "Attempting to load environment from: ${env_file}"
    
    if [[ ! -f "${env_file}" ]]; then
        if [[ "${required}" == "true" ]]; then
            fatal "Required environment file not found: ${env_file}" 2
        else
            warn "Environment file not found (optional): ${env_file}"
            return 0
        fi
    fi
    
    # Check if file is readable
    if [[ ! -r "${env_file}" ]]; then
        fatal "Environment file is not readable: ${env_file}" 2
    fi
    
    # Load environment variables, ignoring comments and empty lines
    set -o allexport
    # shellcheck source=/dev/null
    source "${env_file}"
    set +o allexport
    
    success "Environment loaded from: ${env_file}"
}

# Load multiple environment files with fallback
load_env_cascade() {
    local files=("$@")
    local loaded=false
    
    for env_file in "${files[@]}"; do
        if [[ -f "${env_file}" && -r "${env_file}" ]]; then
            load_env "${env_file}" false
            loaded=true
        fi
    done
    
    if [[ "${loaded}" == "false" ]]; then
        warn "No environment files found in cascade: ${files[*]}"
    fi
}

# Load a chain of .env files with precedence (later files override earlier ones)
# Usage: load_env_chain /path/to/.env /path/to/.env.local /another/file
# This function is similar to load_env_cascade but will attempt to load every file
# provided, logging a warning for any that are missing. If a custom parse_env_file
# helper exists (declared elsewhere) it will be used for parsing; otherwise it
# falls back to load_env for compatibility.
load_env_chain() {
    local files=("$@")

    if [[ ${#files[@]} -eq 0 ]]; then
        warn "load_env_chain called with no files – nothing to do"
        return 0
    fi

    for env_file in "${files[@]}"; do
        if [[ -f "${env_file}" && -r "${env_file}" ]]; then
            # Prefer custom safe parser if available
            if declare -f parse_env_file >/dev/null; then
                debug "Parsing env file with parse_env_file: ${env_file}"
                parse_env_file "${env_file}"
            else
                debug "Loading env file with load_env: ${env_file}"
                # Use load_env without requiring the file (already checked exists)
                load_env "${env_file}" false
            fi
            success "Loaded env vars from: ${env_file}"
        else
            warn "Environment file not found (skipping): ${env_file}"
        fi
    done
}

# Check if required environment variables are set
require_env() {
    local vars=("$@")
    local missing=()
    
    for var in "${vars[@]}"; do
        if [[ -z "${!var:-}" ]]; then
            missing+=("${var}")
        fi
    done
    
    if [[ ${#missing[@]} -gt 0 ]]; then
        fatal "Required environment variables are not set: ${missing[*]}" 3
    fi
    
    debug "All required environment variables are set: ${vars[*]}"
}

# AWS CLI availability and authentication check
require_aws() {
    local profile="${AWS_PROFILE:-default}"
    
    debug "Checking AWS CLI availability and authentication"
    
    # Check if AWS CLI is installed
    if ! command -v aws >/dev/null 2>&1; then
        fatal "AWS CLI is not installed or not in PATH" 10
    fi
    
    # Check if AWS credentials are configured
    if ! aws sts get-caller-identity --profile "${profile}" >/dev/null 2>&1; then
        fatal "AWS credentials are not properly configured for profile: ${profile}" 11
    fi
    
    success "AWS CLI is available and authenticated (profile: ${profile})"
}

# Check if required commands are available
require_commands() {
    local commands=("$@")
    local missing=()
    
    for cmd in "${commands[@]}"; do
        if ! command -v "${cmd}" >/dev/null 2>&1; then
            missing+=("${cmd}")
        fi
    done
    
    if [[ ${#missing[@]} -gt 0 ]]; then
        fatal "Required commands are not available: ${missing[*]}" 20
    fi
    
    debug "All required commands are available: ${commands[*]}"
}

# User confirmation prompt
confirm() {
    local message="${1:-Are you sure?}"
    local default="${2:-n}"
    local response
    
    if [[ "${FORCE:-false}" == "true" ]] || [[ "${YES:-false}" == "true" ]]; then
        info "Auto-confirming: ${message}"
        return 0
    fi
    
    while true; do
        if [[ "${default}" == "y" ]]; then
            echo -ne "${CYAN}${message} [Y/n]: ${NC}"
        else
            echo -ne "${CYAN}${message} [y/N]: ${NC}"
        fi
        
        read -r response
        response=${response,,} # Convert to lowercase
        
        case "${response}" in
            "y"|"yes")
                return 0
                ;;
            "n"|"no")
                return 1
                ;;
            "")
                if [[ "${default}" == "y" ]]; then
                    return 0
                else
                    return 1
                fi
                ;;
            *)
                warn "Please answer yes (y) or no (n)"
                ;;
        esac
    done
}

# Confirm or exit
confirm_or_exit() {
    local message="${1:-Continue?}"
    local exit_code="${2:-130}"
    
    if ! confirm "${message}"; then
        info "Operation cancelled by user"
        exit "${exit_code}"
    fi
}

# Validate file exists and is readable
validate_file() {
    local file="${1}"
    local description="${2:-File}"
    
    if [[ ! -f "${file}" ]]; then
        fatal "${description} not found: ${file}" 30
    fi
    
    if [[ ! -r "${file}" ]]; then
        fatal "${description} is not readable: ${file}" 31
    fi
    
    debug "${description} validated: ${file}"
}

# Validate directory exists and is accessible
validate_directory() {
    local dir="${1}"
    local description="${2:-Directory}"
    
    if [[ ! -d "${dir}" ]]; then
        fatal "${description} not found: ${dir}" 32
    fi
    
    if [[ ! -r "${dir}" ]]; then
        fatal "${description} is not readable: ${dir}" 33
    fi
    
    debug "${description} validated: ${dir}"
}

# Create directory with proper permissions
ensure_directory() {
    local dir="${1}"
    local mode="${2:-755}"
    
    if [[ ! -d "${dir}" ]]; then
        debug "Creating directory: ${dir}"
        mkdir -p "${dir}"
        chmod "${mode}" "${dir}"
        success "Created directory: ${dir}"
    else
        debug "Directory already exists: ${dir}"
    fi
}

# Safe file backup
backup_file() {
    local file="${1}"
    local backup_suffix="${2:-.bak}"
    local timestamp=$(date '+%Y%m%d_%H%M%S')
    local backup_file="${file}${backup_suffix}.${timestamp}"
    
    if [[ -f "${file}" ]]; then
        debug "Creating backup: ${backup_file}"
        cp "${file}" "${backup_file}"
        success "Backup created: ${backup_file}"
        echo "${backup_file}"
    else
        debug "No file to backup: ${file}"
    fi
}

# Execute command with retry logic
retry() {
    local max_attempts="${1}"
    local delay="${2}"
    shift 2
    local cmd=("$@")
    local attempt=1
    
    while [[ ${attempt} -le ${max_attempts} ]]; do
        debug "Attempt ${attempt}/${max_attempts}: ${cmd[*]}"
        
        if "${cmd[@]}"; then
            success "Command succeeded on attempt ${attempt}: ${cmd[*]}"
            return 0
        else
            local exit_code=$?
            warn "Command failed on attempt ${attempt}/${max_attempts}: ${cmd[*]}"
            
            if [[ ${attempt} -lt ${max_attempts} ]]; then
                info "Retrying in ${delay} seconds..."
                sleep "${delay}"
            fi
            
            ((attempt++))
        fi
    done
    
    fatal "Command failed after ${max_attempts} attempts: ${cmd[*]}" ${exit_code}
}

# Get absolute path (cross-platform compatible)
get_absolute_path() {
    local path="${1}"
    
    if [[ "${path}" = /* ]]; then
        echo "${path}"
    else
        echo "$(pwd)/${path}"
    fi
}

# Progress indicator for long-running operations
show_progress() {
    local pid="${1}"
    local message="${2:-Processing}"
    local spin='|/-\'
    local i=0
    
    info "${message}..."
    
    while kill -0 "${pid}" 2>/dev/null; do
        i=$(( (i+1) %4 ))
        printf "\r${CYAN}${message}... ${spin:$i:1}${NC}"
        sleep 0.2
    done
    
    printf "\r${message}... Done\n"
}

# Parse command line arguments
parse_args() {
    local args=("$@")
    
    for arg in "${args[@]}"; do
        case "${arg}" in
            --force|-f)
                export FORCE=true
                debug "Force mode enabled"
                ;;
            --yes|-y)
                export YES=true
                debug "Auto-confirm mode enabled"
                ;;
            --debug|-d)
                export DEBUG=true
                debug "Debug mode enabled"
                ;;
            --help|-h)
                if declare -f usage >/dev/null; then
                    usage
                    exit 0
                else
                    info "Help function not available"
                    exit 0
                fi
                ;;
            *)
                # Handle script-specific arguments
                debug "Unhandled argument: ${arg}"
                ;;
        esac
    done
}

# Cleanup function for trap handling
cleanup() {
    local exit_code=$?
    debug "Cleanup function called with exit code: ${exit_code}"
    
    # Kill background processes
    jobs -p | xargs -r kill 2>/dev/null || true
    
    # Custom cleanup if function exists
    if declare -f custom_cleanup >/dev/null; then
        debug "Executing custom cleanup"
        custom_cleanup
    fi
    
    if [[ ${exit_code} -ne 0 ]]; then
        error "Script exited with error code: ${exit_code}"
    else
        debug "Script completed successfully"
    fi
}

# Set up signal handlers
setup_trap_handlers() {
    trap cleanup EXIT
    trap 'fatal "Script interrupted by user" 130' INT TERM
}

# Print script header information
print_header() {
    local script_name="${1:-$(basename "${0}")}"
    local description="${2:-}"
    
    echo -e "${WHITE}"
    echo "=============================================="
    echo "  ${script_name}"
    if [[ -n "${description}" ]]; then
        echo "  ${description}"
    fi
    echo "  Started: $(date)"
    echo "  PWD: $(pwd)"
    echo "=============================================="
    echo -e "${NC}"
}

# Validate script is being run from correct directory
validate_project_root() {
    # Skip validation for AWS CLI or if running in installed environment
    if [[ -f "${PROJECT_ROOT}/aws/oriane-aws-cli" ]] || [[ -f "${PROJECT_ROOT}/oriane-aws-cli.sh" ]]; then
        debug "Running in installed environment or AWS CLI; skipping project root validation"
        return
    fi

    local required_files=(".env" "scripts" "README.md")
    local missing=()
    
    for file in "${required_files[@]}"; do
        if [[ ! -e "${PROJECT_ROOT}/${file}" ]]; then
            missing+=("${file}")
        fi
    done
    
    if [[ ${#missing[@]} -gt 0 ]]; then
        fatal "Script must be run from project root. Missing: ${missing[*]}" 40
    fi
    
    debug "Project root validated: ${PROJECT_ROOT}"
}

# Initialize common script setup
init_script() {
    local script_name="${1:-$(basename "${0}")}"
    local description="${2:-}"
    local require_project_root="${3:-true}"
    
    # Set up signal handlers
    setup_trap_handlers
    
    # Print header
    print_header "${script_name}" "${description}"
    
    # Validate project structure if required
    if [[ "${require_project_root}" == "true" ]]; then
        validate_project_root
    fi
    
    # Load environment with cascade fallback
    # First try current working directory, then project root
    load_env_cascade "$(pwd)/.env.local" "$(pwd)/.env" "${PROJECT_ROOT}/.env.local" "${PROJECT_ROOT}/.env"
    
    info "Script initialization complete"
}

# Export all functions
export -f log error warn success info debug fatal
export -f load_env load_env_cascade load_env_chain require_env
export -f require_aws require_commands
export -f confirm confirm_or_exit
export -f validate_file validate_directory ensure_directory
export -f backup_file retry get_absolute_path show_progress
export -f parse_args cleanup setup_trap_handlers
export -f print_header validate_project_root init_script

# Export constants
export RED GREEN YELLOW BLUE PURPLE CYAN WHITE NC
export SCRIPT_DIR PROJECT_ROOT UTILS_DIR

debug "Common utilities loaded successfully"
