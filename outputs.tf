output "rancher_hostname" {
  description = "Hostname used to access the Rancher server"
  value       = local.rancher_hostname
}

output "rancher_namespace" {
  description = "Namespace where Rancher is deployed"
  # The Rancher Helm release is installed into this namespace. Because the
  # release uses count, reference the first (and only) instance.
  value       = length(helm_release.rancher) > 0 ? helm_release.rancher[0].namespace : null
}

output "observability_hostname" {
  description = "Hostname used to access SUSE Observability"
  value       = local.observability_hostname
}

output "ingress_loadbalancer_ip" {
  description = "External IP of the nginx ingress controller LoadBalancer"
  value       = local.ingress_ip
}

output "rancher_url" {
  description = "URL to access Rancher"
  value       = var.enable_rancher ? "https://${local.rancher_hostname}/dashboard/" : null
}

output "observability_url" {
  description = "URL to access SUSE Observability"
  value       = var.enable_observability ? "http://${local.observability_hostname}/" : null
}

output "neuvector_hostname" {
  description = "Hostname used to access NeuVector"
  value       = var.enable_neuvector ? local.neuvector_hostname : null
}

output "neuvector_url" {
  description = "URL to access NeuVector WebUI"
  value       = var.enable_neuvector ? "https://${local.neuvector_hostname}/" : null
}

output "node_count" {
  description = "Number of nodes deployed in the GKE cluster"
  value       = local.node_count
}

output "cluster_sizing" {
  description = "Cluster sizing information"
  value = {
    nodes        = local.node_count
    node_type    = var.instance_type
    observability_enabled = var.enable_observability
    sizing_mode  = var.enable_observability ? "full (with Observability)" : "minimal (without Observability)"
  }
}
