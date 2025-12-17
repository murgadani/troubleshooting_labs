locals {
  kc_path = var.kube_config_path != null ? var.kube_config_path : path.cwd
  kc_file = var.kube_config_filename != null ? "${local.kc_path}/${var.kube_config_filename}" : "${local.kc_path}/${var.prefix}_kube_config.yml"
  
  # Dynamic node count based on workload
  # Observability requires more resources, so use configured count
  # Without Observability, use minimal nodes for cost savings
  node_count = var.enable_observability ? var.instance_count : var.instance_count_minimal
  
  # Note: ingress_ip is defined after the data source is available
}

module "google_kubernetes_engine" {
  source                 = "./tf-modules/google-cloud/gke"
  prefix                 = var.prefix
  project_id             = var.project_id
  region                 = var.region
  vpc                    = var.vpc
  subnet                 = var.subnet
  cluster_version_prefix = var.cluster_version_prefix
  instance_count         = local.node_count
  instance_disk_size     = var.instance_disk_size
  disk_type              = var.disk_type
  image_type             = var.image_type
  instance_type          = var.instance_type
}

resource "null_resource" "first_setup" {
  depends_on = [module.google_kubernetes_engine.kubernetes_cluster_node_pool]
  provisioner "local-exec" {
    command = "sh ./first_setup.sh"
  }
}

resource "local_file" "kube_config_yaml" {
  depends_on = [null_resource.first_setup]

  content = templatefile("./tf-modules/google-cloud/gke/kubeconfig.yml.tmpl", {
    cluster_name    = module.google_kubernetes_engine.cluster_name,
    endpoint        = module.google_kubernetes_engine.cluster_endpoint,
    cluster_ca      = module.google_kubernetes_engine.cluster_ca_certificate,
    client_cert     = module.google_kubernetes_engine.client_certificate,
    client_cert_key = module.google_kubernetes_engine.client_key
  })
  file_permission = "0600"
  filename        = local.kc_file
}

provider "kubernetes" {
  # During destroy, if the kubeconfig exists, use it. Otherwise fall back to
  # GKE cluster endpoint (if available). This allows destroy to work even when
  # the kubeconfig file is missing.
  config_path = fileexists(local.kc_file) ? local.kc_file : null
  
  # Only use these if config_path is null
  host                   = fileexists(local.kc_file) ? null : "https://${module.google_kubernetes_engine.cluster_endpoint}"
  token                  = fileexists(local.kc_file) ? null : data.google_client_config.default.access_token
  cluster_ca_certificate = fileexists(local.kc_file) ? null : base64decode(module.google_kubernetes_engine.cluster_ca_certificate)
}

provider "helm" {
  kubernetes = {
    config_path = fileexists(local.kc_file) ? local.kc_file : null
    
    host                   = fileexists(local.kc_file) ? null : "https://${module.google_kubernetes_engine.cluster_endpoint}"
    token                  = fileexists(local.kc_file) ? null : data.google_client_config.default.access_token
    cluster_ca_certificate = fileexists(local.kc_file) ? null : base64decode(module.google_kubernetes_engine.cluster_ca_certificate)
  }
}

# Install NGINX Ingress Controller via Helm
resource "helm_release" "ingress_nginx" {
  depends_on = [local_file.kube_config_yaml]

  name       = "ingress-nginx"
  namespace  = "ingress-nginx"
  repository = "https://kubernetes.github.io/ingress-nginx"
  chart      = "ingress-nginx"
  version    = "4.0.18"

  create_namespace = true

  set = [
    {
      name  = "controller.service.type"
      value = "LoadBalancer"
    }
  ]

  timeout       = 600
  wait          = true
  wait_for_jobs = true
}

# Install cert-manager via Helm (including CRDs)
resource "helm_release" "cert_manager" {
  depends_on = [local_file.kube_config_yaml]

  name       = "cert-manager"
  namespace  = "cert-manager"
  repository = "https://charts.jetstack.io"
  chart      = "cert-manager"
  # NOTE: You may want to pin this to a specific version compatible with your cluster/Rancher docs
  # version   = "v1.16.1"

  create_namespace = true

  set = [
    {
      name  = "installCRDs"
      value = "true"
    }
  ]
}

# Generate ingress values file for NeuVector from template
resource "local_file" "neuvector_ingress_values" {
  count    = var.enable_neuvector ? 1 : 0
  content  = templatefile("${path.module}/neuvector-ingress-values.yaml.tpl", {
    neuvector_hostname = local.neuvector_hostname
  })
  filename = "${path.module}/neuvector-ingress-values.yaml"
}

# Deploy NeuVector via Helm (local chart in core/)
resource "helm_release" "neuvector" {
  count      = var.enable_neuvector ? 1 : 0
  depends_on = [
    local_file.kube_config_yaml,
    local_file.neuvector_ingress_values,
    helm_release.ingress_nginx,
    data.kubernetes_service.ingress_nginx,
  ]

  name             = "neuvector"
  namespace        = "neuvector"
  chart            = "${path.module}/core"
  create_namespace = true

  # Base values from the bundled chart, then override with ingress config
  values = [
    file("${path.module}/core/values.yaml"),
    local_file.neuvector_ingress_values[0].content,
  ]

  # Set admin password; if empty, chart defaults are used
  set_sensitive = [
    {
      name  = "bootstrapPassword"
      value = var.neuvector_password
    }
  ]

  timeout       = 900
  wait          = true
  wait_for_jobs = true
}

# Deploy Rancher Manager via Helm
resource "helm_release" "rancher" {
  count      = var.enable_rancher ? 1 : 0
  depends_on = [
    helm_release.cert_manager,
  ]

  name       = "rancher"
  namespace  = "cattle-system"
  repository = "https://releases.rancher.com/server-charts/stable"
  chart      = "rancher"

  create_namespace = true

  # Required Rancher settings
  set = [
    {
      name  = "hostname"
      value = local.rancher_hostname
    },
    {
      name  = "bootstrapPassword"
      value = var.rancher_bootstrap_password
    },
    {
      # TLS configuration for the Rancher ingress
      name  = "ingress.tls.source"
      value = var.rancher_tls_source
    },
    {
      name  = "ingress.ingressClassName"
      value = "nginx"
    },
    {
      name  = "service.type"
      value = "NodePort"
    }
  ]

  timeout        = 900
  wait           = true
  wait_for_jobs  = true
  recreate_pods  = true
}

# Namespace and RBAC for SUSE Observability
resource "kubernetes_namespace" "suse_observability" {
  count      = var.enable_observability ? 1 : 0
  depends_on = [local_file.kube_config_yaml]

  metadata {
    name = "suse-observability"
  }

  # Ignore metadata changes added by controllers/Helm to avoid constant drift.
  lifecycle {
    ignore_changes = [
      metadata[0].labels,
      metadata[0].annotations,
    ]
  }
}

resource "kubernetes_role" "suse_observability_helm" {
  count      = var.enable_observability ? 1 : 0
  depends_on = [local_file.kube_config_yaml]

  metadata {
    name      = "suse-observability-helm"
    namespace = kubernetes_namespace.suse_observability[0].metadata[0].name
  }

  rule {
    api_groups = [""]
    resources  = ["secrets", "configmaps"]
    verbs      = ["get", "list", "watch", "create", "update", "patch", "delete"]
  }
}

resource "kubernetes_role_binding" "suse_observability_helm" {
  count      = var.enable_observability ? 1 : 0
  depends_on = [local_file.kube_config_yaml]

  metadata {
    name      = "suse-observability-helm"
    namespace = kubernetes_namespace.suse_observability[0].metadata[0].name
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "Role"
    name      = kubernetes_role.suse_observability_helm[0].metadata[0].name
  }

  subject {
    kind      = "User"
    name      = "client"
    api_group = "rbac.authorization.k8s.io"
  }
}

# Generate ingress values files for SUSE Observability from templates
resource "local_file" "suse_observability_ingress_values" {
  count    = var.enable_observability ? 1 : 0
  content  = templatefile("${path.module}/ingress_values.yaml.tpl", {
    observability_hostname = local.observability_hostname
  })
  filename = "${path.module}/ingress_values.yaml"
}

resource "local_file" "suse_observability_ingress_otel_values" {
  count    = var.enable_observability ? 1 : 0
  content  = templatefile("${path.module}/ingress_otel_values.yaml.tpl", {
    observability_hostname = local.observability_hostname
  })
  filename = "${path.module}/ingress_otel_values.yaml"
}

# SUSE Observability Helm release
resource "helm_release" "suse_observability" {
  count      = var.enable_observability ? 1 : 0
  name       = "suse-observability"
  namespace  = kubernetes_namespace.suse_observability[0].metadata[0].name
  repository = "https://charts.rancher.com/server-charts/prime/suse-observability"
  chart      = "suse-observability"
  version    = var.observability_chart_version

  # Namespace is managed by kubernetes_namespace
  create_namespace = false

  # Ensure RBAC and ingress values exist before Helm runs
  depends_on = [
    kubernetes_role_binding.suse_observability_helm,
    local_file.suse_observability_ingress_values,
    local_file.suse_observability_ingress_otel_values,
  ]

  # Values aligned with official installation docs:
  # - baseConfig_values.yaml and sizing_values.yaml come from the
  #   suse-observability-values chart (already generated under
  #   ./suse-observability-values/templates/).
  # - affinity_values.yaml is included for future affinity tuning.
  # - ingress_values.yaml and ingress_otel_values.yaml configure
  #   external access for the UI and OpenTelemetry collector.
  # - suse-observability-fixed-values.yaml keeps local overrides.
  # NOTE: For the generated ingress values we use the local_file content
  # directly instead of file(), to avoid plan/apply inconsistencies when
  # Terraform rewrites the files during apply.
  values = [
    local_file.suse_observability_ingress_values[0].content,
    local_file.suse_observability_ingress_otel_values[0].content,
    file("${path.module}/suse-observability-values/templates/baseConfig_values.yaml"),
    file("${path.module}/suse-observability-values/templates/sizing_values.yaml"),
    file("${path.module}/suse-observability-values/templates/affinity_values.yaml"),
    file("${path.module}/suse-observability-fixed-values.yaml"),
  ]

  timeout = 900
  # Do not block Terraform on full Helm release health; the chart's Kafka/ZooKeeper
  # startup and topic-create Job can transiently fail before stabilizing.
  # We rely on external smoke tests and in-cluster checks instead.
  wait    = false
  # The chart uses short-lived Helm hook Jobs (e.g. backup-conf) that are
  # deleted after completion; Terraform's wait_for_jobs would treat their
  # deletion as an error ("jobs.batch ... not found"), so we disable it.
  wait_for_jobs = false
}

# Ingress for Rancher dashboard path
resource "kubernetes_ingress_v1" "rancher_dashboard" {
  count = var.enable_rancher ? 1 : 0

  depends_on = [
    helm_release.rancher,
  ]

  metadata {
    name      = "rancher-dashboard"
    namespace = "cattle-system"
  }

  spec {
    rule {
      host = local.rancher_hostname

      http {
        path {
          path      = "/dashboard"
          path_type = "Prefix"

          backend {
            service {
              name = "rancher"

              port {
                number = 80
              }
            }
          }
        }
      }
    }
  }
}

# Data source to fetch the nginx ingress controller LoadBalancer external IP
data "kubernetes_service" "ingress_nginx" {
  depends_on = [helm_release.ingress_nginx]

  metadata {
    name      = "ingress-nginx-controller"
    namespace = "ingress-nginx"
  }
}

locals {
  ingress_ip = data.kubernetes_service.ingress_nginx.status[0].load_balancer[0].ingress[0].ip
  # Convert IP to nip.io format: replace dots with dashes for subdomain
  ip_dashed = replace(local.ingress_ip, ".", "-")
  # Generate nip.io hostnames
  rancher_hostname       = "rancher.${local.ip_dashed}.nip.io"
  observability_hostname = "observability.${local.ip_dashed}.nip.io"
  neuvector_hostname     = "neuvector.${local.ip_dashed}.nip.io"
}
