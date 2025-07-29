#!/usr/bin/env bash
# tests/create_cluster.test.sh - Unit test for create_cluster function script.
# This test stubs kubectl to avoid interacting with real clusters.
set -euo pipefail

printf "\n💡 Running create_cluster test ...\n"

TMP_DIR=$(mktemp -d)
export KUBECONFIG="$TMP_DIR/kubeconfig"
touch "$KUBECONFIG"

# Create stub kubectl binary
STUB_BIN="$TMP_DIR/bin"
mkdir -p "$STUB_BIN"
export PATH="$STUB_BIN:$PATH"
cat >"$STUB_BIN/kubectl" <<'KUBE'
#!/usr/bin/env bash
set -euo pipefail
cmd=$1; shift || true
case "$cmd" in
  version)
    echo 'Client Version: v1.30.0'
    ;;
  config)
    exit 0 ;;  # pretend success on any config subcommand
  cluster-info)
    echo 'Kubernetes control plane is running at https://127.0.0.1:6443' ;;
  *) ;; # noop
esac
exit 0
KUBE
chmod +x "$STUB_BIN/kubectl"

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
OUTPUT=$(printf 'test-cluster\nhttps://127.0.0.1:6443\n\nmy-namespace\n' | bash "$ROOT_DIR/src/commands/create_cluster.sh")

grep -q "Cluster 'test-cluster' configured" <<<"$OUTPUT" && printf "✅ create_cluster.test.sh PASSED\n" || { echo "❌ create_cluster.test.sh FAILED" >&2; echo "$OUTPUT"; exit 1; }
