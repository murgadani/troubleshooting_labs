# Template for ingress configuration for the SUSE Observability UI
# This file is processed by Terraform's templatefile() using the
# variable "observability_hostname" to keep hosts in sync.

ingress:
  enabled: true
  # Use nginx ingress controller
  ingressClassName: "nginx"
  hosts:
    - host: ${observability_hostname}
