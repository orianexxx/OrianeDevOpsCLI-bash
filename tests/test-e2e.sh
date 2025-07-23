#!/bin/bash

# End-to-end test for Kubernetes configuration generation
echo "Running end-to-end test..."
echo "======================================"

# 1. Setup - Create a dummy .env.k8s file
cat > .env.k8s <<EOF
GPU_INSTANCE_TYPES="g5.xlarge,g5.2xlarge,g5.4xlarge"
EOF

# 2. Installation - Run the installer
./installer.sh > /dev/null 2>&1

# 3. Execution - Run the Kubernetes configuration generator
/usr/local/bin/oriane-devops-cli aws > /dev/null 2>&1 <<EOF
6





n
n
EOF

# 4. Verification - Check the generated GPU deployment
if grep -q 'values: ["g5.xlarge", "g5.2xlarge", "g5.4xlarge"]' kubernetes/deployment-gpu.yaml; then
    echo "✅ GPU instance types correctly set in deployment-gpu.yaml"
else
    echo "❌ GPU instance types not correctly set in deployment-gpu.yaml"
fi

# 5. Cleanup
rm .env.k8s
rm -rf kubernetes
sudo rm -rf /usr/local/lib/oriane-devops-cli
sudo rm /usr/local/bin/oriane-devops-cli
sudo rm /usr/local/bin/oriane-aws-cli
