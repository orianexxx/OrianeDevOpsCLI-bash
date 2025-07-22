#!/bin/bash

# Test script for AWS system status monitoring
# This script tests all monitoring functions

echo "=== Testing AWS System Status Monitoring ==="
echo "Date: $(date)"
echo

# Test individual services
echo "1. Testing EC2 monitoring..."
./aws/scripts/monitoring/check_system_status.sh ec2
echo

echo "2. Testing EKS monitoring..."
./aws/scripts/monitoring/check_system_status.sh eks
echo

echo "3. Testing ECS monitoring..."
./aws/scripts/monitoring/check_system_status.sh ecs
echo

echo "4. Testing all services monitoring..."
./aws/scripts/monitoring/check_system_status.sh all
echo

echo "=== Monitoring tests completed ==="
