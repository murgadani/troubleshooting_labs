# How to create resources

- Copy `./terraform.tfvars.example` to `./terraform.tfvars`
- Edit `./terraform.tfvars`
  - Update the required variables:
    -  `prefix` to give the resources an identifiable name (eg, your initials or first name)
    -  `project_id` to specify in which Project the resources will be created
    -  `region` to suit your region
    -  `rancher_bootstrap_password` for Rancher admin password
    -  `neuvector_password` to change the default admin password (if using NeuVector)
- Make sure you are logged into your Google Account from your local Terminal. See the preparatory steps [here](../../tf-modules/google-cloud/README.md).

#### Terraform
```bash
terraform init -upgrade && terraform apply -auto-approve
```

### Dynamic Cluster Sizing

The cluster automatically adjusts its size based on deployed components:

- **With Observability enabled**: Uses `instance_count` (default: 5 nodes)
  - SUSE Observability requires significant resources for Kafka, ZooKeeper, ClickHouse, etc.
- **Without Observability**: Uses `instance_count_minimal` (default: 2 nodes)
  - Minimal setup for Rancher/NeuVector only - **significant cost savings**

This is controlled automatically based on the `enable_observability` variable.

### Access Your Services

After the apply completes, Terraform will output the URLs for accessing your services. **Hostnames are automatically generated** using `nip.io` based on the nginx ingress controller's LoadBalancer IP.

Example output:
```
rancher_url = "https://rancher.35-236-58-238.nip.io/dashboard/"
observability_url = "http://observability.35-236-58-238.nip.io/"
neuvector_url = "https://neuvector.35-236-58-238.nip.io/"
ingress_loadbalancer_ip = "35.236.58.238"
node_count = 2
cluster_sizing = {
  nodes = 2
  node_type = "e2-highmem-2"
  observability_enabled = false
  sizing_mode = "minimal (without Observability)"
}
```

**No DNS configuration or domain ownership required!** The `nip.io` service provides automatic wildcard DNS resolution:
- `rancher.35-236-58-238.nip.io` → resolves to `35.236.58.238`
- `observability.35-236-58-238.nip.io` → resolves to `35.236.58.238`
- `neuvector.35-236-58-238.nip.io` → resolves to `35.236.58.238`

You can access the services immediately from your browser using the output URLs.

- Destroy the resources when finished
```bash
terraform destroy -auto-approve
```

#### OpenTofu
```bash
tofu init -upgrade && tofu apply -auto-approve
```

- Destroy the resources when finished
```bash
tofu destroy -auto-approve
```
