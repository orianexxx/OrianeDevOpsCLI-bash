#!/usr/bin/env python3
"""
Test script for infrastructure monitors (VPC, Route53, Amplify).

This script tests the basic functionality of the infrastructure monitoring modules.
"""

import sys
import os
from pathlib import Path
import traceback

# Add project root to path
project_root = Path(__file__).parent
sys.path.insert(0, str(project_root))

try:
    from monitors.vpc.vpc_monitor import VPCMonitor
    from monitors.route53.route53_monitor import Route53Monitor  
    from monitors.amplify.amplify_monitor import AmplifyMonitor
    from utils import setup_logging
except ImportError as e:
    print(f"Import error: {e}")
    print(f"Make sure you're running this from the project root directory.")
    sys.exit(1)


def test_vpc_monitor():
    """Test VPC monitor initialization and basic functionality."""
    print("Testing VPC Monitor...")
    try:
        # Test initialization
        monitor = VPCMonitor(regions=['us-east-1'])  # Test with single region
        print("✓ VPC Monitor initialized successfully")
        
        # Test getting default VPC (this should work in most AWS accounts)
        default_vpc = monitor.get_default_vpc('us-east-1')
        if default_vpc:
            print(f"✓ Found default VPC: {default_vpc['vpc_id']}")
        else:
            print("✓ No default VPC found (this is normal)")
        
        print("✓ VPC Monitor tests passed")
        return True
        
    except Exception as e:
        print(f"✗ VPC Monitor test failed: {str(e)}")
        traceback.print_exc()
        return False


def test_route53_monitor():
    """Test Route53 monitor initialization and basic functionality."""
    print("Testing Route53 Monitor...")
    try:
        # Test initialization
        monitor = Route53Monitor()
        print("✓ Route53 Monitor initialized successfully")
        
        # Test getting hosted zones (basic API call)
        hosted_zones = monitor._get_hosted_zones(include_records=False)
        if isinstance(hosted_zones, list):
            print(f"✓ Retrieved {len(hosted_zones)} hosted zones")
        else:
            print("✓ Route53 API call completed")
        
        print("✓ Route53 Monitor tests passed")
        return True
        
    except Exception as e:
        print(f"✗ Route53 Monitor test failed: {str(e)}")
        traceback.print_exc()
        return False


def test_amplify_monitor():
    """Test Amplify monitor initialization and basic functionality."""
    print("Testing Amplify Monitor...")
    try:
        # Test initialization
        monitor = AmplifyMonitor(regions=['us-east-1'])  # Test with single region
        print("✓ Amplify Monitor initialized successfully")
        
        # Test getting apps (this might return empty list if Amplify not used)
        apps = monitor._get_region_apps('us-east-1')
        if isinstance(apps, list):
            print(f"✓ Retrieved {len(apps)} Amplify apps")
        else:
            print("✓ Amplify API call completed")
        
        print("✓ Amplify Monitor tests passed")
        return True
        
    except Exception as e:
        # Amplify might not be available in all regions, so this is acceptable
        if 'is not supported' in str(e) or 'InvalidAction' in str(e):
            print("✓ Amplify service not available (expected in some regions)")
            return True
        print(f"✗ Amplify Monitor test failed: {str(e)}")
        traceback.print_exc()
        return False


def main():
    """Run all infrastructure monitor tests."""
    print("Infrastructure Monitor Test Suite")
    print("=" * 40)
    
    logger = setup_logging()
    logger.info("Starting infrastructure monitor tests")
    
    tests = [
        ("VPC Monitor", test_vpc_monitor),
        ("Route53 Monitor", test_route53_monitor),
        ("Amplify Monitor", test_amplify_monitor)
    ]
    
    passed = 0
    failed = 0
    
    for test_name, test_func in tests:
        print(f"\n--- {test_name} ---")
        try:
            if test_func():
                passed += 1
            else:
                failed += 1
        except Exception as e:
            print(f"✗ {test_name} crashed: {str(e)}")
            failed += 1
    
    print(f"\n{'='*40}")
    print(f"Test Results: {passed} passed, {failed} failed")
    
    if failed == 0:
        print("🎉 All infrastructure monitor tests passed!")
        logger.info("All infrastructure monitor tests completed successfully")
        return 0
    else:
        print(f"❌ {failed} tests failed")
        logger.error(f"{failed} infrastructure monitor tests failed")
        return 1


if __name__ == "__main__":
    sys.exit(main())
