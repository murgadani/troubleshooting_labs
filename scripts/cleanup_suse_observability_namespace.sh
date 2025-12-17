#!/usr/bin/env bash

set -euo pipefail

NAMESPACE="suse-observability"

cat <<EOF
[cleanup] This script will force-delete the namespace "$NAMESPACE" by:
  - Removing any finalizers from the Namespace resource
  - Requesting deletion of the namespace without waiting

IMPORTANT:
  - Make sure your KUBECONFIG points at the correct cluster
    (e.g. export KUBECONFIG="$(pwd)/dmurgalabs_kube_config.yml" in this repo)
  - Only run this if Terraform/apply is failing because the namespace is stuck in Terminating
EOF

echo ""
echo "[cleanup] Checking namespace status..."
if ! kubectl get ns "$NAMESPACE" >/dev/null 2>&1; then
  echo "[cleanup] Namespace $NAMESPACE does not exist; nothing to do."
  exit 0
fi

kubectl get ns "$NAMESPACE" -o wide

echo "[cleanup] Patching namespace to remove finalizers..."
kubectl patch namespace "$NAMESPACE" \
  -p '{"metadata":{"finalizers":[]}}' \
  --type=merge || true

echo "[cleanup] Requesting namespace deletion (non-blocking)..."
kubectl delete namespace "$NAMESPACE" --wait=false || true

echo "[cleanup] Current namespaces:"
kubectl get ns

echo "[cleanup] If the namespace still appears as Terminating after a minute, you may need to rerun this script."
