#!/bin/bash

# ================================================================
#              RETRO INTERACTIVE PROMPTS UTILITY MODULE
# ================================================================
# Provides retro-themed interactive prompts and dialog functions
# for consistent user experience across all AWS operation scripts

# Import retro styling
RETRO_PROMPTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${RETRO_PROMPTS_DIR}/retro-style.sh"

# ================================================================
# RETRO CONFIRMATION PROMPTS
# ================================================================

# Enhanced retro confirmation prompt with styling
retro_confirm() {
    local message="${1:-Are you sure?}"
    local default="${2:-n}"
    local style="${3:-banner}"
    local response
    
    # Skip in auto-confirm modes
    if [[ "${FORCE:-false}" == "true" ]] || [[ "${YES:-false}" == "true" ]]; then
        case "$style" in
            "banner")
                retro_banner "AUTO CONFIRMED" "$message"
                ;;
            "simple")
                printf "${RETRO_GREEN_PHOSPHOR}✓ AUTO CONFIRMED:${RETRO_RESET} ${RETRO_WHITE}%s${RETRO_RESET}\n" "$message"
                ;;
        esac
        return 0
    fi
    
    # Display styled prompt based on style type
    case "$style" in
        "banner")
            echo
            retro_box_border 60 "CONFIRMATION REQUIRED"
            retro_center_text "$message" 60 "$RETRO_WHITE"
            retro_box_border 60
            echo
            ;;
        "box")
            echo
            retro_shadow_box "$message" 50
            echo
            ;;
        "simple")
            printf "\n${RETRO_CYAN}${RETRO_BOLD}► CONFIRM:${RETRO_RESET} ${RETRO_WHITE}%s${RETRO_RESET}\n\n" "$message"
            ;;
    esac
    
    while true; do
        if [[ "$default" == "y" ]]; then
            printf "${RETRO_AMBER}${RETRO_BOLD}[Y/n]:${RETRO_RESET} "
        else
            printf "${RETRO_AMBER}${RETRO_BOLD}[y/N]:${RETRO_RESET} "
        fi
        
        read -r response
        response=${response,,} # Convert to lowercase
        
        case "$response" in
            "y"|"yes")
                printf "${RETRO_GREEN_PHOSPHOR}✓ CONFIRMED${RETRO_RESET}\n\n"
                return 0
                ;;
            "n"|"no")
                printf "${RETRO_ORANGE}✗ CANCELLED${RETRO_RESET}\n\n"
                return 1
                ;;
            "")
                if [[ "$default" == "y" ]]; then
                    printf "${RETRO_GREEN_PHOSPHOR}✓ CONFIRMED (default)${RETRO_RESET}\n\n"
                    return 0
                else
                    printf "${RETRO_ORANGE}✗ CANCELLED (default)${RETRO_RESET}\n\n"
                    return 1
                fi
                ;;
            *)
                printf "${RETRO_AMBER}${RETRO_BLINK}Please answer yes (y) or no (n)${RETRO_RESET}\n"
                ;;
        esac
    done
}

# Danger confirmation with extra visual emphasis
retro_danger_confirm() {
    local message="${1:-This operation is potentially dangerous!}"
    local confirmation_word="${2:-CONFIRM}"
    local response
    
    echo
    retro_double_line_border 70 "$RETRO_AMBER"
    retro_center_text "⚠️  DANGER ZONE  ⚠️" 70 "$RETRO_BOLD$RETRO_AMBER"
    retro_center_text "$message" 70 "$RETRO_WHITE"
    retro_double_line_border 70 "$RETRO_AMBER"
    echo
    
    printf "${RETRO_AMBER}Type ${RETRO_BOLD}'%s'${RETRO_RESET}${RETRO_AMBER} to proceed: ${RETRO_RESET}" "$confirmation_word"
    read -r response
    
    if [[ "$response" == "$confirmation_word" ]]; then
        printf "${RETRO_GREEN_PHOSPHOR}✓ DANGER OPERATION CONFIRMED${RETRO_RESET}\n\n"
        return 0
    else
        printf "${RETRO_ORANGE}✗ DANGER OPERATION CANCELLED${RETRO_RESET}\n\n"
        return 1
    fi
}

# Multiple choice confirmation
retro_choice_confirm() {
    local prompt="$1"
    shift
    local choices=("$@")
    local i=1
    
    echo
    retro_banner "SELECT OPTION" "$prompt"
    
    for choice in "${choices[@]}"; do
        retro_menu_item "$choice" "normal" "$i"
        ((i++))
    done
    
    echo
    while true; do
        printf "${RETRO_CYAN}Select option (1-${#choices[@]}): ${RETRO_RESET}"
        read -r response
        
        if [[ "$response" =~ ^[0-9]+$ ]] && [[ "$response" -ge 1 ]] && [[ "$response" -le "${#choices[@]}" ]]; then
            printf "${RETRO_GREEN_PHOSPHOR}✓ Selected: ${choices[$((response-1))]}${RETRO_RESET}\n\n"
            echo "${choices[$((response-1))]}"
            return 0
        else
            printf "${RETRO_AMBER}Invalid selection. Please enter a number between 1 and ${#choices[@]}${RETRO_RESET}\n"
        fi
    done
}

# ================================================================
# RETRO INPUT PROMPTS
# ================================================================

# Styled text input with validation
retro_input() {
    local prompt="$1"
    local default="${2:-}"
    local validator="${3:-}"
    local required="${4:-false}"
    local response
    
    while true; do
        if [[ -n "$default" ]]; then
            printf "${RETRO_CYAN}${RETRO_BOLD}► %s${RETRO_RESET} ${RETRO_DIM}[default: %s]${RETRO_RESET}: " "$prompt" "$default"
        else
            printf "${RETRO_CYAN}${RETRO_BOLD}► %s${RETRO_RESET}: " "$prompt"
        fi
        
        read -r response
        
        # Use default if empty response
        if [[ -z "$response" && -n "$default" ]]; then
            response="$default"
        fi
        
        # Check if required
        if [[ "$required" == "true" && -z "$response" ]]; then
            printf "${RETRO_AMBER}This field is required. Please enter a value.${RETRO_RESET}\n"
            continue
        fi
        
        # Apply validator if provided
        if [[ -n "$validator" && -n "$response" ]]; then
            if ! eval "$validator" "$response"; then
                printf "${RETRO_AMBER}Invalid input. Please try again.${RETRO_RESET}\n"
                continue
            fi
        fi
        
        break
    done
    
    echo "$response"
}

# Password input with masking
retro_password() {
    local prompt="${1:-Enter password}"
    local confirm="${2:-false}"
    local password
    local confirm_password
    
    while true; do
        printf "${RETRO_CYAN}${RETRO_BOLD}► %s${RETRO_RESET}: " "$prompt"
        read -s password
        echo
        
        if [[ "$confirm" == "true" ]]; then
            printf "${RETRO_CYAN}${RETRO_BOLD}► Confirm password${RETRO_RESET}: "
            read -s confirm_password
            echo
            
            if [[ "$password" != "$confirm_password" ]]; then
                printf "${RETRO_AMBER}Passwords do not match. Please try again.${RETRO_RESET}\n"
                continue
            fi
        fi
        
        if [[ -z "$password" ]]; then
            printf "${RETRO_AMBER}Password cannot be empty. Please try again.${RETRO_RESET}\n"
            continue
        fi
        
        break
    done
    
    printf "${RETRO_GREEN_PHOSPHOR}✓ Password accepted${RETRO_RESET}\n"
    echo "$password"
}

# Multi-line input with retro styling
retro_multiline_input() {
    local prompt="$1"
    local end_marker="${2:-END}"
    
    echo
    retro_box_border 50 "MULTI-LINE INPUT"
    printf "${RETRO_WHITE}%s${RETRO_RESET}\n" "$prompt"
    printf "${RETRO_DIM}Enter text (type '%s' on a new line to finish):${RETRO_RESET}\n" "$end_marker"
    retro_box_border 50
    echo
    
    local content=""
    local line
    
    while IFS= read -r line; do
        if [[ "$line" == "$end_marker" ]]; then
            break
        fi
        content="${content}${line}\n"
    done
    
    printf "${RETRO_GREEN_PHOSPHOR}✓ Input captured${RETRO_RESET}\n\n"
    echo -e "$content"
}

# ================================================================
# RETRO FILE/PATH PROMPTS
# ================================================================

# File selection prompt with validation
retro_file_prompt() {
    local prompt="$1"
    local default="${2:-}"
    local must_exist="${3:-true}"
    local file_path
    
    while true; do
        file_path=$(retro_input "$prompt" "$default" "" "true")
        
        if [[ "$must_exist" == "true" ]]; then
            if [[ -f "$file_path" ]]; then
                printf "${RETRO_GREEN_PHOSPHOR}✓ File found: %s${RETRO_RESET}\n" "$file_path"
                break
            else
                printf "${RETRO_AMBER}File not found: %s${RETRO_RESET}\n" "$file_path"
                continue
            fi
        else
            break
        fi
    done
    
    echo "$file_path"
}

# Directory selection prompt with validation
retro_directory_prompt() {
    local prompt="$1"
    local default="${2:-}"
    local must_exist="${3:-true}"
    local create_if_missing="${4:-false}"
    local dir_path
    
    while true; do
        dir_path=$(retro_input "$prompt" "$default" "" "true")
        
        if [[ "$must_exist" == "true" ]]; then
            if [[ -d "$dir_path" ]]; then
                printf "${RETRO_GREEN_PHOSPHOR}✓ Directory found: %s${RETRO_RESET}\n" "$dir_path"
                break
            elif [[ "$create_if_missing" == "true" ]]; then
                if retro_confirm "Directory does not exist. Create it?" "y" "simple"; then
                    mkdir -p "$dir_path"
                    printf "${RETRO_GREEN_PHOSPHOR}✓ Directory created: %s${RETRO_RESET}\n" "$dir_path"
                    break
                fi
            else
                printf "${RETRO_AMBER}Directory not found: %s${RETRO_RESET}\n" "$dir_path"
                continue
            fi
        else
            break
        fi
    done
    
    echo "$dir_path"
}

# ================================================================
# EXPORT FUNCTIONS
# ================================================================

# Export all retro prompt functions
export -f retro_confirm
export -f retro_danger_confirm
export -f retro_choice_confirm
export -f retro_input
export -f retro_password
export -f retro_multiline_input
export -f retro_file_prompt
export -f retro_directory_prompt
