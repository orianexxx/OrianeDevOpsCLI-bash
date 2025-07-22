#!/bin/bash

# ================================================================
#                    RETRO STYLES DEMO SCRIPT
# ================================================================
# Demonstrates various retro styling options available

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
RETRO_STYLE_SCRIPT="$PROJECT_ROOT/aws/scripts/utils/retro-style.sh"

# Import retro styling if available
if [[ -f "$RETRO_STYLE_SCRIPT" ]]; then
    source "$RETRO_STYLE_SCRIPT"
else
    echo "❌ Retro styling script not found! Exiting..."
    exit 1
fi

# Function to display demo header
show_demo_header() {
    echo
    if command -v retro_banner &>/dev/null; then
        retro_banner "Retro Styles Demonstration" "Various styling options"
    else
        echo "======================================"
        echo "      RETRO STYLES DEMONSTRATION"
        echo "  Various styling options"
        echo "======================================"
        echo
    fi
}

# Function to demo box borders
demo_box_borders() {
    echo "🖌️  Demonstrating retro box border:"
    retro_box_border 50 "Retro Box"
    echo
    
    echo "🎨 Demonstrating shadow box:"
    retro_shadow_box "Shadow Effect Box" 40
    echo
    
    echo "📊 Double line border:"
    retro_double_line_border 45 "$RETRO_GREEN_PHOSPHOR"
    echo
}

# Function to demo text styling
demo_text_styling() {
    echo "📜 Demonstrating centered text:"
    retro_center_text "This is centered text in the terminal" 60
    echo
    
    echo "🌟 Demonstrating padded text:"
    retro_padded_text "Padded Text Example"
    echo
    
    echo "✨ Demonstrating vintage text styles:"
    retro_vintage_text "Vintage Glow Text" "glow"
    retro_vintage_text "Neon Style Text" "neon"
    retro_vintage_text "Classic Style Text" "classic"
    echo
}

# Function to demo menu items
demo_menu_items() {
    echo "📋 Demonstrating menu items:"
    retro_menu_item "Normal Item" "normal" "1"
    retro_menu_item "Selected Item" "selected" "2"
    retro_menu_item "Highlighted Item" "highlighted" "3"
    retro_menu_item "Disabled Item" "disabled" "4"
    echo
}

# Function to demo checkbox items
demo_checkboxes() {
    echo "📥 Demonstrating checkbox items:"
    retro_checkbox_item "Checked Box" "checked"
    retro_checkbox_item "Unchecked Box" "unchecked"
    retro_checkbox_item "Partial Box" "partial"
    echo
}

# Function to demo progress indicators (non-interactive)
demo_progress_indicators() {
    echo "⏳ Demonstrating progress indicators:"
    
    echo "Progress Bar Demo:"
    for i in {1..10}; do
        sleep 0.1
        retro_progress_bar $i 10 30 "Loading"
    done
    echo
    
    echo "Loading dots demo:"
    retro_loading_dots "Processing" 2
    echo
}

# Function to demo color scheme
demo_color_scheme() {
    echo "🌈 Demonstrating color scheme:"
    echo -e "${RETRO_AMBER}Retro Amber${RETRO_RESET}"
    echo -e "${RETRO_GREEN_PHOSPHOR}Retro Green Phosphor${RETRO_RESET}"
    echo -e "${RETRO_CYAN}Retro Cyan${RETRO_RESET}"
    echo -e "${RETRO_MAGENTA}Retro Magenta${RETRO_RESET}"
    echo -e "${RETRO_ORANGE}Retro Orange${RETRO_RESET}"
    echo -e "${RETRO_LIME}Retro Lime${RETRO_RESET}"
    echo -e "${RETRO_YELLOW}Retro Yellow${RETRO_RESET}"
    echo -e "${RETRO_WHITE}${RETRO_BOLD}Retro White Bold${RETRO_RESET}"
    echo
}

# Function to show complete demo
show_demo() {
    show_demo_header
    
    demo_box_borders
    demo_text_styling
    demo_menu_items
    demo_checkboxes
    demo_progress_indicators
    demo_color_scheme
    
    if command -v retro_padded_text &>/dev/null; then
        retro_padded_text "Demo Completed" "★"
    else
        echo "★★★ Demo Completed ★★★"
    fi
    echo
    echo "All retro styling functions have been demonstrated!"
    echo "Use these functions in your scripts to create a retro terminal experience."
}

# Function to show interactive demo menu
show_interactive_demo() {
    while true; do
        clear
        show_demo_header
        
        echo "Choose a demo section:"
        echo "1. Box Borders"
        echo "2. Text Styling"  
        echo "3. Menu Items"
        echo "4. Checkboxes"
        echo "5. Progress Indicators"
        echo "6. Color Scheme"
        echo "7. Complete Demo"
        echo "8. Exit"
        echo
        echo -n "Enter your choice (1-8): "
        
        read -r choice
        
        case "$choice" in
            1)
                clear
                retro_banner "Box Borders Demo"
                demo_box_borders
                read -p "Press Enter to continue..."
                ;;
            2)
                clear
                retro_banner "Text Styling Demo"
                demo_text_styling
                read -p "Press Enter to continue..."
                ;;
            3)
                clear
                retro_banner "Menu Items Demo"
                demo_menu_items
                read -p "Press Enter to continue..."
                ;;
            4)
                clear
                retro_banner "Checkboxes Demo"
                demo_checkboxes
                read -p "Press Enter to continue..."
                ;;
            5)
                clear
                retro_banner "Progress Indicators Demo"
                demo_progress_indicators
                read -p "Press Enter to continue..."
                ;;
            6)
                clear
                retro_banner "Color Scheme Demo"
                demo_color_scheme
                read -p "Press Enter to continue..."
                ;;
            7)
                clear
                show_demo
                read -p "Press Enter to continue..."
                ;;
            8)
                echo "Goodbye!"
                exit 0
                ;;
            *)
                echo "Invalid choice. Please enter 1-8."
                sleep 1
                ;;
        esac
    done
}

# Function to show usage
show_usage() {
    echo "Usage: $0 [options]"
    echo
    echo "Options:"
    echo "  --interactive     Show interactive demo menu"
    echo "  --complete        Show complete demo (default)"
    echo "  --help           Show this help message"
    echo
}

# Main function
main() {
    local mode="complete"
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --interactive|-i)
                mode="interactive"
                shift
                ;;
            --complete|-c)
                mode="complete"
                shift
                ;;
            --help|-h)
                show_usage
                exit 0
                ;;
            *)
                echo "Unknown option: $1"
                show_usage
                exit 1
                ;;
        esac
    done
    
    # Run demo based on mode
    case "$mode" in
        "interactive")
            show_interactive_demo
            ;;
        "complete")
            show_demo
            ;;
    esac
}

# Run main function with all arguments
main "$@"
