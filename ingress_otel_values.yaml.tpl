# Template for ingress configuration for the SUSE Observability OpenTelemetry collector
# This file is processed by Terraform's templatefile() using the
# variable "observability_hostname" to keep hosts in sync.

opentelemetry-collector:
  ingress:
    enabled: true
    # Use nginx ingress controller
    ingressClassName: "nginx"
    hosts:
      - host: otlp-${observability_hostname}
        paths:
          - path: /
            pathType: Prefix
            port: 4317
