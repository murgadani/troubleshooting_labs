# Untracked Files

These files are intentionally NOT committed to git (excluded by .gitignore or not added):

## Files Excluded for Security

### terraform.tfvars
**Status**: ⚠️ Contains passwords - NOT in git  
**Purpose**: Your actual Terraform variable values including:
- `rancher_bootstrap_password`
- `neuvector_password`

**What to do**: 
- Keep this file LOCAL only
- Never commit it to public repositories
- For production, use environment variables or secret management tools

**To recreate**: Copy `terraform.tfvars.example` and fill in your values

## Auto-Generated Files (Ignored by .gitignore)

These are regenerated automatically by Terraform:

- `ingress_values.yaml` - Generated from template
- `ingress_otel_values.yaml` - Generated from template
- `neuvector-ingress-values.yaml` - Generated from template
- `*_kube_config.yml` - Kubernetes config (contains cluster credentials)
- `.terraform/` - Terraform plugins and state
- `*.tfstate*` - Terraform state files (contain infrastructure state)
- `.terraform.lock.hcl` - Dependency lock file

## Other Untracked Files

### SERIAL.txt, logs/, tfplan
Temporary or local working files - safe to ignore or delete

### aws/, google-cloud/, harvester/
Appear to be alternative deployment configurations - keep separate if needed

### main.tf.backup
Backup file - can be deleted if no longer needed

### custom_helm_values.yml, minimal-resources.yaml, suse-observability-fixed-values.yaml
Local customization files - add to git if you want to track them:
```bash
git add custom_helm_values.yml
git commit -m "Add custom Helm values"
```

## Security Best Practices

### ✅ DO commit:
- Terraform configuration files (*.tf)
- Template files (*.tpl)
- Documentation (*.md)
- Example files (*.example)
- Scripts (*.sh)

### ❌ DON'T commit:
- Passwords or secrets
- API keys or tokens
- Kubernetes config files
- Terraform state files
- Generated files from templates

## If You Need to Share terraform.tfvars

Option 1: Use terraform.tfvars.example
```bash
cp terraform.tfvars.example terraform.tfvars
# Edit and fill in your values
```

Option 2: Use environment variables
```bash
export TF_VAR_rancher_bootstrap_password="your-password"
export TF_VAR_neuvector_password="your-password"
terraform apply
```

Option 3: Use a secret management tool
- HashiCorp Vault
- AWS Secrets Manager
- Google Secret Manager
- Azure Key Vault
