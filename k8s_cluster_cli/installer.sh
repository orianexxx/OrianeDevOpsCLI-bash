#!/usr/bin/env bash

# Installer for the k8s_cluster_cli

# Check if the user is root
if [ "$EUID" -ne 0 ]; then
    echo "Please run as root"
    exit 1
fi

# Check if the user has sudo privileges

