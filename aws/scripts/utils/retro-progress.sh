#!/bin/bash

# ================================================================
#              RETRO PROGRESS INDICATORS UTILITY MODULE
# ================================================================
# Provides retro-themed progress bars, spinners, and loading indicators
# for long-running operations and multi-step processes

# Import retro styling
RETRO_PROGRESS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${RETRO_PROGRESS_DIR}/retro-style.sh"

# ================================================================
# RETRO PROGRESS BARS
# ================================================================

# Enhanced progress bar with percentage and ETA
retro_progress_bar_advanced() {
    local current="$1"
    local total="$2"
    local width="${3:-40}"
    local message="${4:-Progress}"
    local start_time="${5:-$(date +%s)}"
    
    local percentage=$(( current * 100 / total ))
    local filled=$(( current * width / total ))
    local empty=$(( width - filled ))
    
    # Calculate ETA
    local current_time=$(date +%s)
    local elapsed=$(( current_time - start_time ))
    local eta=""
    if [[ $current -gt 0 && $current -lt $total ]]; then
        local rate=$(( elapsed / current ))
        local remaining=$(( (total - current) * rate ))
        eta="ETA: ${remaining}s"
    fi
    
    printf "\r${RETRO_WHITE}%s: ${RETRO_CYAN}[" "$message"
    
    # Filled portion with gradient effect
    for ((i=0; i<filled; i++)); do
        if [[ $i -lt $((filled - 2)) ]]; then
            printf "${RETRO_GREEN_PHOSPHOR}█${RETRO_CYAN}"
        elif [[ $i -lt $((filled - 1)) ]]; then
            printf "${RETRO_LIME}▓${RETRO_CYAN}"
        else
            printf "${RETRO_YELLOW}▒${RETRO_CYAN}"
        fi
    done
    
    # Empty portion
    for ((i=0; i<empty; i++)); do
        printf "░"
    done
    
    printf "] ${RETRO_WHITE}%d%%${RETRO_RESET}" "$percentage"
    
    if [[ -n "$eta" ]]; then
        printf " ${RETRO_DIM}%s${RETRO_RESET}" "$eta"
    fi
    
    if [[ $current -eq $total ]]; then
        printf "\n${RETRO_GREEN_PHOSPHOR}✓ Complete!${RETRO_RESET}\n"
    fi
}

# Animated progress bar with moving indicators
retro_animated_progress() {
    local duration="${1:-5}"
    local message="${2:-Processing}"
    local width="${3:-30}"
    
    local steps=$(( duration * 4 )) # 4 updates per second
    local current=0
    
    while [[ $current -le $steps ]]; do
        retro_progress_bar_advanced "$current" "$steps" "$width" "$message"
        sleep 0.25
        ((current++))
    done
}

# Multi-bar progress for parallel operations
retro_multi_progress() {
    local -n bars_ref="$1"  # Associative array: name -> current/total
    local width="${2:-30}"
    
    printf "\r"
    for name in "${!bars_ref[@]}"; do
        local progress="${bars_ref[$name]}"
        local current="${progress%/*}"
        local total="${progress#*/}"
        local percentage=$(( current * 100 / total ))
        local filled=$(( current * width / total ))
        local empty=$(( width - filled ))
        
        printf "${RETRO_CYAN}%-15s [" "$name:"
        
        for ((i=0; i<filled; i++)); do
            printf "${RETRO_GREEN_PHOSPHOR}█${RETRO_CYAN}"
        done
        
        for ((i=0; i<empty; i++)); do
            printf "░"
        done
        
        printf "] ${RETRO_WHITE}%d%%${RETRO_RESET}\n" "$percentage"
    done
    
    # Move cursor back up
    local num_bars=${#bars_ref[@]}
    printf "\033[${num_bars}A"
}

# ================================================================
# RETRO SPINNERS AND LOADING INDICATORS
# ================================================================

# Enhanced spinner with different styles
retro_spinner_enhanced() {
    local pid="$1"
    local message="${2:-Loading}"
    local style="${3:-dots}"  # dots, bars, arrows, retro, matrix
    local delay="0.1"
    
    local chars
    case "$style" in
        "bars")
            chars="▁▃▄▅▆▇█▇▆▅▄▃"
            delay="0.08"
            ;;
        "arrows")
            chars="→↘↓↙←↖↑↗"
            delay="0.12"
            ;;
        "retro")
            chars="◐◓◑◒"
            delay="0.15"
            ;;
        "matrix")
            chars="╱─╲│"
            delay="0.1"
            ;;
        *)
            chars="⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏"
            delay="0.08"
            ;;
    esac
    
    local i=0
    printf "\n"
    
    while kill -0 "$pid" 2>/dev/null; do
        local char="${chars:i++%${#chars}:1}"
        printf "\r${RETRO_CYAN}%s${RETRO_WHITE} %s...${RETRO_RESET}" "$char" "$message"
        sleep "$delay"
    done
    
    printf "\r${RETRO_GREEN_PHOSPHOR}✓${RETRO_WHITE} %s complete!${RETRO_RESET}\n\n" "$message"
}

# Pulsing dots animation
retro_pulse_dots() {
    local duration="${1:-3}"
    local message="${2:-Loading}"
    local color="${3:-$RETRO_AMBER}"
    
    local total_steps=$(( duration * 4 ))
    local step=0
    
    while [[ $step -lt $total_steps ]]; do
        local dots_count=$(( (step % 12) / 3 + 1 ))
        printf "\r${color}%s" "$message"
        
        for ((i=0; i<dots_count; i++)); do
            printf "●"
        done
        
        for ((i=dots_count; i<4; i++)); do
            printf " "
        done
        
        printf "${RETRO_RESET}"
        sleep 0.25
        ((step++))
    done
    
    printf "\r${RETRO_GREEN_PHOSPHOR}%s ✓${RETRO_RESET}\n" "$message"
}

# Retro-style loading bar that fills character by character
retro_loading_fill() {
    local duration="${1:-5}"
    local message="${2:-Loading}"
    local width="${3:-40}"
    
    printf "${RETRO_WHITE}%s: ${RETRO_CYAN}[" "$message"
    
    local delay=$(awk "BEGIN {printf \"%.3f\", $duration / $width}")
    
    for ((i=0; i<width; i++)); do
        printf "${RETRO_GREEN_PHOSPHOR}█"
        sleep "$delay"
    done
    
    printf "${RETRO_CYAN}] ${RETRO_GREEN_PHOSPHOR}Complete!${RETRO_RESET}\n"
}

# ================================================================
# RETRO COUNTDOWN AND TIMERS
# ================================================================

# Retro countdown with visual styling
retro_countdown() {
    local seconds="$1"
    local message="${2:-Starting in}"
    
    while [[ $seconds -gt 0 ]]; do
        case "$seconds" in
            [1-3])
                printf "\r${RETRO_AMBER}${RETRO_BLINK}%s %d${RETRO_RESET}   " "$message" "$seconds"
                ;;
            [4-6])
                printf "\r${RETRO_ORANGE}%s %d${RETRO_RESET}   " "$message" "$seconds"
                ;;
            *)
                printf "\r${RETRO_CYAN}%s %d${RETRO_RESET}   " "$message" "$seconds"
                ;;
        esac
        
        sleep 1
        ((seconds--))
    done
    
    printf "\r${RETRO_GREEN_PHOSPHOR}${RETRO_BOLD}GO!${RETRO_RESET}           \n"
    sleep 0.5
}

# Timer with elapsed time display
retro_timer_start() {
    local timer_name="${1:-operation}"
    echo "$(date +%s)" > "/tmp/retro_timer_${timer_name}"
    printf "${RETRO_CYAN}⏰ Timer started: %s${RETRO_RESET}\n" "$timer_name"
}

retro_timer_stop() {
    local timer_name="${1:-operation}"
    local timer_file="/tmp/retro_timer_${timer_name}"
    
    if [[ -f "$timer_file" ]]; then
        local start_time=$(cat "$timer_file")
        local end_time=$(date +%s)
        local duration=$((end_time - start_time))
        
        local minutes=$((duration / 60))
        local seconds=$((duration % 60))
        
        if [[ $minutes -gt 0 ]]; then
            printf "${RETRO_GREEN_PHOSPHOR}⏱ Timer stopped: %s - Duration: %dm %ds${RETRO_RESET}\n" "$timer_name" "$minutes" "$seconds"
        else
            printf "${RETRO_GREEN_PHOSPHOR}⏱ Timer stopped: %s - Duration: %ds${RETRO_RESET}\n" "$timer_name" "$seconds"
        fi
        
        rm -f "$timer_file"
    else
        printf "${RETRO_AMBER}⚠ Timer not found: %s${RETRO_RESET}\n" "$timer_name"
    fi
}

# ================================================================
# RETRO PROCESS INDICATORS
# ================================================================

# Step-by-step process indicator with checkmarks
retro_process_steps() {
    local -n steps_ref="$1"
    local delay="${2:-1}"
    
    local total=${#steps_ref[@]}
    local current=1
    
    echo
    retro_banner "PROCESS EXECUTION" "Step-by-step progress"
    
    for step in "${steps_ref[@]}"; do
        printf "${RETRO_CYAN}[%d/%d]${RETRO_WHITE} %s...${RETRO_RESET}" "$current" "$total" "$step"
        
        # Simulate processing time
        retro_loading_dots "$step" "$delay" "$RETRO_CYAN" > /dev/null &
        local dots_pid=$!
        sleep "$delay"
        kill $dots_pid 2>/dev/null
        
        printf "\r${RETRO_GREEN_PHOSPHOR}[%d/%d] ✓ %s${RETRO_RESET}\n" "$current" "$total" "$step"
        ((current++))
    done
    
    echo
    retro_success_banner "All steps completed successfully!"
}

# Parallel process indicator
retro_parallel_indicator() {
    local -n processes_ref="$1"
    
    printf "${RETRO_CYAN}Running parallel processes:${RETRO_RESET}\n"
    
    while true; do
        local all_done=true
        
        for process_name in "${!processes_ref[@]}"; do
            local pid="${processes_ref[$process_name]}"
            
            if kill -0 "$pid" 2>/dev/null; then
                printf "${RETRO_YELLOW}● %s${RETRO_RESET}\n" "$process_name"
                all_done=false
            else
                printf "${RETRO_GREEN_PHOSPHOR}✓ %s${RETRO_RESET}\n" "$process_name"
            fi
        done
        
        if [[ "$all_done" == "true" ]]; then
            break
        fi
        
        # Move cursor back up
        local num_processes=${#processes_ref[@]}
        printf "\033[${num_processes}A"
        sleep 1
    done
    
    printf "${RETRO_GREEN_PHOSPHOR}All parallel processes completed!${RETRO_RESET}\n"
}

# ================================================================
# RETRO WAITING INDICATORS
# ================================================================

# Wait for user input with animated prompt
retro_wait_for_input() {
    local message="${1:-Press any key to continue}"
    local style="${2:-pulse}"  # pulse, blink, rotate
    
    local chars="▁▃▄▅▆▇█▇▆▅▄▃"
    local i=0
    
    printf "\n"
    
    while true; do
        case "$style" in
            "blink")
                if [[ $((i % 2)) -eq 0 ]]; then
                    printf "\r${RETRO_AMBER}${RETRO_BOLD}► %s${RETRO_RESET}" "$message"
                else
                    printf "\r${RETRO_DIM}  %s${RETRO_RESET}" "$message"
                fi
                ;;
            "rotate")
                local spinner_chars="◐◓◑◒"
                local char="${spinner_chars:i%${#spinner_chars}:1}"
                printf "\r${RETRO_CYAN}%s ${RETRO_WHITE}%s${RETRO_RESET}" "$char" "$message"
                ;;
            *)
                local char="${chars:i%${#chars}:1}"
                printf "\r${RETRO_CYAN}%s ${RETRO_WHITE}%s${RETRO_RESET}" "$char" "$message"
                ;;
        esac
        
        # Check for input without blocking
        if read -t 0.1 -n 1; then
            break
        fi
        
        ((i++))
        sleep 0.1
    done
    
    printf "\r${RETRO_GREEN_PHOSPHOR}✓ Continuing...${RETRO_RESET}\n\n"
}

# Wait with timeout and countdown
retro_wait_timeout() {
    local timeout="$1"
    local message="${2:-Waiting}"
    local default_action="${3:-continue}"
    
    local remaining="$timeout"
    
    while [[ $remaining -gt 0 ]]; do
        printf "\r${RETRO_YELLOW}%s... %d seconds remaining (press any key to %s)${RETRO_RESET}" \
            "$message" "$remaining" "$default_action"
        
        if read -t 1 -n 1; then
            printf "\r${RETRO_GREEN_PHOSPHOR}✓ User input received${RETRO_RESET}\n"
            return 0
        fi
        
        ((remaining--))
    done
    
    printf "\r${RETRO_ORANGE}⏰ Timeout reached - %s${RETRO_RESET}\n" "$default_action"
    return 1
}

# ================================================================
# EXPORT FUNCTIONS
# ================================================================

# Export all retro progress functions
export -f retro_progress_bar_advanced
export -f retro_animated_progress
export -f retro_multi_progress
export -f retro_spinner_enhanced
export -f retro_pulse_dots
export -f retro_loading_fill
export -f retro_countdown
export -f retro_timer_start
export -f retro_timer_stop
export -f retro_process_steps
export -f retro_parallel_indicator
export -f retro_wait_for_input
export -f retro_wait_timeout
