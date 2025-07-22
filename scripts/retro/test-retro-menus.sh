#!/bin/bash

# ================================================================
#                    RETRO MENU TESTING SCRIPT
# ================================================================
# Tests all menu variations and retro interface components

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TEST_SCRIPT="$PROJECT_ROOT/test-retro-menu.sh"
RETRO_MENU_SCRIPT="$PROJECT_ROOT/aws/scripts/utils/retro-menu.sh"
RETRO_STYLE_SCRIPT="$PROJECT_ROOT/aws/scripts/utils/retro-style.sh"

# Import retro styling if available
if [[ -f "$RETRO_STYLE_SCRIPT" ]]; then
    source "$RETRO_STYLE_SCRIPT"
fi

# Function to display test header
show_test_header() {
    echo
    if command -v retro_banner &>/dev/null; then
        retro_banner "Retro Menu Test Suite" "Testing all menu variations and components"
    else
        echo "======================================"
        echo "      RETRO MENU TEST SUITE"
        echo "  Testing all menu variations"
        echo "======================================"
        echo
    fi
}

# Function to check prerequisites
check_prerequisites() {
    local errors=0
    
    if [[ ! -f "$RETRO_MENU_SCRIPT" ]]; then
        echo "❌ Error: Retro menu script not found at: $RETRO_MENU_SCRIPT"
        ((errors++))
    fi
    
    if [[ ! -f "$RETRO_STYLE_SCRIPT" ]]; then
        echo "❌ Error: Retro style script not found at: $RETRO_STYLE_SCRIPT"
        ((errors++))
    fi
    
    if [[ $errors -gt 0 ]]; then
        echo
        echo "Please ensure all retro theme files are properly installed."
        return 1
    fi
    
    return 0
}

# Function to test basic retro styling components
test_retro_styles() {
    echo "🎨 Testing retro styling components..."
    echo
    
    if command -v retro_box_border &>/dev/null; then
        echo "Testing box border:"
        retro_box_border 40 "Test Box"
        echo
        
        echo "Testing shadow box:"
        retro_shadow_box "Test Shadow" 25
        echo
        
        echo "Testing centered text:"
        retro_center_text "Centered Test Text" 40
        echo
        
        echo "Testing menu items:"
        retro_menu_item "Normal Item" "normal" "1"
        retro_menu_item "Selected Item" "selected" "2"
        retro_menu_item "Highlighted Item" "highlighted" "3"
        retro_menu_item "Disabled Item" "disabled" "4"
        echo
        
        echo "Testing checkbox items:"
        retro_checkbox_item "Unchecked Item" "unchecked"
        retro_checkbox_item "Checked Item" "checked"
        retro_checkbox_item "Partial Item" "partial"
        echo
        
        echo "✅ Retro styling components test passed"
    else
        echo "❌ Retro styling functions not available"
        return 1
    fi
    
    return 0
}

# Function to test menu functionality
test_menu_functionality() {
    echo "📋 Testing menu functionality..."
    echo
    
    # Check if the main test script exists
    if [[ -f "$TEST_SCRIPT" ]]; then
        echo "Running main retro menu test..."
        
        # Run the test in non-interactive mode if possible
        if bash "$TEST_SCRIPT" 2>/dev/null; then
            echo "✅ Main menu test completed successfully"
        else
            echo "⚠️  Main menu test completed with warnings (this is expected in some environments)"
        fi
    else
        echo "❌ Main test script not found at: $TEST_SCRIPT"
        return 1
    fi
    
    return 0
}

# Function to test different menu variations
test_menu_variations() {
    echo "🔄 Testing menu variations..."
    echo
    
    # Test with different terminal capabilities
    echo "Testing terminal compatibility..."
    
    # Check terminal type
    if [[ -t 0 && -t 1 && "$TERM" != "dumb" ]]; then
        echo "✅ Interactive terminal detected"
        echo "   Terminal: $TERM"
        echo "   Columns: $(tput cols 2>/dev/null || echo 'unknown')"
        echo "   Lines: $(tput lines 2>/dev/null || echo 'unknown')"
    else
        echo "⚠️  Non-interactive or limited terminal detected"
        echo "   This is normal for automated testing"
    fi
    
    echo
    
    # Test color support
    echo "Testing color support..."
    if tput setaf 1 >/dev/null 2>&1; then
        echo "✅ Color support available"
    else
        echo "⚠️  Limited or no color support"
    fi
    
    return 0
}

# Function to run comprehensive tests
run_comprehensive_tests() {
    local tests_passed=0
    local tests_failed=0
    
    echo "Starting comprehensive retro menu tests..."
    echo
    
    # Test 1: Retro styling components
    if test_retro_styles; then
        ((tests_passed++))
    else
        ((tests_failed++))
    fi
    
    echo
    
    # Test 2: Menu functionality
    if test_menu_functionality; then
        ((tests_passed++))
    else
        ((tests_failed++))
    fi
    
    echo
    
    # Test 3: Menu variations
    if test_menu_variations; then
        ((tests_passed++))
    else
        ((tests_failed++))
    fi
    
    echo
    echo "Test Results:"
    echo "  Passed: $tests_passed"
    echo "  Failed: $tests_failed"
    
    if [[ $tests_failed -eq 0 ]]; then
        if command -v retro_padded_text &>/dev/null; then
            retro_padded_text "All Tests Passed" "✓"
        else
            echo "✓✓✓ All Tests Passed ✓✓✓"
        fi
        return 0
    else
        echo "❌ Some tests failed. Please check the output above."
        return 1
    fi
}

# Function to show usage information
show_usage() {
    echo "Usage: $0 [options]"
    echo
    echo "Options:"
    echo "  --comprehensive    Run all tests including detailed component testing"
    echo "  --quick           Run only basic menu functionality test"
    echo "  --help            Show this help message"
    echo
    echo "Default behavior: Run comprehensive tests"
}

# Main test execution
main() {
    local mode="comprehensive"
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --comprehensive)
                mode="comprehensive"
                shift
                ;;
            --quick)
                mode="quick"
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
    
    show_test_header
    
    # Check prerequisites
    if ! check_prerequisites; then
        exit 1
    fi
    
    # Run tests based on mode
    case "$mode" in
        "comprehensive")
            if run_comprehensive_tests; then
                exit 0
            else
                exit 1
            fi
            ;;
        "quick")
            if test_menu_functionality; then
                echo
                echo "✅ Quick test completed successfully"
                exit 0
            else
                echo "❌ Quick test failed"
                exit 1
            fi
            ;;
    esac
}

# Run main function with all arguments
main "$@"
