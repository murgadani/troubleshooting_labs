# Dynamic Cluster Sizing

## Overview
This project automatically adjusts the GKE cluster size based on which components are deployed, providing **significant cost savings** when running without SUSE Observability.

## How It Works

The cluster uses different node counts based on the `enable_observability` variable:

| Configuration | Nodes | Use Case | Estimated Monthly Cost* |
|---------------|-------|----------|------------------------|
| **With Observability** | 5 nodes (default) | Full monitoring stack | ~$360/month |
| **Without Observability** | 2 nodes (default) | Rancher/NeuVector only | ~$145/month |

*Estimated cost for `e2-highmem-2` instances in `us-west2` region. Actual costs may vary.

## Configuration

### Variables

Two variables control cluster sizing:

```hcl
# terraform.tfvars
instance_count = 5          # Used when enable_observability = true
instance_count_minimal = 2  # Used when enable_observability = false
```

### Automatic Selection

The cluster size is automatically chosen:

```hcl
# In locals
node_count = var.enable_observability ? var.instance_count : var.instance_count_minimal
```

## Examples

### Example 1: Minimal Setup (2 nodes)

```bash
# Deploy only Rancher and NeuVector
ENABLE_RANCHER=true \
ENABLE_OBSERVABILITY=false \
ENABLE_NEUVECTOR=true \
./scripts/bootstrap.sh
```

**Result:**
- 2 nodes deployed
- Runs: Rancher, NeuVector, nginx ingress, cert-manager
- **~60% cost savings** compared to full setup

**Output:**
```
node_count = 2
cluster_sizing = {
  nodes = 2
  node_type = "e2-highmem-2"
  observability_enabled = false
  sizing_mode = "minimal (without Observability)"
}
```

### Example 2: Full Setup (5 nodes)

```bash
# Deploy everything including Observability
ENABLE_RANCHER=true \
ENABLE_OBSERVABILITY=true \
ENABLE_NEUVECTOR=false \
./scripts/bootstrap.sh
```

**Result:**
- 5 nodes deployed
- Runs: Rancher, SUSE Observability (Kafka, ZooKeeper, ClickHouse, etc.), nginx ingress, cert-manager
- Full monitoring and observability capabilities

**Output:**
```
node_count = 5
cluster_sizing = {
  nodes = 5
  node_type = "e2-highmem-2"
  observability_enabled = true
  sizing_mode = "full (with Observability)"
}
```

## Why Different Sizes?

### SUSE Observability Resource Requirements

SUSE Observability is a **heavy** workload that includes:
- **Kafka** (3 brokers for high availability)
- **ZooKeeper** (3 nodes for Kafka coordination)
- **ClickHouse** (data warehouse for metrics)
- **Elasticsearch** (log storage and search)
- **Multiple microservices** (API, correlate, health, etc.)

These components require:
- High memory usage (multiple JVMs, ClickHouse cache)
- Persistent storage (PVCs for data retention)
- CPU for data processing

### Minimal Setup (Rancher/NeuVector Only)

Without Observability, the workload is much lighter:
- **Rancher**: Lightweight management UI + API
- **NeuVector**: Security scanning (moderate resource usage)
- **nginx ingress**: Minimal overhead
- **cert-manager**: Very light

## Customizing Node Counts

You can override the defaults in `terraform.tfvars`:

```hcl
# For larger Observability deployments
instance_count = 7

# For even more minimal setups (Rancher only)
instance_count_minimal = 1
```

Or via environment variables:

```bash
TF_VAR_instance_count=7 \
TF_VAR_instance_count_minimal=1 \
terraform apply
```

## Cost Optimization Strategies

### Strategy 1: Development/Testing
```bash
# Minimal setup for quick tests
ENABLE_OBSERVABILITY=false
instance_count_minimal = 1
```
**Savings: ~75% vs full setup**

### Strategy 2: Production Observability
```bash
# Scale up for production workloads
ENABLE_OBSERVABILITY=true
instance_count = 7
instance_type = "e2-highmem-4"  # Larger instances
```

### Strategy 3: Demo/Training
```bash
# Balanced setup with moderate resources
ENABLE_OBSERVABILITY=true
instance_count = 3
instance_count_minimal = 2
```

## Node Type Considerations

The default node type is `e2-highmem-2` (2 vCPU, 16 GB RAM). You can adjust based on needs:

| Node Type | vCPU | RAM | Use Case |
|-----------|------|-----|----------|
| `e2-medium` | 2 | 4 GB | Development only |
| `e2-highmem-2` | 2 | 16 GB | **Default - balanced** |
| `e2-highmem-4` | 4 | 32 GB | Heavy Observability load |
| `e2-standard-4` | 4 | 16 GB | CPU-heavy workloads |

## Monitoring Resource Usage

After deployment, check actual resource utilization:

```bash
# Node resource usage
kubectl top nodes

# Pod resource usage
kubectl top pods -A

# Check if nodes are under-utilized
kubectl describe nodes | grep -A 5 "Allocated resources"
```

## Troubleshooting

### Pods Pending (Insufficient Resources)

If you see pods in `Pending` state:

```bash
kubectl get pods -A | grep Pending
kubectl describe pod <pod-name> -n <namespace>
```

**Solution:** Increase node count:
```hcl
instance_count_minimal = 3  # Instead of 2
```

### Over-Provisioned Cluster

If nodes are mostly idle:

```bash
kubectl top nodes
# Shows <20% utilization
```

**Solution:** Reduce node count:
```hcl
instance_count_minimal = 1  # For very light workloads
```

### Out of Memory (OOMKilled)

If pods are being killed:

```bash
kubectl get events -A | grep OOMKilled
```

**Solution:** Use larger instance types:
```hcl
instance_type = "e2-highmem-4"
```

## Best Practices

1. **Start Small**: Begin with minimal nodes and scale up if needed
2. **Monitor First**: Deploy, observe resource usage, then adjust
3. **Match Environment to Needs**:
   - Dev/Test: Minimal setup (1-2 nodes)
   - Staging: Medium setup (3 nodes)
   - Production: Full setup (5+ nodes)
4. **Use Appropriate Node Types**: Don't over-provision RAM if you need CPU
5. **Consider Autoscaling**: For production, enable GKE autoscaling

## Viewing Current Configuration

Check the applied configuration:

```bash
# Via Terraform output
terraform output cluster_sizing

# Via kubectl
kubectl get nodes
kubectl top nodes
```
