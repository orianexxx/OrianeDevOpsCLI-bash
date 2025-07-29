#!/usr/bin/env bash
# navigation.sh - Interactive menu navigation with keyboard support

# Interactive menu selection with arrow keys
choose_option() {
    # Usage: choose_option "Option 1" "Option 2" ...
    local opts=("$@")
    local selected=0
    local i key
    
    # Hide cursor
    tput civis
    
    # Initial menu display
    echo
    echo "  📋 Select an option:"
    echo "  ─────────────────────"
    echo
    
    # Display all options once
    for i in "${!opts[@]}"; do
        echo
    done
    
    # Calculate menu position
    local menu_lines=${#opts[@]}
    
    while true; do
        # Move cursor up to redraw menu
        tput cuu $menu_lines
        
        # Render menu options
        for i in "${!opts[@]}"; do
            tput el  # Clear to end of line
            if [[ $i -eq $selected ]]; then
                printf "${highlight}%s${reset}\n" " > ${opts[$i]} "
            else
                printf "   %s\n" "${opts[$i]}"
            fi
        done
        
        # Read user key (arrow or enter)
        IFS= read -rsn1 key 2>/dev/null || continue  # read one char
        
        case "$key" in
            $'\x1b')  # escape sequence
                read -rsn2 -t 0.001 rest 2>/dev/null || { continue; }  # read arrow key
                key+="$rest"
                case "$key" in
                    $'\x1b[A')  # up arrow
                        ((selected=selected==0?${#opts[@]}-1:selected-1))
                        ;;
                    $'\x1b[B')  # down arrow
                        ((selected=(selected+1)%${#opts[@]}))
                        ;;
                    $'\x1b[C')  # right arrow (acts like Enter)
                        echo "$selected"
                        tput cnorm
                        return
                        ;;
                    $'\x1b[D')  # left arrow (ignored)
                        ;;
                esac
                ;;
            "")  # Enter
                echo "$selected"
                tput cnorm
                return
                ;;
            q|Q)  # Allow q/Q to exit
                echo "-1"
                tput cnorm
                return
                ;;
            *)  # Other keys ignored
                ;;
        esac
    done
}
