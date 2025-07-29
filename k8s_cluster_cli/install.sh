#!/usr/bin/env bash
# install.sh - Ensure required CLI dependencies are installed.
# Currently installs only kubectl. Additional CLIs will be added over time.

set -euo pipefail

bold() { printf "\e[1m%s\e[0m\n" "$1"; }
info() { printf "[\e[34mINFO\e[0m] %s\n" "$1"; }
warn() { printf "[\e[33mWARN\e[0m] %s\n" "$1"; }
error() { printf "[\e[31mERROR\e[0m] %s\n" "$1"; }

ensure_kubectl() {
  if command -v kubectl >/dev/null 2>&1; then
    info "kubectl already installed: $(kubectl version --client --short)"
    return 0
  fi

  bold "kubectl not found. Installing kubectl (stable) ..."

  # Detect OS / Architecture (currently Linux x86_64 is supported)
  OS=$(uname | tr '[:upper:]' '[:lower:]')
  ARCH=$(uname -m)

  case "$ARCH" in
    x86_64|amd64) ARCH=amd64;;
    arm64|aarch64) ARCH=arm64;;
    *)
      error "Unsupported architecture: $ARCH"
      exit 1
      ;;
  esac

  KUBECTL_VERSION=$(curl -sSL https://dl.k8s.io/release/stable.txt)
  DOWNLOAD_URL="https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/${OS}/${ARCH}/kubectl"

  tmp_dir=$(mktemp -d)
  curl -L "$DOWNLOAD_URL" -o "$tmp_dir/kubectl"
  chmod +x "$tmp_dir/kubectl"

  sudo mv "$tmp_dir/kubectl" /usr/local/bin/kubectl
  info "kubectl $(kubectl version --client --short) successfully installed."
}

main() {
  bold "Starting dependency installation ..."
  ensure_kubectl
  bold "All dependencies are installed ✅"
}

main "$@"
