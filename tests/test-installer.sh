#!/bin/bash

# Test script to verify the installer's .env.k8s handling
echo "Testing .env.k8s installation..."
echo "======================================"

# Create a dummy .env.k8s file
cat > .env.k8s <<EOF
GPU_INSTANCE_TYPES="g5.xlarge,g5.2xlarge"
EOF

# Run the installer
./installer.sh > /dev/null 2>&1

# Check if .env.k8s was copied to the library directory
if [[ -f "/usr/local/lib/oriane-devops-cli/.env.k8s" ]]; then
    echo "✅ .env.k8s was copied to the library directory"
else
    echo "❌ .env.k8s was not copied to the library directory"
fi

# Clean up
rm .env.k8s
sudo rm -rf /usr/local/lib/oriane-devops-cli
sudo rm /usr/local/bin/oriane-devops-cli
sudo rm /usr/local/bin/oriane-aws-cli
