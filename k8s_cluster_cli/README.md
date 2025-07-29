# k8s_cluster_cli

A lightweight Bash CLI to bootstrap and manage Kubernetes clusters for both private and public network scenarios.

## Getting Started

### 1. Install prerequisites

Run the installer to ensure `kubectl` is available on your machine:

```bash
/absolute/path/to/install.sh
```

### 2. Create or update a cluster configuration

```bash
/absolute/path/to/functions/create_cluster.sh
```

The script will guide you through a few questions to set or update your kubeconfig context.

### 3. Interactive menu

Run the main CLI:

```bash
/absolute/path/to/oriane-k8s-cli
```

Navigate through menus with:
- ⬆️ Up arrow to move selection up
- ⬇️ Down arrow to move selection down
- ↩️ Enter or ➡️ Right arrow to confirm selection
- Q to go back/exit
- 🎨 Colorful UI with visual selection indicator

## Roadmap

- Network configuration generation
- CPU / GPU node pools
- Pod autoscaling templates
- Ingress and service manifests
- Support for Traefik, Helm, Terraform, and Argo CD

## Contributors

Alex Colls
