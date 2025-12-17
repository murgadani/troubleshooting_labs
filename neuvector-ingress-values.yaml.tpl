# NeuVector ingress configuration
# This file is managed by Terraform and overrides values in core/values.yaml

manager:
  # Fix: Controller API listens on port 1234 (from controller env CTRL_SERVER_PORT)
  env:
    ssl: true
    envs:
      - name: CTRL_SERVER_PORT
        value: "1234"
  ingress:
    enabled: true
    host: ${neuvector_hostname}
    ingressClassName: "nginx"
    path: "/"
    annotations:
      nginx.ingress.kubernetes.io/backend-protocol: "HTTPS"
      # WebSocket support for NeuVector API
      nginx.ingress.kubernetes.io/proxy-send-timeout: "3600"
      nginx.ingress.kubernetes.io/proxy-read-timeout: "3600"
      nginx.ingress.kubernetes.io/proxy-connect-timeout: "3600"
      # Allow large requests for NeuVector scanning
      nginx.ingress.kubernetes.io/proxy-body-size: "0"
      # SSL verification
      nginx.ingress.kubernetes.io/backend-protocol: "HTTPS"
      nginx.ingress.kubernetes.io/ssl-redirect: "false"
    tls: false
