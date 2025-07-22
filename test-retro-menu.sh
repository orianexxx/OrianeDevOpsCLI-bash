#!/bin/bash

# Test script for retro menu
# This will test the retro menu functionality

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$SCRIPT_DIR"

# Set up the MENU_ORDER array that the retro menu needs
MENU_ORDER=(
    "Setup SSL & DNS"
    "Build Image"
    "Push to ECR"
    "Deploy to App Runner"
    "Deploy to EKS"
    "Generate Kubernetes Config"
    "Quick Deploy"
    "Advanced AWS Monitoring"
    "Check System Status"
    "Estimate Costs"
    "Clone Environment"
    "Security Audit"
    "Manage Resource Tags"
    "Validate Configuration"
    "Operation History"
    "Manage EKS IAM Permissions"
    "Destroy Resources"
    "Exit"
)

# Source the retro menu
source "${PROJECT_ROOT}/aws/scripts/utils/retro-menu.sh"

echo "Testing Retro Menu..."
echo "Note: This is a test - selecting options won't execute actual operations."
echo

# Test the retro menu
if [[ -t 0 ]] && [[ -t 1 ]] && [[ "$TERM" != "dumb" ]]; then
    echo "Testing interactive retro menu..."
    selection=$(show_retro_menu)
    result=$?
    
    if [[ $result -eq 0 ]] && [[ -n "$selection" ]]; then
        echo
        echo "✓ Retro menu test successful!"
        echo "Selected: $selection"
    else
        echo
        echo "⚠ Interactive menu failed or cancelled, testing fallback..."
        selection=$(show_retro_text_fallback)
        if [[ $? -eq 0 ]] && [[ -n "$selection" ]]; then
            echo "✓ Fallback menu test successful!"
            echo "Selected: $selection"
        else
            echo "✗ Both menu tests failed"
            exit 1
        fi
    fi
else
    echo "Testing text fallback menu..."
    selection=$(show_retro_text_fallback)
    if [[ $? -eq 0 ]] && [[ -n "$selection" ]]; then
        echo "✓ Fallback menu test successful!"
        echo "Selected: $selection"
    else
        echo "✗ Menu test failed"
        exit 1
    fi
fi

echo
echo "🎉 Retro menu system is working correctly!"
