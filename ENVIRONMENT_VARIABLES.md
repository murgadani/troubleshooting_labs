# Environment Variables

## Overview
This Terraform project supports environment variables for controlling which components are deployed. This is useful for CI/CD pipelines or quick testing scenarios.

## Supported Variables

### Component Toggles
- `ENABLE_RANCHER` - Install Rancher Manager (default: `true`)
- `ENABLE_OBSERVABILITY` - Install SUSE Observability (default: `true`)
- `ENABLE_NEUVECTOR` - Install NeuVector (default: `false`)

### Usage with bootstrap.sh Script

The `bootstrap.sh` script recognizes these environment variables:

```bash
# Install only Rancher
ENABLE_RANCHER=true \
ENABLE_OBSERVABILITY=false \
ENABLE_NEUVECTOR=false \
./scripts/bootstrap.sh

# Install only Observability
ENABLE_RANCHER=false \
ENABLE_OBSERVABILITY=true \
ENABLE_NEUVECTOR=false \
./scripts/bootstrap.sh

# Install all components
ENABLE_RANCHER=true \
ENABLE_OBSERVABILITY=true \
ENABLE_NEUVECTOR=true \
./scripts/bootstrap.sh
```

Or export them:

```bash
export ENABLE_RANCHER=true
export ENABLE_OBSERVABILITY=false
export ENABLE_NEUVECTOR=true

./scripts/bootstrap.sh
```

### Usage with Terraform Directly

If using `terraform` commands directly (without bootstrap.sh), use the `TF_VAR_` prefix:

```bash
# Set environment variables
export TF_VAR_enable_rancher=true
export TF_VAR_enable_observability=false
export TF_VAR_enable_neuvector=true

# Run terraform
terraform apply
```

Or inline:

```bash
TF_VAR_enable_rancher=true \
TF_VAR_enable_observability=false \
TF_VAR_enable_neuvector=true \
terraform apply
```

### Alternative: Command-line Flags

You can also pass variables directly to Terraform:

```bash
terraform apply \
  -var="enable_rancher=true" \
  -var="enable_observability=false" \
  -var="enable_neuvector=true"
```

## Variable Precedence

Terraform variables are evaluated in this order (highest to lowest priority):

1. **Command-line flags**: `-var="enable_rancher=false"`
2. **Environment variables**: `TF_VAR_enable_rancher=false`
3. **terraform.tfvars file**: `enable_rancher = false`
4. **Variable defaults**: Defined in `variables.tf`

## Examples

### Testing Different Configurations

```bash
# Minimal setup - no applications
ENABLE_RANCHER=false \
ENABLE_OBSERVABILITY=false \
ENABLE_NEUVECTOR=false \
./scripts/bootstrap.sh

# Rancher only
ENABLE_RANCHER=true \
ENABLE_OBSERVABILITY=false \
./scripts/bootstrap.sh

# Observability only
ENABLE_RANCHER=false \
ENABLE_OBSERVABILITY=true \
./scripts/bootstrap.sh
```

### CI/CD Pipeline Example

```yaml
# GitHub Actions example
- name: Deploy with environment-specific config
  env:
    ENABLE_RANCHER: ${{ github.event.inputs.enable_rancher }}
    ENABLE_OBSERVABILITY: ${{ github.event.inputs.enable_observability }}
    ENABLE_NEUVECTOR: false
  run: ./scripts/bootstrap.sh
```

## Boolean Value Interpretation

The `bootstrap.sh` script treats values as follows:
- **Disabled**: `false`, `0` (case-insensitive)
- **Enabled**: Everything else (including `true`, `1`, `yes`, etc.)

Examples:
```bash
ENABLE_RANCHER=false    # Disabled
ENABLE_RANCHER=0        # Disabled
ENABLE_RANCHER=FALSE    # Disabled
ENABLE_RANCHER=true     # Enabled
ENABLE_RANCHER=1        # Enabled
ENABLE_RANCHER=yes      # Enabled (treated as enabled)
```

## Outputs Based on Configuration

The Terraform outputs will adjust based on what's enabled:

```bash
# If ENABLE_RANCHER=false
rancher_url = null
rancher_namespace = null

# If ENABLE_OBSERVABILITY=false
observability_url = null
```

## Smoke Tests

The `bootstrap.sh` script automatically runs smoke tests for enabled components and skips disabled ones:

```bash
ENABLE_RANCHER=true ENABLE_OBSERVABILITY=false ./scripts/bootstrap.sh

# Output:
# [bootstrap] Testing Rancher at https://rancher.35-236-58-238.nip.io/dashboard/
# [bootstrap] ✓ Rancher UI OK
# [bootstrap] Skipping Observability smoke test (ENABLE_OBSERVABILITY is false/0).
```

## Tips

### Quick Toggle Without Re-editing Files
```bash
# Instead of editing terraform.tfvars every time:
ENABLE_RANCHER=false terraform apply  # Won't work! Use TF_VAR_

# Correct way:
TF_VAR_enable_rancher=false terraform apply
```

### Persistent Configuration
For persistent settings, edit `terraform.tfvars`:
```hcl
enable_rancher       = true
enable_observability = false
enable_neuvector     = true
```

### One-off Overrides
Use environment variables to temporarily override:
```bash
# terraform.tfvars says enable_rancher=true
# But override for this run:
TF_VAR_enable_rancher=false terraform apply
```
