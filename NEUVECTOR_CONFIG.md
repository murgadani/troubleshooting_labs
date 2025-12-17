# NeuVector Configuration

## Overview
NeuVector is configured in this Terraform project with nginx ingress and nip.io DNS for external access.

## Persistent Configuration Files

### 1. **main.tf**
Contains the NeuVector Helm release and ingress configuration:
- Generates `neuvector-ingress-values.yaml` from template
- Deploys NeuVector via Helm with custom values
- Depends on nginx ingress controller
- Automatically generates hostname based on LoadBalancer IP

Key sections:
```hcl
# Lines 116-157: NeuVector ingress values file generation and Helm release
resource "local_file" "neuvector_ingress_values"
resource "helm_release" "neuvector"
```

### 2. **neuvector-ingress-values.yaml.tpl**
Template file that generates the NeuVector ingress configuration:
- **Critical Fix**: Sets `CTRL_SERVER_PORT: "1234"` to match controller
- Enables ingress with nginx ingressClassName
- Configures WebSocket support (long timeouts)
- Sets backend protocol to HTTPS
- Host is dynamically generated: `neuvector.${ip_dashed}.nip.io`

### 3. **terraform.tfvars**
Contains the feature toggle and password:
```hcl
enable_neuvector = true
neuvector_password = "Nelo1234@1234@"
```

### 4. **outputs.tf**
Exports NeuVector access information:
```hcl
output "neuvector_hostname"
output "neuvector_url"
```

### 5. **variables.tf**
Defines the NeuVector variables (no changes needed, uses defaults).

## How It Works

### Architecture
```
Browser → https://neuvector.35-236-92-148.nip.io/
    ↓
nip.io DNS → Resolves to 35.236.92.148
    ↓
nginx Ingress Controller (LoadBalancer)
    ↓ Routes by Host header
nginx Ingress (neuvector-webui-ingress)
    ↓ Backend protocol: HTTPS, port 8443
NeuVector Manager Service (neuvector-service-webui:8443)
    ↓ Connects to controller on port 1234
NeuVector Controller (neuvector-svc-controller:1234)
```

### Key Configuration Points

1. **Port Configuration** (CRITICAL):
   - Controller listens on port `1234` (set via `CTRL_SERVER_PORT` env)
   - Manager must connect to port `1234` (configured in template)
   - WebUI serves on port `8443` (HTTPS)

2. **Ingress Annotations**:
   ```yaml
   nginx.ingress.kubernetes.io/backend-protocol: "HTTPS"
   nginx.ingress.kubernetes.io/proxy-send-timeout: "3600"
   nginx.ingress.kubernetes.io/proxy-read-timeout: "3600"
   nginx.ingress.kubernetes.io/proxy-connect-timeout: "3600"
   nginx.ingress.kubernetes.io/proxy-body-size: "0"
   nginx.ingress.kubernetes.io/ssl-redirect: "false"
   ```

3. **Hostname Generation**:
   ```hcl
   locals {
     ingress_ip = data.kubernetes_service.ingress_nginx.status[0].load_balancer[0].ingress[0].ip
     ip_dashed = replace(local.ingress_ip, ".", "-")
     neuvector_hostname = "neuvector.${local.ip_dashed}.nip.io"
   }
   ```

## Access Information

**URL**: `https://neuvector.35-236-92-148.nip.io/`  
**Username**: `admin`  
**Password**: `Nelo1234@1234@` (from `terraform.tfvars`)

## Deployment Commands

### Deploy NeuVector
```bash
# NeuVector will be deployed if enable_neuvector = true in terraform.tfvars
terraform apply
```

### Deploy with environment variables
```bash
ENABLE_NEUVECTOR=true ./scripts/bootstrap.sh
```

Or with Terraform directly:
```bash
TF_VAR_enable_neuvector=true terraform apply
```

### Verify deployment
```bash
# Check ingress
kubectl get ingress -n neuvector

# Check pods
kubectl get pods -n neuvector

# Check manager logs
kubectl logs -n neuvector -l app=neuvector-manager-pod

# Test access
curl -k -I https://neuvector.35-236-92-148.nip.io/
```

## Troubleshooting

### Issue: Login page hangs or "Internal Server Error"
**Cause**: Manager cannot connect to controller (port mismatch)

**Check**:
```bash
# Manager port config
kubectl get deploy -n neuvector neuvector-manager-pod -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="CTRL_SERVER_PORT")].value}'

# Controller port config
kubectl get pod -n neuvector -l app=neuvector-controller-pod -o jsonpath='{.items[0].spec.containers[0].env[?(@.name=="CTRL_SERVER_PORT")].value}'
```

Both should return `1234`.

**Fix**: Already implemented in `neuvector-ingress-values.yaml.tpl`

### Issue: 502 Bad Gateway
**Cause**: Manager pods not ready or service endpoints not available

**Check**:
```bash
kubectl get pods -n neuvector -l app=neuvector-manager-pod
kubectl get endpoints -n neuvector neuvector-service-webui
```

### Issue: Timeout errors
**Cause**: Ingress timeout annotations not set

**Fix**: Already configured in template with 3600 second timeouts

## Important Notes

1. **Do not modify** `neuvector-ingress-values.yaml` directly - it's generated from the `.tpl` file
2. **Port 1234** is critical - manager and controller must match
3. The `neuvector-ingress-override.yaml` file was used for manual testing and can be deleted
4. NeuVector hostname changes automatically if LoadBalancer IP changes

## Files to Keep in Version Control

- ✅ `main.tf` - Core Terraform configuration
- ✅ `neuvector-ingress-values.yaml.tpl` - Template file
- ✅ `terraform.tfvars` - Feature toggles and settings (passwords should use secrets management in production)
- ✅ `outputs.tf` - Output definitions
- ✅ `variables.tf` - Variable definitions
- ❌ `neuvector-ingress-values.yaml` - Generated file (add to .gitignore)
- ❌ `neuvector-ingress-override.yaml` - Manual testing file (can be deleted)
- ❌ `.terraform/` - Terraform state directory (add to .gitignore)
- ❌ `*.tfstate*` - State files (add to .gitignore)

## Additional Documentation

See also:
- `README.md` - Main project documentation
- `NIP_IO_DNS.md` - nip.io DNS configuration details
- `CLUSTER_SIZING.md` - Dynamic cluster sizing information
- `ENVIRONMENT_VARIABLES.md` - Environment variable usage
