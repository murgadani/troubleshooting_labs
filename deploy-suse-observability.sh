#!/bin/bash

# Deploy SUSE Observability with trial sizing profile
# This script deploys SUSE Observability using the trial/test resource allocation profile

set -e

# Configuration
CHART_VERSION="2.6.2"
NAMESPACE="suse-observability"
RELEASE_NAME="suse-observability"
# Allow overriding kubeconfig path via KUBECONFIG; fall back to local file
KUBECONFIG_FILE="${KUBECONFIG:-./dmurgalabs_kube_config.yml}"

# Values files as described in the SUSE Observability Helm documentation.
# Assumes baseConfig_values.yaml, sizing_values.yaml and affinity_values.yaml
# were already generated with the suse-observability-values chart.
VALUES_DIR="./suse-observability-values/templates"
INGRESS_VALUES_FILE="./ingress_values.yaml"
INGRESS_OTEL_VALUES_FILE="./ingress_otel_values.yaml"
FIXED_VALUES_FILE="./suse-observability-fixed-values.yaml"

# Single source for the external hostname; should match Terraform variable
# observability_hostname and the host in ingress/baseConfig values.
OBSERVABILITY_HOSTNAME="${OBSERVABILITY_HOSTNAME:-observability.dmurgalabs.com}"

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}SUSE Observability Deployment Script${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""

# Check if kubeconfig exists
if [ ! -f "$KUBECONFIG_FILE" ]; then
    echo -e "${RED}Error: Kubeconfig file not found at $KUBECONFIG_FILE${NC}"
    echo -e "${YELLOW}Please run 'terraform apply' first to create the GKE cluster${NC}"
    exit 1
fi

export KUBECONFIG="$KUBECONFIG_FILE"

# Check that required values files exist
for f in \
    "$VALUES_DIR/baseConfig_values.yaml" \
    "$VALUES_DIR/sizing_values.yaml" \
    "$VALUES_DIR/affinity_values.yaml" \
    "$INGRESS_VALUES_FILE" \
    "$INGRESS_OTEL_VALUES_FILE" \
    "$FIXED_VALUES_FILE"; do
  if [ ! -f "$f" ]; then
    echo -e "${RED}Error: Required values file not found: $f${NC}"
    echo -e "${YELLOW}Make sure you have generated the suse-observability-values chart and that ingress/fixed values files exist.${NC}"
    exit 1
  fi
done

# Verify cluster connectivity
echo -e "${YELLOW}Verifying cluster connectivity...${NC}"
if ! kubectl cluster-info &> /dev/null; then
    echo -e "${RED}Error: Cannot connect to cluster${NC}"
    exit 1
fi
echo -e "${GREEN}✓ Cluster connectivity verified${NC}"
echo ""

# Update Helm repo
echo -e "${YELLOW}Updating SUSE Observability Helm repository...${NC}"
helm repo add suse-observability https://charts.rancher.com/server-charts/prime/suse-observability 2>/dev/null || true
helm repo update suse-observability
echo -e "${GREEN}✓ Helm repo updated${NC}"
echo ""

# Display configuration
echo -e "${YELLOW}Deployment Configuration:${NC}"
echo "  Chart Version: $CHART_VERSION"
echo "  Namespace: $NAMESPACE"
echo "  Release Name: $RELEASE_NAME"
echo "  Sizing Profile: trial"
echo "  Storage Class: standard (GKE default)"
echo ""

# Deploy SUSE Observability
echo -e "${YELLOW}Deploying SUSE Observability...${NC}"
helm upgrade --install "$RELEASE_NAME" \
  suse-observability/suse-observability \
  --version "$CHART_VERSION" \
  --namespace "$NAMESPACE" \
  --create-namespace \
  --timeout 15m \
  -f "$INGRESS_VALUES_FILE" \
  -f "$INGRESS_OTEL_VALUES_FILE" \
  -f "$VALUES_DIR/baseConfig_values.yaml" \
  -f "$VALUES_DIR/sizing_values.yaml" \
  -f "$VALUES_DIR/affinity_values.yaml" \
  -f "$FIXED_VALUES_FILE" \
  --wait

echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}✓ Deployment Successful!${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""

# Display status
echo -e "${YELLOW}Current pod status:${NC}"
kubectl get pods -n "$NAMESPACE"
echo ""

# Display PVC status
echo -e "${YELLOW}Persistent Volume Claims:${NC}"
kubectl get pvc -n "$NAMESPACE"
echo ""

# Display access instructions
echo -e "${GREEN}Access Instructions:${NC}"
echo ""
echo "1. Wait for all pods to be ready:"
echo "   kubectl get pods -n $NAMESPACE -w"
echo ""
echo "2. Access SUSE Observability via ingress (once DNS and TLS are configured):"
echo "   https://$OBSERVABILITY_HOSTNAME"
echo ""
echo "   or, for local testing without DNS, you can still port-forward:"
echo "   kubectl port-forward -n $NAMESPACE svc/suse-observability-server 8080:8080"
echo "   then open: http://localhost:8080"
echo ""
echo -e "${YELLOW}Note: This is a trial/test deployment with reduced resource allocation${NC}"
