#!/usr/bin/env bash

set -euo pipefail

# Project root is the directory containing this script's parent
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

cd "$PROJECT_ROOT"

# Optional feature toggles for Terraform; if these environment variables are
# set, they will be passed through as -var flags. If unset, Terraform's
# variable defaults are used.
TF_VARS=()

# Best-effort check to see if a Boolean-like env var is disabled.
# Treats "false"/"0" (case-insensitive) as disabled; anything else is enabled.
is_disabled() {
  local v="${1:-}"
  # Normalize to lowercase in a way that works on older bash versions
  v=$(printf '%s' "$v" | tr '[:upper:]' '[:lower:]')
  case "$v" in
    false|0) return 0 ;;
    *)       return 1 ;;
  esac
}

if [[ -n "${ENABLE_RANCHER:-}" ]]; then
  TF_VARS+=("-var=enable_rancher=${ENABLE_RANCHER}")
fi

if [[ -n "${ENABLE_OBSERVABILITY:-}" ]]; then
  TF_VARS+=("-var=enable_observability=${ENABLE_OBSERVABILITY}")
fi

if [[ -n "${ENABLE_NEUVECTOR:-}" ]]; then
  TF_VARS+=("-var=enable_neuvector=${ENABLE_NEUVECTOR}")
fi

echo "[bootstrap] Running terraform plan..."
terraform plan "${TF_VARS[@]}"

echo "[bootstrap] Applying terraform changes..."
terraform apply -auto-approve "${TF_VARS[@]}"

echo "[bootstrap] Exporting KUBECONFIG..."
export KUBECONFIG="$PROJECT_ROOT/dmurgalabs_kube_config.yml"

echo "[bootstrap] Running smoke tests..."

# Get dynamic URLs from Terraform outputs
RANCHER_URL=$(terraform output -raw rancher_url 2>/dev/null || echo "")
OBS_URL=$(terraform output -raw observability_url 2>/dev/null || echo "")

# Rancher smoke test (only if not explicitly disabled)
if ! is_disabled "${ENABLE_RANCHER:-}"; then
  if [[ -n "$RANCHER_URL" ]]; then
    echo "[bootstrap] Testing Rancher at $RANCHER_URL"
    if curl -sk --max-time 30 "$RANCHER_URL" | head -n 1 | grep -qi "<!doctype html>"; then
      echo "[bootstrap] ✓ Rancher UI OK at $RANCHER_URL"
    else
      echo "[bootstrap] WARNING: Rancher UI did not return expected HTML at $RANCHER_URL" >&2
    fi
  else
    echo "[bootstrap] WARNING: Could not determine Rancher URL from Terraform outputs" >&2
  fi
else
  echo "[bootstrap] Skipping Rancher smoke test (ENABLE_RANCHER is false/0)."
fi

# Observability smoke test (only if not explicitly disabled; treat failure as warning)
if ! is_disabled "${ENABLE_OBSERVABILITY:-}"; then
  if [[ -n "$OBS_URL" ]]; then
    echo "[bootstrap] Testing Observability at $OBS_URL"
    if curl -sk --max-time 30 "$OBS_URL" | head -n 1 | grep -qi "<!doctype html>"; then
      echo "[bootstrap] ✓ Observability UI OK at $OBS_URL"
    else
      echo "[bootstrap] WARNING: Observability UI did not return expected HTML at $OBS_URL" >&2
    fi
  else
    echo "[bootstrap] WARNING: Could not determine Observability URL from Terraform outputs" >&2
  fi
else
  echo "[bootstrap] Skipping Observability smoke test (ENABLE_OBSERVABILITY is false/0)."
fi

echo "[bootstrap] Done."
