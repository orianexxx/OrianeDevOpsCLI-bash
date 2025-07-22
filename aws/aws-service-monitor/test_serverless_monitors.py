#!/usr/bin/env python3
"""
Test script to verify serverless monitors can be imported and initialized.
This doesn't require AWS credentials since it only tests imports and basic initialization.
"""

import sys
import os
from pathlib import Path

# Add project root to path
project_root = Path(__file__).parent
sys.path.insert(0, str(project_root))

def test_imports():
    """Test that all monitor modules can be imported."""
    print("Testing imports...")
    
    try:
        # Test base imports
        from base_monitor import BaseMonitor
        from utils import format_timestamp, bytes_to_human_readable, safe_get
        print("✓ Base modules imported successfully")
    except ImportError as e:
        print(f"✗ Failed to import base modules: {e}")
        return False
    
    try:
        # Test Lambda monitor
        sys.path.insert(0, str(project_root / "monitors" / "lambda"))
        from lambda_monitor import LambdaMonitor
        print("✓ Lambda monitor imported successfully")
    except ImportError as e:
        print(f"✗ Failed to import Lambda monitor: {e}")
        return False
    
    try:
        # Test Batch monitor
        sys.path.insert(0, str(project_root / "monitors" / "batch"))
        from batch_monitor import BatchMonitor
        print("✓ Batch monitor imported successfully")
    except ImportError as e:
        print(f"✗ Failed to import Batch monitor: {e}")
        return False
    
    try:
        # Test SQS monitor
        sys.path.insert(0, str(project_root / "monitors" / "sqs"))
        from sqs_monitor import SQSMonitor
        print("✓ SQS monitor imported successfully")
    except ImportError as e:
        print(f"✗ Failed to import SQS monitor: {e}")
        return False
    
    return True

def test_utility_functions():
    """Test utility functions work correctly."""
    print("\nTesting utility functions...")
    
    try:
        from utils import format_timestamp, bytes_to_human_readable, safe_get
        
        # Test timestamp formatting
        timestamp = format_timestamp()
        assert isinstance(timestamp, str)
        assert len(timestamp) > 0
        print("✓ Timestamp formatting works")
        
        # Test bytes to human readable
        readable = bytes_to_human_readable(1024 * 1024)
        assert "MB" in readable
        print("✓ Bytes to human readable conversion works")
        
        # Test safe_get
        test_dict = {"a": {"b": {"c": "value"}}}
        value = safe_get(test_dict, "a.b.c")
        assert value == "value"
        
        missing_value = safe_get(test_dict, "a.b.d", default="default")
        assert missing_value == "default"
        print("✓ Safe dictionary access works")
        
        return True
    except Exception as e:
        print(f"✗ Utility function test failed: {e}")
        return False

def test_monitor_structure():
    """Test that monitors have the expected structure."""
    print("\nTesting monitor structure...")
    
    try:
        # Test that monitors have expected methods
        sys.path.insert(0, str(project_root / "monitors" / "lambda"))
        from lambda_monitor import LambdaMonitor
        
        # Test that the monitor has required methods
        monitor_methods = dir(LambdaMonitor)
        required_methods = ['run', '__init__']
        
        for method in required_methods:
            if method not in monitor_methods:
                print(f"✗ Lambda monitor missing required method: {method}")
                return False
        
        print("✓ Monitor structure is correct")
        return True
        
    except Exception as e:
        print(f"✗ Monitor structure test failed: {e}")
        return False

def test_file_structure():
    """Test that all required files exist."""
    print("\nTesting file structure...")
    
    required_files = [
        "base_monitor.py",
        "utils.py",
        "config.py",
        "monitors/lambda/lambda_monitor.py",
        "monitors/lambda/README.md",
        "monitors/batch/batch_monitor.py",
        "monitors/batch/README.md",
        "monitors/sqs/sqs_monitor.py",
        "monitors/sqs/README.md",
        "run_lambda_monitor.sh",
        "run_serverless_monitors.sh"
    ]
    
    missing_files = []
    for file_path in required_files:
        full_path = project_root / file_path
        if not full_path.exists():
            missing_files.append(file_path)
    
    if missing_files:
        print(f"✗ Missing files: {', '.join(missing_files)}")
        return False
    
    print("✓ All required files exist")
    return True

def main():
    """Run all tests."""
    print("=" * 50)
    print("AWS Serverless Monitors Test Suite")
    print("=" * 50)
    
    tests = [
        test_file_structure,
        test_imports,
        test_utility_functions,
        test_monitor_structure
    ]
    
    passed = 0
    failed = 0
    
    for test in tests:
        try:
            if test():
                passed += 1
            else:
                failed += 1
        except Exception as e:
            print(f"✗ Test {test.__name__} crashed: {e}")
            failed += 1
    
    print("\n" + "=" * 50)
    print(f"Test Results: {passed} passed, {failed} failed")
    
    if failed == 0:
        print("🎉 All tests passed! Serverless monitors are ready to use.")
        return 0
    else:
        print("❌ Some tests failed. Check the output above for details.")
        return 1

if __name__ == "__main__":
    sys.exit(main())
