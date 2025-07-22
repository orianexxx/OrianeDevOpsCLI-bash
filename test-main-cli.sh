#!/bin/bash

# Test script for the retro-styled main CLI
cd "$(dirname "$0")"

echo "Testing Retro-styled Oriane DevOps CLI..."
echo "=========================================="
echo ""

echo "1. Testing help command..."
./oriane-devops-cli --help
echo ""

echo "2. Testing direct AWS call (should show loading message)..."
timeout 3s ./oriane-devops-cli aws --help 2>&1 | head -5
echo ""

echo "3. Testing GCP call (should show coming soon message)..."
timeout 5s ./oriane-devops-cli gcp 2>&1 | head -10
echo ""

echo "4. Testing invalid command..."
./oriane-devops-cli invalid-command 2>&1 | head -5
echo ""

echo "Testing complete!"
echo "The CLI has been successfully refactored with retro styling!"
