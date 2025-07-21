#!/bin/bash

# Script to check AWS system status

# Function to describe EC2 instances
check_ec2_instances() {
    echo "Checking EC2 Instances..."
    aws ec2 describe-instances --query \"Reservations[*].Instances[*].{Instance:InstanceId,Type:InstanceType,State:State.Name,Name:Tags[?Key=='Name']|[0].Value}\"
}

# Function to describe running ECS services
check_ecs_services() {
    echo "Checking ECS Services..."
    clusters=$(aws ecs list-clusters --query "clusterArns[]" --output text)
    for cluster in $clusters; do
        echo "Cluster: $cluster"
        aws ecs list-services --cluster $cluster --query "serviceArns[]" --output text \
            | xargs -n1 -I{} aws ecs describe-services --cluster $cluster --services {} \
            --query "services[*].{ServiceArn:serviceArn, Status:status, RunningCount:runningCount, PendingCount:pendingCount}"
    done
}

# Check the AWS systems based on choice
case "$1" in
    "ec2")
        check_ec2_instances
        ;;
    "ecs")
        check_ecs_services
        ;;
    "all")
        check_ec2_instances
        check_ecs_services
        ;;
    *)
        echo "Usage: $0 {ec2|ecs|all}"
        exit 1
        ;;
esac

