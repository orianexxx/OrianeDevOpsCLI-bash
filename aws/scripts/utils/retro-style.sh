#!/bin/bash

# ================================================================
#                    RETRO STYLING UTILITY MODULE
# ================================================================
# Provides retro-themed styling functions for terminal interfaces

# Retro Color Scheme Constants
export RETRO_AMBER='\033[38;2;255;191;0m'
export RETRO_GREEN_PHOSPHOR='\033[38;2;0;255;0m'
export RETRO_CYAN='\033[38;2;0;255;255m'
export RETRO_MAGENTA='\033[38;2;255;0;255m'
export RETRO_ORANGE='\033[38;2;255;165;0m'
export RETRO_LIME='\033[38;2;50;205;50m'
export RETRO_YELLOW='\033[38;2;255;255;0m'
export RETRO_RED='\033[38;2;255;0;0m'
export RETRO_WHITE='\033[38;2;255;255;255m'
export RETRO_GRAY='\033[38;2;128;128;128m'
export RETRO_BLACK='\033[38;2;0;0;0m'
export RETRO_RESET='\033[0m'
export RETRO_BOLD='\033[1m'
export RETRO_DIM='\033[2m'
export RETRO_BLINK='\033[5m'

# ASCII Art Border Drawing Functions
retro_box_border() {
    local width=${1:-40}
    local title="${2:-}"
    local border_char="${3:-+}"
    
    # Top border
    printf "${RETRO_AMBER}${border_char}"
    for ((i=1; i<width-1; i++)); do printf "-"; done
    printf "${border_char}${RETRO_RESET}\n"
    
    # Title line if provided
    if [[ -n "$title" ]]; then
        local title_len=${#title}
        local padding=$(( (width - title_len - 2) / 2 ))
        printf "${RETRO_AMBER}|${RETRO_RESET}"
        printf "%*s" $padding ""
        printf "${RETRO_BOLD}${RETRO_WHITE}%s${RETRO_RESET}" "$title"
        printf "%*s" $(( width - title_len - padding - 2 )) ""
        printf "${RETRO_AMBER}|${RETRO_RESET}\n"
    fi
    
    # Bottom border
    printf "${RETRO_AMBER}${border_char}"
    for ((i=1; i<width-1; i++)); do printf "-"; done
    printf "${border_char}${RETRO_RESET}\n"
}

retro_double_line_border() {
    local width=${1:-40}
    local color=${2:-$RETRO_GREEN_PHOSPHOR}
    
    printf "${color}"
    for ((i=0; i<width; i++)); do printf "="; done
    printf "${RETRO_RESET}\n"
}

retro_shadow_box() {
    local text="$1"
    local width=${2:-30}
    
    # Main box
    printf "${RETRO_CYAN}┌"
    for ((i=0; i<width-2; i++)); do printf "─"; done
    printf "┐${RETRO_RESET}\n"
    
    printf "${RETRO_CYAN}│${RETRO_WHITE} %-*s ${RETRO_CYAN}│${RETRO_RESET}\n" $((width-4)) "$text"
    
    printf "${RETRO_CYAN}└"
    for ((i=0; i<width-2; i++)); do printf "─"; done
    printf "┘${RETRO_RESET}\n"
    
    # Shadow effect
    printf "${RETRO_GRAY}"
    for ((i=0; i<width; i++)); do printf "▄"; done
    printf "${RETRO_RESET}\n"
}

# Retro Text Formatting Functions
retro_center_text() {
    local text="$1"
    local width=${2:-$(tput cols 2>/dev/null || echo 80)}
    local color="${3:-$RETRO_WHITE}"
    
    local text_len=${#text}
    local padding=$(( (width - text_len) / 2 ))
    
    printf "%*s${color}%s${RETRO_RESET}%*s\n" $padding "" "$text" $padding ""
}

retro_padded_text() {
    local text="$1"
    local padding_char="${2:-*}"
    local color="${3:-$RETRO_AMBER}"
    
    printf "${color}${padding_char}${padding_char}${padding_char} %s ${padding_char}${padding_char}${padding_char}${RETRO_RESET}\n" "$text"
}

retro_vintage_text() {
    local text="$1"
    local style="${2:-glow}"
    
    case "$style" in
        "glow")
            printf "${RETRO_BLINK}${RETRO_AMBER}%s${RETRO_RESET}\n" "$text"
            ;;
        "neon")
            printf "${RETRO_BOLD}${RETRO_GREEN_PHOSPHOR}%s${RETRO_RESET}\n" "$text"
            ;;
        "classic")
            printf "${RETRO_DIM}${RETRO_WHITE}%s${RETRO_RESET}\n" "$text"
            ;;
        *)
            printf "${RETRO_AMBER}%s${RETRO_RESET}\n" "$text"
            ;;
    esac
}

# Retro Menu Item Formatting
retro_menu_item() {
    local text="$1"
    local state="${2:-normal}"
    local index="${3:-}"
    
    case "$state" in
        "selected")
            printf "${RETRO_GREEN_PHOSPHOR}${RETRO_BOLD}► %s${RETRO_RESET}\n" "$text"
            ;;
        "disabled")
            printf "${RETRO_GRAY}  %s${RETRO_RESET}\n" "$text"
            ;;
        "highlighted")
            printf "${RETRO_CYAN}» %s${RETRO_RESET}\n" "$text"
            ;;
        *)
            if [[ -n "$index" ]]; then
                printf "${RETRO_WHITE}%s. %s${RETRO_RESET}\n" "$index" "$text"
            else
                printf "  %s\n" "$text"
            fi
            ;;
    esac
}

retro_checkbox_item() {
    local text="$1"
    local state="${2:-unchecked}"
    
    case "$state" in
        "checked")
            printf "${RETRO_GREEN_PHOSPHOR}[${RETRO_BOLD}X${RETRO_RESET}${RETRO_GREEN_PHOSPHOR}] %s${RETRO_RESET}\n" "$text"
            ;;
        "partial")
            printf "${RETRO_ORANGE}[${RETRO_BOLD}~${RETRO_RESET}${RETRO_ORANGE}] %s${RETRO_RESET}\n" "$text"
            ;;
        *)
            printf "${RETRO_WHITE}[ ] %s${RETRO_RESET}\n" "$text"
            ;;
    esac
}

# Retro Progress Indicators and Spinners
retro_spinner() {
    local pid=$1
    local message="${2:-Processing}"
    local delay=0.15
    local spinchars="⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏"
    local i=0
    
    printf "\n"
    while kill -0 "$pid" 2>/dev/null; do
        local char=${spinchars:i++%${#spinchars}:1}
        printf "\r${RETRO_CYAN}%s${RETRO_WHITE} %s...${RETRO_RESET}" "$char" "$message"
        sleep $delay
    done
    printf "\r${RETRO_GREEN_PHOSPHOR}✓${RETRO_WHITE} %s complete!${RETRO_RESET}\n\n" "$message"
}

retro_progress_bar() {
    local current=$1
    local total=$2
    local width=${3:-30}
    local message="${4:-Progress}"
    
    local percentage=$(( current * 100 / total ))
    local filled=$(( current * width / total ))
    local empty=$(( width - filled ))
    
    printf "\r${RETRO_WHITE}%s: ${RETRO_CYAN}[" "$message"
    
    # Filled portion
    for ((i=0; i<filled; i++)); do
        printf "${RETRO_GREEN_PHOSPHOR}█${RETRO_CYAN}"
    done
    
    # Empty portion
    for ((i=0; i<empty; i++)); do
        printf "░"
    done
    
    printf "] ${RETRO_WHITE}%d%%${RETRO_RESET}" "$percentage"
    
    if [[ $current -eq $total ]]; then
        printf "\n"
    fi
}

retro_loading_dots() {
    local message="${1:-Loading}"
    local duration=${2:-3}
    local color="${3:-$RETRO_AMBER}"
    
    printf "${color}%s" "$message"
    
    for ((i=1; i<=duration*4; i++)); do
        printf "."
        sleep 0.25
    done
    
    printf " ${RETRO_GREEN_PHOSPHOR}Done!${RETRO_RESET}\n"
}

# Utility Functions
retro_clear_line() {
    printf "\r\033[K"
}

retro_banner() {
    local title="$1"
    local subtitle="${2:-}"
    local width=${3:-60}
    
    echo
    retro_double_line_border $width "$RETRO_CYAN"
    retro_center_text "$title" $width "$RETRO_BOLD$RETRO_WHITE"
    
    if [[ -n "$subtitle" ]]; then
        retro_center_text "$subtitle" $width "$RETRO_DIM$RETRO_WHITE"
    fi
    
    retro_double_line_border $width "$RETRO_CYAN"
    echo
}

# Export all functions for use by other scripts
export -f retro_box_border
export -f retro_double_line_border
export -f retro_shadow_box
export -f retro_center_text
export -f retro_padded_text
export -f retro_vintage_text
export -f retro_menu_item
export -f retro_checkbox_item
export -f retro_spinner
export -f retro_progress_bar
export -f retro_loading_dots
export -f retro_clear_line
export -f retro_banner
