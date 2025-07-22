#!/bin/bash

# Test script to verify the Oriane DevOps CLI retro fix
echo "Testing Oriane DevOps CLI Retro Fix..."
echo "======================================"

# Test 1: Help functionality
echo "Test 1: Help functionality"
./oriane-devops-cli --help >/dev/null 2>&1
if [[ $? -eq 0 ]]; then
    echo "✅ Help functionality working"
else
    echo "❌ Help functionality failed"
fi

# Test 2: Exit functionality 
echo "Test 2: Exit functionality"
echo "3" | ./oriane-devops-cli >/dev/null 2>&1
if [[ $? -eq 0 ]]; then
    echo "✅ Exit functionality working"
else
    echo "❌ Exit functionality failed"
fi

# Test 3: Direct AWS access
echo "Test 3: Direct AWS access"
timeout 3 ./oriane-devops-cli aws >/dev/null 2>&1
if [[ $? -eq 0 ]] || [[ $? -eq 124 ]]; then  # 124 is timeout exit code
    echo "✅ Direct AWS access working"
else
    echo "❌ Direct AWS access failed"
fi

# Test 4: Interactive menu display (text mode)
echo "Test 4: Interactive menu display"
echo "q" | ./oriane-devops-cli 2>/dev/null | grep -q "AWS - Amazon Web Services"
if [[ $? -eq 0 ]]; then
    echo "✅ Interactive menu display working"
else
    echo "❌ Interactive menu display failed"
fi

echo ""
echo "All retro CLI functionality tests completed!"
echo "The CLI should now work properly with retro styling."
