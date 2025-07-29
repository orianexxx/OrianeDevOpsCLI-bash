# Common Utilities Library

This directory contains the `common.sh` utility library that provides standardized functions for all operational scripts in the project. The library enforces absolute path handling and provides consistent logging, error handling, and environment management.

## Quick Start

Source the utilities at the beginning of any operational script:

```bash
#!/bin/bash

# Source common utilities
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/utils/common.sh"

# Use init_script for standard setup
init_script "My Script" "Script description"

# Your script logic here...
main() {
    info "Script started"
    # ... your code ...
    success "Script completed"
}

main "$@"
```

## Available Functions

### Logging Functions

- `log(level, message)` - Generic logging with timestamp
- `info(message)` - Info level logging (blue)
- `success(message)` - Success logging (green)
- `warn(message)` - Warning logging (yellow)
- `error(message)` - Error logging (red)
- `debug(message)` - Debug logging (purple, only shown when DEBUG=true)
- `fatal(message, [exit_code])` - Error logging with exit (default exit code: 1)

### Environment Management

- `load_env([file], [required])` - Load environment from .env file
- `load_env_cascade(files...)` - Load multiple .env files with fallback
- `require_env(vars...)` - Validate required environment variables are set

### Dependency Checking

- `require_aws([profile])` - Validate AWS CLI and authentication
- `require_commands(commands...)` - Validate required commands are available

### User Interaction

- `confirm(message, [default])` - Interactive confirmation prompt
- `confirm_or_exit(message, [exit_code])` - Confirm or exit script

### File/Directory Operations

- `validate_file(file, [description])` - Validate file exists and is readable
- `validate_directory(dir, [description])` - Validate directory exists and is accessible
- `ensure_directory(dir, [mode])` - Create directory if it doesn't exist
- `backup_file(file, [suffix])` - Create timestamped backup of file
- `get_absolute_path(path)` - Convert relative path to absolute

### Error Handling & Utilities

- `retry(max_attempts, delay, command...)` - Execute command with retry logic
- `show_progress(pid, [message])` - Show spinner while background process runs
- `parse_args(args...)` - Parse common command line arguments (--force, --yes, --debug, --help)
- `setup_trap_handlers()` - Set up EXIT, INT, TERM signal handlers
- `cleanup()` - Default cleanup function (can be extended with custom_cleanup)

### Script Initialization

- `init_script(name, [description], [require_project_root])` - Complete script initialization
- `print_header(name, [description])` - Print formatted script header
- `validate_project_root()` - Validate script is run from correct directory

## Environment Variables

The library recognizes these environment variables:

- `DEBUG` - Enable debug output when set to "true"
- `FORCE` - Skip confirmation prompts when set to "true"
- `YES` - Auto-confirm all prompts when set to "true"
- `AWS_PROFILE` - AWS profile to use (default: "default")

## Global Constants

- `PROJECT_ROOT` - Absolute path to project root directory
- `SCRIPT_DIR` - Absolute path to scripts directory
- `UTILS_DIR` - Absolute path to utils directory
- Color constants: `RED`, `GREEN`, `YELLOW`, `BLUE`, `PURPLE`, `CYAN`, `WHITE`, `NC`

## Command Line Arguments

The `parse_args()` function handles these standard arguments:

- `--force`, `-f` - Set FORCE=true, skip confirmations
- `--yes`, `-y` - Set YES=true, auto-confirm prompts
- `--debug`, `-d` - Set DEBUG=true, enable debug output
- `--help`, `-h` - Call usage() function if it exists

## Best Practices

1. **Always use absolute paths** - The library provides constants and functions to ensure absolute path usage
2. **Initialize with init_script()** - Use this function for consistent script setup
3. **Handle errors gracefully** - Use `fatal()` for critical errors, `retry()` for transient failures
4. **Provide user feedback** - Use appropriate logging levels and confirmation prompts
5. **Clean up resources** - Implement `custom_cleanup()` function if needed
6. **Document your script** - Provide a `usage()` function for --help support

## Error Exit Codes

The library uses standardized exit codes:

- `1` - General fatal error
- `2` - Environment file issues
- `3` - Missing required environment variables
- `10-11` - AWS CLI issues
- `20` - Missing required commands
- `30-33` - File/directory validation errors
- `40` - Project root validation errors
- `130` - User cancellation

## Example Usage

See `scripts/example-operation.sh` for a complete example demonstrating all features.

```bash
# Run the example script
./scripts/example-operation.sh --help
./scripts/example-operation.sh --debug --force
```
