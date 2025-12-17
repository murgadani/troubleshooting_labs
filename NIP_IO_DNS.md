# nip.io DNS Approach

## Overview
This project uses **nip.io** for automatic DNS resolution, eliminating the need for:
- Domain ownership
- DNS zone management
- Nameserver configuration
- External DNS providers

Everything is **100% managed by Terraform** with zero manual DNS setup required.

## How It Works

### nip.io Service
`nip.io` is a free wildcard DNS service that automatically resolves any IP address embedded in the hostname:

- `anything.35.236.58.238.nip.io` → resolves to `35.236.58.238`
- `anything.35-236-58-238.nip.io` → resolves to `35.236.58.238` (dash format)

### Our Implementation
We use the dash format for subdomains:

1. Terraform fetches the nginx ingress LoadBalancer IP: `35.236.58.238`
2. Converts it to dashed format: `35-236-58-238`
3. Generates hostnames:
   - `rancher.35-236-58-238.nip.io`
   - `observability.35-236-58-238.nip.io`
   - `neuvector.35-236-58-238.nip.io`
4. Configures Rancher, Observability, and NeuVector to use these hostnames

## Architecture

```
[Client Browser]
    ↓ DNS Query: rancher.35-236-58-238.nip.io
[nip.io DNS Service]
    ↓ Returns: 35.236.58.238
[GCP LoadBalancer: 35.236.58.238]
    ↓ Routes to
[Nginx Ingress Controller]
    ↓ Routes based on Host header
[Rancher, Observability, or NeuVector Service]
```

## Advantages

✅ **Zero Configuration**: No DNS setup needed
✅ **Fully Automated**: Terraform manages everything  
✅ **No Dependencies**: No domain registration required
✅ **Instant**: Works immediately after `terraform apply`
✅ **Cost-Free**: nip.io is a free service
✅ **Self-Contained**: Project is completely self-sufficient

## Trade-offs

⚠️ **Hostname Readability**: URLs are less friendly (e.g., `rancher.35-236-58-238.nip.io` vs `rancher.example.com`)
⚠️ **External Dependency**: Relies on nip.io service availability
⚠️ **SSL Certificates**: Rancher uses self-signed certs (TLS source: "rancher")

## Alternatives to nip.io

If nip.io is unavailable, you can easily switch to alternatives:

### sslip.io
```hcl
rancher_hostname = "rancher.${local.ingress_ip}.sslip.io"
```

### xip.io (legacy)
```hcl
rancher_hostname = "rancher.${local.ingress_ip}.xip.io"
```

### Custom Domain (if you want)
You can still use custom domains by:
1. Uncommenting the DNS zone resources
2. Setting `var.rancher_hostname` and `var.observability_hostname`
3. Configuring nameservers at your registrar

## Example Output

After `terraform apply`:

```
Outputs:

ingress_loadbalancer_ip = "35.236.58.238"
observability_hostname = "observability.35-236-58-238.nip.io"
observability_url = "http://observability.35-236-58-238.nip.io/"
neuvector_hostname = "neuvector.35-236-58-238.nip.io"
neuvector_url = "https://neuvector.35-236-58-238.nip.io/"
rancher_hostname = "rancher.35-236-58-238.nip.io"
rancher_namespace = "cattle-system"
rancher_url = "https://rancher.35-236-58-238.nip.io/dashboard/"
```

You can immediately access:
- **Rancher**: https://rancher.35-236-58-238.nip.io/dashboard/
- **SUSE Observability**: http://observability.35-236-58-238.nip.io/
- **NeuVector**: https://neuvector.35-236-58-238.nip.io/

## Testing DNS Resolution

Verify nip.io is working:

```bash
# Test DNS resolution
dig rancher.35-236-58-238.nip.io

# Should return:
# rancher.35-236-58-238.nip.io. 300 IN A 35.236.58.238

# Test with curl
curl -k https://rancher.35-236-58-238.nip.io/dashboard/
```

## Troubleshooting

### Services not accessible
1. Check LoadBalancer IP: `terraform output ingress_loadbalancer_ip`
2. Verify DNS: `dig rancher.<IP-DASHED>.nip.io`
3. Check ingress controller: `kubectl get svc -n ingress-nginx`
4. Check ingress resources: `kubectl get ingress -A`

### nip.io service down
If nip.io is unavailable, switch to sslip.io:
```hcl
locals {
  rancher_hostname       = "rancher.${local.ip_dashed}.sslip.io"
  observability_hostname = "observability.${local.ip_dashed}.sslip.io"
}
```

### SSL/TLS warnings
Rancher uses self-signed certificates. This is expected. Accept the browser warning or configure Let's Encrypt:
```hcl
rancher_tls_source = "letsEncrypt"
```
