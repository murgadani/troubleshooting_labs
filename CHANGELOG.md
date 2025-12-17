# Configuration Updates - November 2025

## Summary
Updated all components to latest versions and configured SUSE Observability for trial/test resource allocation.

## Version Updates

### Infrastructure Components
| Component | Previous Version | New Version | Notes |
|-----------|-----------------|-------------|-------|
| **Google Provider** | 5.33.0 | 6.14.1 | Major version upgrade |
| **Helm Provider** | 3.0.2 | 3.0.2 | Already latest |
| **Kubernetes Provider** | 2.38.0 | 2.38.0 | Already latest |

### Application Components
| Component | Version | Notes |
|-----------|---------|-------|
| **SUSE Observability Chart** | 2.6.2 | Pinned to latest stable |
| **SUSE Observability App** | 7.0.0-snapshot.20251030130227 | Latest from chart 2.6.2 |

## Configuration Changes

### 1. Trial/Test Resource Sizing ✅

**Changed:** `suse-observability-fixed-values.yaml`

- **Added:** `sizing.profile: "trial"` to enable test resource allocation
- **Removed:** Production-level resource overrides for server (2-4Gi) and receiver (512Mi-1Gi)
- **Result:** SUSE Observability will now use trial profile with optimized test resources

**Trial Profile Resources (from sizing_values.yaml):**
- Server: 5Gi memory, 1500m-3000m CPU
- Receiver: 1000Mi memory, 1000m-2000m CPU
- Elasticsearch: 2500Mi memory, 500m-1000m CPU
- Kafka: 2048Mi memory, 800m-1600m CPU
- HBase: 2250Mi memory, 500m-1500m CPU
- ClickHouse: 1 replica, 5Gi storage
- ZooKeeper: 1 replica, 2Gi storage
- Victoria Metrics: 10Gi storage, 3-day retention

### 2. Storage Configuration ✅

**Changed:** `suse-observability-fixed-values.yaml`

- **Added:** `storage.storageClass: "standard"` to ensure all PVCs use the GKE default storage class

### 3. Provider Updates ✅

**Changed:** `provider.tf`

- **Updated:** Google provider from 5.33.0 to 6.14.1
- **Impact:** Access to latest GKE features and bug fixes
- **Action Required:** Run `terraform init -upgrade` to update provider

### 4. Deployment Automation ✅

**Created:** `deploy-suse-observability.sh`

New automated deployment script that:
- Deploys SUSE Observability v2.6.2 with trial sizing
- Combines both sizing_values.yaml (trial profile) and fixed-values.yaml
- Provides clear status updates and access instructions
- Includes error handling and validation

**Usage:**
```bash
./deploy-suse-observability.sh
```

## Files Modified

1. `main.tf` - Updated infrastructure configuration for SUSE Observability
2. `provider.tf` - Updated Google provider to 6.14.1
3. `suse-observability-fixed-values.yaml` - Added trial sizing, removed production overrides
4. `deploy-suse-observability.sh` - NEW automated deployment script
5. `CHANGELOG.md` - NEW this file

## Migration Steps

### For Existing Deployments

If you already have infrastructure deployed:

1. **Backup current state:**
   ```bash
   terraform state pull > terraform.state.backup
   kubectl get all -n suse-observability -o yaml > suse-observability-backup.yaml
   ```

2. **Update Terraform:**
   ```bash
   terraform init -upgrade
   terraform plan  # Review changes
   terraform apply
   ```

3. **Redeploy SUSE Observability** (if already installed):
   ```bash
   helm uninstall suse-observability -n suse-observability
   ./deploy-suse-observability.sh
   ```

### For New Deployments

Simply run:
```bash
terraform init -upgrade
terraform apply -auto-approve
./deploy-suse-observability.sh
```

## Breaking Changes

⚠️ **Google Provider 6.x**: Some minor API changes from v5 to v6. Review Terraform plan carefully.

⚠️ **Resource Allocation**: Switching to trial profile will significantly reduce resource requests/limits. Existing deployments should be redeployed.

## Verification

After deployment, verify:

1. **SUSE Observability sizing:**
   ```bash
   kubectl get pods -n suse-observability -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.spec.containers[0].resources}{"\n"}{end}'
   ```
   Should show trial-sized resources

2. **Chart version:**
   ```bash
   helm list -n suse-observability
   ```
   Expected: Chart version 2.6.2

## Resource Comparison

### Before (Production Overrides)
- Server: 2-4Gi memory, 1-2 CPU
- Receiver: 512Mi-1Gi memory, 0.2-0.5 CPU
- No sizing profile specified
- Custom resource definitions

### After (Trial Profile)
- Server: 5Gi memory, 1.5-3 CPU
- Receiver: 1000Mi memory, 1-2 CPU
- Standardized trial profile
- All resources properly sized for testing
- Reduced replication factors (1 replica for most components)
- Smaller storage allocations

## Notes

- Trial profile is optimized for **test environments** with 5 nodes
- Replication factors are set to 1 for non-HA deployment
- Storage sizes are reduced for cost efficiency in testing
- 3-day retention periods for traces and metrics
- Not recommended for production workloads
