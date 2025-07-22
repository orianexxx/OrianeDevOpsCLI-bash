#!/bin/bash

# ================================================================
#              RETRO MESSAGES UTILITY MODULE
# ================================================================
# Provides retro-themed message banners, alerts, and notifications
# for consistent error/success/warning message styling

# Import retro styling
RETRO_MESSAGES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${RETRO_MESSAGES_DIR}/retro-style.sh"

# ================================================================
# RETRO MESSAGE BANNERS
# ================================================================

# Success message banner
retro_success_banner() {
    local message="$1"
    local details="${2:-}"
    local width="${3:-60}"
    
    echo
    retro_double_line_border $width "$RETRO_GREEN_PHOSPHOR"
    retro_center_text "✓ SUCCESS ✓" $width "$RETRO_BOLD$RETRO_GREEN_PHOSPHOR"
    retro_center_text "$message" $width "$RETRO_WHITE"
    
    if [[ -n "$details" ]]; then
        retro_center_text "$details" $width "$RETRO_DIM$RETRO_WHITE"
    fi
    
    retro_double_line_border $width "$RETRO_GREEN_PHOSPHOR"
    echo
}

# Error message banner
retro_error_banner() {
    local message="$1"
    local details="${2:-}"
    local width="${3:-60}"
    
    echo
    retro_double_line_border $width "$RETRO_AMBER"
    retro_center_text "✗ ERROR ✗" $width "$RETRO_BOLD$RETRO_AMBER"
    retro_center_text "$message" $width "$RETRO_WHITE"
    
    if [[ -n "$details" ]]; then
        retro_center_text "$details" $width "$RETRO_DIM$RETRO_WHITE"
    fi
    
    retro_double_line_border $width "$RETRO_AMBER"
    echo
}

# Warning message banner
retro_warning_banner() {
    local message="$1"
    local details="${2:-}"
    local width="${3:-60}"
    
    echo
    retro_double_line_border $width "$RETRO_ORANGE"
    retro_center_text "⚠ WARNING ⚠" $width "$RETRO_BOLD$RETRO_ORANGE"
    retro_center_text "$message" $width "$RETRO_WHITE"
    
    if [[ -n "$details" ]]; then
        retro_center_text "$details" $width "$RETRO_DIM$RETRO_WHITE"
    fi
    
    retro_double_line_border $width "$RETRO_ORANGE"
    echo
}

# Info message banner
retro_info_banner() {
    local message="$1"
    local details="${2:-}"
    local width="${3:-60}"
    
    echo
    retro_double_line_border $width "$RETRO_CYAN"
    retro_center_text "ℹ INFO ℹ" $width "$RETRO_BOLD$RETRO_CYAN"
    retro_center_text "$message" $width "$RETRO_WHITE"
    
    if [[ -n "$details" ]]; then
        retro_center_text "$details" $width "$RETRO_DIM$RETRO_WHITE"
    fi
    
    retro_double_line_border $width "$RETRO_CYAN"
    echo
}

# Debug message banner (only shows if DEBUG=true)
retro_debug_banner() {
    if [[ "${DEBUG:-false}" != "true" ]]; then
        return
    fi
    
    local message="$1"
    local details="${2:-}"
    local width="${3:-60}"
    
    echo
    retro_double_line_border $width "$RETRO_MAGENTA"
    retro_center_text "🐛 DEBUG 🐛" $width "$RETRO_BOLD$RETRO_MAGENTA"
    retro_center_text "$message" $width "$RETRO_WHITE"
    
    if [[ -n "$details" ]]; then
        retro_center_text "$details" $width "$RETRO_DIM$RETRO_WHITE"
    fi
    
    retro_double_line_border $width "$RETRO_MAGENTA"
    echo
}

# ================================================================
# RETRO INLINE MESSAGES
# ================================================================

# Inline success message
retro_success() {
    local message="$1"
    printf "${RETRO_GREEN_PHOSPHOR}${RETRO_BOLD}✓ SUCCESS:${RETRO_RESET} ${RETRO_WHITE}%s${RETRO_RESET}\n" "$message"
}

# Inline error message
retro_error() {
    local message="$1"
    printf "${RETRO_AMBER}${RETRO_BOLD}✗ ERROR:${RETRO_RESET} ${RETRO_WHITE}%s${RETRO_RESET}\n" "$message" >&2
}

# Inline warning message
retro_warning() {
    local message="$1"
    printf "${RETRO_ORANGE}${RETRO_BOLD}⚠ WARNING:${RETRO_RESET} ${RETRO_WHITE}%s${RETRO_RESET}\n" "$message" >&2
}

# Inline info message
retro_info() {
    local message="$1"
    printf "${RETRO_CYAN}${RETRO_BOLD}ℹ INFO:${RETRO_RESET} ${RETRO_WHITE}%s${RETRO_RESET}\n" "$message"
}

# Inline debug message
retro_debug() {
    if [[ "${DEBUG:-false}" != "true" ]]; then
        return
    fi
    local message="$1"
    printf "${RETRO_MAGENTA}${RETRO_BOLD}🐛 DEBUG:${RETRO_RESET} ${RETRO_WHITE}%s${RETRO_RESET}\n" "$message" >&2
}

# ================================================================
# RETRO STATUS BOXES
# ================================================================

# Status box with icon and message
retro_status_box() {
    local status="$1"    # success, error, warning, info, pending
    local message="$2"
    local width="${3:-50}"
    
    local icon color
    
    case "$status" in
        "success")
            icon="✓"
            color="$RETRO_GREEN_PHOSPHOR"
            ;;
        "error")
            icon="✗"
            color="$RETRO_AMBER"
            ;;
        "warning")
            icon="⚠"
            color="$RETRO_ORANGE"
            ;;
        "info")
            icon="ℹ"
            color="$RETRO_CYAN"
            ;;
        "pending")
            icon="⏳"
            color="$RETRO_YELLOW"
            ;;
        "debug")
            if [[ "${DEBUG:-false}" != "true" ]]; then
                return
            fi
            icon="🐛"
            color="$RETRO_MAGENTA"
            ;;
        *)
            icon="●"
            color="$RETRO_WHITE"
            ;;
    esac
    
    echo
    printf "${color}┌"
    for ((i=0; i<width-2; i++)); do printf "─"; done
    printf "┐${RETRO_RESET}\n"
    
    printf "${color}│${RETRO_RESET} ${color}${icon}${RETRO_RESET} ${RETRO_WHITE}%-*s${RETRO_RESET} ${color}│${RETRO_RESET}\n" $((width-6)) "$message"
    
    printf "${color}└"
    for ((i=0; i<width-2; i++)); do printf "─"; done
    printf "┘${RETRO_RESET}\n"
    echo
}

# ================================================================
# RETRO STEP INDICATORS
# ================================================================

# Step indicator for multi-step processes
retro_step() {
    local step_num="$1"
    local total_steps="$2"
    local message="$3"
    local status="${4:-pending}"  # pending, active, completed, error
    
    local icon color
    
    case "$status" in
        "completed")
            icon="✓"
            color="$RETRO_GREEN_PHOSPHOR"
            ;;
        "active")
            icon="►"
            color="$RETRO_CYAN"
            ;;
        "error")
            icon="✗"
            color="$RETRO_AMBER"
            ;;
        *)
            icon="○"
            color="$RETRO_GRAY"
            ;;
    esac
    
    printf "${color}${RETRO_BOLD}[%d/%d]${RETRO_RESET} ${color}%s${RETRO_RESET} ${RETRO_WHITE}%s${RETRO_RESET}\n" \
        "$step_num" "$total_steps" "$icon" "$message"
}

# Multi-step progress display
retro_steps_display() {
    local current_step="$1"
    shift
    local steps=("$@")
    local total=${#steps[@]}
    
    echo
    retro_banner "PROCESS STEPS" "Step $current_step of $total"
    
    for i in "${!steps[@]}"; do
        local step_num=$((i + 1))
        local step_message="${steps[$i]}"
        
        if [[ $step_num -lt $current_step ]]; then
            retro_step "$step_num" "$total" "$step_message" "completed"
        elif [[ $step_num -eq $current_step ]]; then
            retro_step "$step_num" "$total" "$step_message" "active"
        else
            retro_step "$step_num" "$total" "$step_message" "pending"
        fi
    done
    echo
}

# ================================================================
# RETRO ALERT BOXES
# ================================================================

# Critical alert box with blinking border
retro_critical_alert() {
    local message="$1"
    local width="${2:-60}"
    
    echo
    # Blinking border effect
    printf "${RETRO_BLINK}${RETRO_AMBER}"
    for ((i=0; i<width; i++)); do printf "█"; done
    printf "${RETRO_RESET}\n"
    
    retro_center_text "🚨 CRITICAL ALERT 🚨" $width "$RETRO_BLINK$RETRO_BOLD$RETRO_AMBER"
    retro_center_text "$message" $width "$RETRO_BOLD$RETRO_WHITE"
    
    printf "${RETRO_BLINK}${RETRO_AMBER}"
    for ((i=0; i<width; i++)); do printf "█"; done
    printf "${RETRO_RESET}\n"
    echo
}

# Notice box with rounded corners (ASCII approximation)
retro_notice_box() {
    local message="$1"
    local type="${2:-info}"  # info, tip, note
    local width="${3:-50}"
    
    local icon color title
    
    case "$type" in
        "tip")
            icon="💡"
            color="$RETRO_YELLOW"
            title="TIP"
            ;;
        "note")
            icon="📝"
            color="$RETRO_CYAN"
            title="NOTE"
            ;;
        *)
            icon="ℹ"
            color="$RETRO_CYAN"
            title="INFO"
            ;;
    esac
    
    echo
    printf "${color}╭"
    for ((i=0; i<width-2; i++)); do printf "─"; done
    printf "╮${RETRO_RESET}\n"
    
    retro_center_text "$icon $title $icon" $width "$RETRO_BOLD$color"
    printf "${color}├"
    for ((i=0; i<width-2; i++)); do printf "─"; done
    printf "┤${RETRO_RESET}\n"
    
    # Word wrap the message
    local words=($message)
    local line=""
    local line_width=$((width-4))
    
    for word in "${words[@]}"; do
        if [[ ${#line} -eq 0 ]]; then
            line="$word"
        elif [[ $((${#line} + ${#word} + 1)) -le $line_width ]]; then
            line="$line $word"
        else
            printf "${color}│${RETRO_RESET} ${RETRO_WHITE}%-*s${RETRO_RESET} ${color}│${RETRO_RESET}\n" $line_width "$line"
            line="$word"
        fi
    done
    
    if [[ -n "$line" ]]; then
        printf "${color}│${RETRO_RESET} ${RETRO_WHITE}%-*s${RETRO_RESET} ${color}│${RETRO_RESET}\n" $line_width "$line"
    fi
    
    printf "${color}╰"
    for ((i=0; i<width-2; i++)); do printf "─"; done
    printf "╯${RETRO_RESET}\n"
    echo
}

# ================================================================
# EXPORT FUNCTIONS
# ================================================================

# Export all retro message functions
export -f retro_success_banner
export -f retro_error_banner
export -f retro_warning_banner
export -f retro_info_banner
export -f retro_debug_banner
export -f retro_success
export -f retro_error
export -f retro_warning
export -f retro_info
export -f retro_debug
export -f retro_status_box
export -f retro_step
export -f retro_steps_display
export -f retro_critical_alert
export -f retro_notice_box
