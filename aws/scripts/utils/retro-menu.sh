#!/bin/bash

# Retro Menu Script
# Purpose: Replace whiptail with a custom retro-styled menu

# Import Retro Style Utility
# Get the directory of this script
RETRO_MENU_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${RETRO_MENU_DIR}/retro-style.sh"

# Beep Simulation Function
play_retro_beep() {
    if [[ "${RETRO_SOUND:-true}" == "true" ]]; then
        printf "\a"
    fi
}

# Display Menu Function for Interactive Mode
display_retro_menu() {
    clear
    retro_banner "Oriane DevOps CLI Menu" "The Retro Experience"

    local i=1
    for option in "${MENU_ORDER[@]}"; do
        if [[ $i -eq ${SELECTED_OPTION:-1} ]]; then
            retro_menu_item "$option" "selected" "$i"
            # Show description for selected item
            local description="${OPERATION_DESCRIPTIONS[$option]:-}"
            if [[ -n "$description" ]]; then
                echo -e "${RETRO_DIM}${RETRO_WHITE}   └─ $description${RETRO_RESET}"
            fi
        else
            retro_menu_item "$option" "normal" "$i"
        fi
        ((i++))
    done
    
    echo
    retro_padded_text "Navigation Help" "*" "$RETRO_AMBER"
    echo -e "${RETRO_CYAN}Use ${RETRO_BOLD}↑/↓${RETRO_RESET}${RETRO_CYAN} or ${RETRO_BOLD}j/k${RETRO_RESET}${RETRO_CYAN} to navigate, ${RETRO_BOLD}Enter${RETRO_RESET}${RETRO_CYAN} to select, ${RETRO_BOLD}h${RETRO_RESET}${RETRO_CYAN} for help, ${RETRO_BOLD}q${RETRO_RESET}${RETRO_CYAN} to quit${RETRO_RESET}"
    echo -e "${RETRO_DIM}${RETRO_WHITE}Press ${RETRO_BOLD}1-${#MENU_ORDER[@]}${RETRO_RESET}${RETRO_DIM}${RETRO_WHITE} for quick selection${RETRO_RESET}"
}

# Handle User Input for Navigation
handle_retro_input() {
    local input="$1"
    
    case "$input" in
        [1-9]|1[0-9]|2[0-9])
            # Numerical selections
            if [[ "$input" -ge 1 ]] && [[ "$input" -le "${#MENU_ORDER[@]}" ]]; then
                SELECTED_OPTION=$input
                play_retro_beep
                return 2  # Immediate selection
            fi
            ;;
        "")
            # Enter key - confirm selection
            play_retro_beep
            return 2  # Confirm selection
            ;;
        "j"|$'\e[B')
            # Down arrow or j
            play_retro_beep
            ((SELECTED_OPTION++))
            if [[ $SELECTED_OPTION -gt ${#MENU_ORDER[@]} ]]; then
                SELECTED_OPTION=1
            fi
            ;;
        "k"|$'\e[A')
            # Up arrow or k
            play_retro_beep
            ((SELECTED_OPTION--))
            if [[ $SELECTED_OPTION -lt 1 ]]; then
                SELECTED_OPTION=${#MENU_ORDER[@]}
            fi
            ;;
        "h")
            # h - show help screen
            show_retro_help
            ;;
        "l"|$'\e[C')
            # Right arrow or l - move down 5
            play_retro_beep
            SELECTED_OPTION=$((SELECTED_OPTION + 5))
            if [[ $SELECTED_OPTION -gt ${#MENU_ORDER[@]} ]]; then
                SELECTED_OPTION=${#MENU_ORDER[@]}
            fi
            ;;
        $'\e[D')
            # Left arrow - move up 5
            play_retro_beep
            SELECTED_OPTION=$((SELECTED_OPTION - 5))
            if [[ $SELECTED_OPTION -lt 1 ]]; then
                SELECTED_OPTION=1
            fi
            ;;
        "q"|"Q")
            # Quit
            return 1
            ;;
        *)
            # Invalid input - show brief message
            printf "\r${RETRO_RED}Invalid key! ${RETRO_RESET}"
            sleep 0.5
            ;;
    esac
    
    return 0  # Continue menu
}

# Main Retro Menu Function - Returns selected menu option
show_retro_menu() {
    local SELECTED_OPTION=1
    
    # Check if we have a proper terminal for interactive input
    if [[ ! -t 0 ]] || [[ ! -t 1 ]] || [[ "$TERM" == "dumb" ]]; then
        # Fall back to text-based menu
        show_retro_text_fallback
        return $?
    fi
    
    # Enable raw input mode to capture individual keystrokes
    local old_settings
    if ! old_settings=$(stty -g 2>/dev/null); then
        # stty failed, fall back to text menu
        show_retro_text_fallback
        return $?
    fi
    
    if ! stty raw -echo min 0 time 10 2>/dev/null; then
        # stty failed, fall back to text menu
        show_retro_text_fallback
        return $?
    fi
    
    while true; do
        display_retro_menu
        
        # Read single character
        local input
        IFS= read -r -n1 input
        
        # Handle escape sequences for arrow keys
        if [[ $input == $'\e' ]]; then
            IFS= read -r -n1 input
            if [[ $input == "[" ]]; then
                IFS= read -r -n1 input
                input=$'\e['$input
            else
                input=$'\e'$input
            fi
        fi
        
        handle_retro_input "$input"
        local result=$?
        
        if [[ $result -eq 1 ]]; then
            # User quit
            stty "$old_settings"
            echo
            return 1
        elif [[ $result -eq 2 ]]; then
            # User made selection
            stty "$old_settings"
            echo "${MENU_ORDER[$((SELECTED_OPTION-1))]}"
            return 0
        fi
        
        # Continue loop for navigation
    done
}

# Show help screen with operation descriptions
show_retro_help() {
    clear
    retro_banner "Oriane DevOps CLI Help" "Operation Descriptions"
    
    local i=1
    for option in "${MENU_ORDER[@]}"; do
        local description="${OPERATION_DESCRIPTIONS[$option]:-No description available}"
        echo -e "${RETRO_WHITE}${i}. ${RETRO_BOLD}${option}${RETRO_RESET}"
        echo -e "${RETRO_DIM}   ${description}${RETRO_RESET}"
        echo
        ((i++))
    done
    
    echo -e "${RETRO_AMBER}Press any key to return to menu...${RETRO_RESET}"
    read -n1 -s
}

# Fallback function for when retro menu can't be used
show_retro_text_fallback() {
    clear
    retro_banner "Oriane DevOps CLI Menu" "Text Mode"
    
    local i=1
    for option in "${MENU_ORDER[@]}"; do
        retro_menu_item "$option" "normal" "$i"
        local description="${OPERATION_DESCRIPTIONS[$option]:-}"
        if [[ -n "$description" ]]; then
            echo -e "${RETRO_DIM}   └─ $description${RETRO_RESET}"
        fi
        ((i++))
    done
    
    echo
    retro_padded_text "Select Your Operation" "~" "$RETRO_CYAN"
    echo -ne "${RETRO_CYAN}Enter option number (1-${#MENU_ORDER[@]}), 'h' for help, or 'q' to quit: ${RETRO_RESET}"
    
    local choice
    read -r choice
    
    case "$choice" in
        [1-9]|1[0-9]|2[0-9])
            if [[ "$choice" -ge 1 ]] && [[ "$choice" -le "${#MENU_ORDER[@]}" ]]; then
                echo "${MENU_ORDER[$((choice-1))]}"
                return 0
            else
                printf "${RETRO_RED}Invalid selection: $choice${RETRO_RESET}\n"
                return 1
            fi
            ;;
        "h"|"H")
            show_retro_help
            show_retro_text_fallback  # Return to menu after help
            ;;
        "q"|"Q")
            echo "Exit"
            return 0
            ;;
        *)
            printf "${RETRO_RED}Invalid selection: $choice${RETRO_RESET}\n"
            return 1
            ;;
    esac
}
