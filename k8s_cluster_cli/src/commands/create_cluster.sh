#!/usr/bin/env bash
# functions/create_cluster.sh - Interactive helper to create or update a Kubernetes cluster kubeconfig entry.

set -euo pipefail

bold() { printf "\e[1m%s\e[0m\n" "$1"; }
info() { printf "[\e[34mINFO\e[0m] %s\n" "$1"; }
warn() { printf "[\e[33mWARN\e[0m] %s\n" "$1"; }
error() { printf "[\e[31mERROR\e[0m] %s\n" "$1"; }

prompt() {
  local var_name=$1 prompt_text=$2 default_value=${3:-}
  if [[ -n "$default_value" ]]; then
    read -rp "${prompt_text} [${default_value}]: " input
    export "$var_name"="${input:-$default_value}"
  else
    read -rp "${prompt_text}: " input
    export "$var_name"="$input"
  fi
}

validate_kubectl() {
  if ! command -v kubectl >/dev/null 2>&1; then
    error "kubectl not found. Please run /absolute/path/to/install.sh first."
    exit 1
  fi
}

create_or_update_cluster() {
  prompt CLUSTER_NAME "Enter cluster name"
  prompt SERVER_ENDPOINT "Enter API server endpoint (e.g. https://api.example.com:6443)"
  prompt CA_FILE "Enter path to certificate authority file (optional, leave blank if none)" ""
  prompt DEFAULT_NAMESPACE "Enter default namespace" "default"

  if kubectl config get-clusters | grep -qx "$CLUSTER_NAME"; then
    bold "Cluster '$CLUSTER_NAME' already exists – updating configuration ..."
  else
    bold "Creating new cluster entry '$CLUSTER_NAME' ..."
  fi

  set_cluster_args=("kubectl" "config" "set-cluster" "$CLUSTER_NAME" "--server=$SERVER_ENDPOINT")
  [[ -n "$CA_FILE" ]] && set_cluster_args+=("--certificate-authority=$CA_FILE" "--embed-certs=true")
  "${set_cluster_args[@]}" >/dev/null

  kubectl config set-context "$CLUSTER_NAME" --cluster="$CLUSTER_NAME" --namespace="$DEFAULT_NAMESPACE" >/dev/null
  kubectl config use-context "$CLUSTER_NAME" >/dev/null

  bold "Verifying cluster connectivity ..."
  if kubectl cluster-info >/dev/null 2>&1; then
    info "Cluster '$CLUSTER_NAME' configured and reachable ✅"
  else
    warn "Cluster '$CLUSTER_NAME' configured but not reachable. Please verify the endpoint and your network connectivity."
  fi
}

main() {
  validate_kubectl
  create_or_update_cluster
}

main "$@"
