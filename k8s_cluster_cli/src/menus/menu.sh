#!/usr/bin/env bash
# menu.sh - Menu definitions for Oriane K8s CLI

# Main menu
main_menu() {
    local options=("🌐  K8s functions" "🧪  Run tests" "🚪  Exit")
    local choice_idx
    
    # Clear screen and show title
    clear
    show_title
    
    choice_idx=$(choose_option "${options[@]}")
    
    case $choice_idx in
        0) k8s_functions_menu ;;
        1) 
            clear
            bash "$ROOT_DIR/test.sh"
            pause
            ;;
        2|-1) 
            clear
            echo -e "${green}👋  Goodbye!${reset}"
            tput cnorm
            exit 0
            ;;
    esac
}

# K8s functions menu
k8s_functions_menu() {
    local funcs=()
    local choice
    
    # Find all command scripts
    mapfile -t funcs < <(find "$COMMANDS_DIR" -maxdepth 1 -type f -name "*.sh" -printf "%f\n" | sort)
    funcs+=("↩️  Back")
    
    while true; do
        choice=$(choose_option "${funcs[@]}")
        
        [[ $choice -eq -1 ]] && return
        
        if [[ ${funcs[$choice]} == "↩️  Back" ]]; then 
            return
        fi
        
        local f="${funcs[$choice]}"
        print_cyan "\n▶️  Running $f ...\n"
        tput cnorm  # show cursor during script execution
        bash "$COMMANDS_DIR/$f"
        pause
    done
}
