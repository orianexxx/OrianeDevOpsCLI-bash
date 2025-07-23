#!/bin/bash

# Final corrected non-interactive end-to-end test for Kubernetes configuration generation
echo "Running final corrected non-interactive end-to-end test..."
echo "======================================"

# 1. Setup
cat > .env.k8s <<EOF
GPU_INSTANCE_TYPES="g5.xlarge,g5.2xlarge,g5.4xlarge,g5.8xlarge"
EOF

# 2. Installation
sudo ./installer.sh > /dev/null 2>&1

# 3. Execution (non-interactive)
/usr/local/lib/oriane-devops-cli/aws/scripts/deploy/generate-k8s-config.sh --non-interactive

# 4. Verification
if grep -q 'values:.*g5.xlarge.*g5.2xlarge.*g5.4xlarge.*g5.8xlarge' kubernetes/deployment-gpu.yaml; then
    echo "✅ GPU instance types correctly set in deployment-gpu.yaml"
else
    echo "❌ GPU instance types not correctly set in deployment-gpu.yaml"
    cat kubernetes/deployment-gpu.yaml
fi

# 5. Cleanup
rm .env.k8s
rm -rf kubernetes
sudo rm -rf /usr/local/lib/oriane-devops-cli
sudo rm /usr/local/bin/oriane-devops-cli
sudo rm /usr/local/bin/oriane-aws-cli
