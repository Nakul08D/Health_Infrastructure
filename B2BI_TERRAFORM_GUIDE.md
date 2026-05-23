# AWS B2BI Infrastructure — Terraform Deployment Guide

All B2BI (AWS B2B Data Interchange) resources are managed via **Terraform** using the [`hashicorp/awscc`](https://registry.terraform.io/providers/hashicorp/awscc/latest) provider. CloudFormation is no longer used.

## Architecture

```
environments/dev/
├── b2bi-shared/              ← Shared B2BI Profile (deploy FIRST)
│   └── main.tf              →  awscc_b2bi_profile
│
├── b2bi-reveleer/            ← Reveleer: 837P + 837I (single partnership, two capabilities)
│   ├── main.tf              →  2 transformers + 2 capabilities + 1 partnership
│   └── mappings/
│       ├── reveleer-837p-mapping.jsonata
│       └── reveleer-837i-mapping.jsonata
│
└── b2bi-cigna-834/           ← 834 Benefit Enrollment (CIGNA)
    ├── main.tf              →  awscc_b2bi_transformer + capability + partnership
    └── mappings/
        └── cigna-834-mapping.jsonata
```

All pipelines share **one B2BI Profile** from `b2bi-shared`. Reveleer has a **single partnership** with two capabilities (837P + 837I). CIGNA has its own separate partnership.

## Deploy Order

```
b2bi-shared  →  b2bi-reveleer (837P + 837I)
             →  b2bi-cigna-834 (834)
```

`b2bi-shared` must be deployed first. The two pipeline components are independent of each other and can be deployed in any order after that.

## Deploying / Updating

```bash
# 1. Authenticate (once per session)
aws sso login          # or ensure AWS_PROFILE / credentials are set
source helpers/load-aws-creds.sh

# 2. Deploy shared profile (only needed once, or when profile changes)
cd environments/dev/b2bi-shared
terraform init
terraform plan -var-file=b2bi-shared.tfvars
terraform apply -var-file=b2bi-shared.tfvars

# 3. Deploy a pipeline (example: 837P)
cd environments/dev/b2bi-reveleer
terraform init
terraform plan -var-file=b2bi-reveleer.tfvars
terraform apply -var-file=b2bi-reveleer.tfvars
```

Repeat step 3 for `b2bi-reveleer-837i` and `b2bi-cigna-834` as needed.

## Where to Edit Things

### Edit JSONATA validation logic

Each pipeline's validation rules live in a standalone `.jsonata` file:

| Pipeline | JSONATA File |
|----------|-------------|
| 837P | `environments/dev/b2bi-reveleer/mappings/reveleer-837p-mapping.jsonata` |
| 837I | `environments/dev/b2bi-reveleer/mappings/reveleer-837i-mapping.jsonata` |
| 834  | `environments/dev/b2bi-cigna-834/mappings/cigna-834-mapping.jsonata` |

> **⚠️ Active transformers cannot be modified.** AWS B2BI does not allow editing a transformer while its status is `active`. You must deactivate it first, apply your changes, then reactivate. See the [Updating an Active Transformer](#updating-an-active-transformer) section below.

### Edit S3 input/output paths

Change `s3_input_key` / `s3_output_key` in the component's `.tfvars` file, then apply.

### Edit partnership details (name, email, tags)

Edit the `.tfvars` file or `main.tf` in the pipeline's directory:
- `partnership_name`, `partnership_email` → `.tfvars`
- Partnership tags (PartnerId, Version, etc.) → `main.tf` under `awscc_b2bi_partnership`

### Edit the shared profile (business name, phone, email)

Edit `environments/dev/b2bi-shared/b2bi-shared.tfvars` and apply.

## Adding a New Partnership/Pipeline

1. **Copy an existing pipeline directory** as a template:
   ```bash
   cp -r environments/dev/b2bi-reveleer environments/dev/b2bi-newpartner
   ```

2. **Update these files** in the new directory:
   - `backend.tf` → change the state key to `b2bi-newpartner/terraform.tfstate`
   - `main.tf` → update resource names, transaction set (e.g., `X12_837_X222`), partnership tags
   - `variables.tf` → adjust defaults for S3 paths, names
   - `providers.tf` → update the Application tag
   - Create `mappings/your-mapping.jsonata` with the validation logic
   - Create `b2bi-newpartner.tfvars` with actual values

3. **Deploy**:
   ```bash
   cd environments/dev/b2bi-newpartner
   terraform init
   terraform plan -var-file=b2bi-newpartner.tfvars
   terraform apply -var-file=b2bi-newpartner.tfvars
   ```

The new pipeline will automatically use the shared profile from `b2bi-shared`.

## Adding a New Capability to an Existing Partnership

To add a second capability (e.g., outbound) to an existing partnership:

1. Add a new `awscc_b2bi_transformer` and `awscc_b2bi_capability` resource in the pipeline's `main.tf`
2. Add the new capability ID to the partnership's `capabilities` list:
   ```hcl
   capabilities = [
     awscc_b2bi_capability.inbound_837p.capability_id,
     awscc_b2bi_capability.outbound_837p.capability_id,  # new
   ]
   ```
3. Run `terraform apply`

## Remote State

Each component stores state independently in S3:

| Component | State Key |
|-----------|----------|
| b2bi-shared | `b2bi-shared/terraform.tfstate` |
| b2bi-reveleer | `b2bi-reveleer/terraform.tfstate` |
| b2bi-cigna-834 | `b2bi-cigna-834/terraform.tfstate` |

Bucket: `terraform-state-bucket-dev1925` / DynamoDB lock: `terraform-locks-dev`

## Destroying Resources

**Important**: Delete pipelines BEFORE the shared profile (partnerships reference the profile).

```bash
# Delete pipelines first
cd environments/dev/b2bi-reveleer
terraform destroy -var-file=b2bi-reveleer.tfvars

# Then shared profile
cd environments/dev/b2bi-shared
terraform destroy -var-file=b2bi-shared.tfvars
```

## Updating an Active Transformer

AWS B2BI **does not allow** editing a transformer (JSONATA template, format options, etc.) while it is in `active` status. This means a plain `terraform apply` after editing a `.jsonata` file will fail.

### Recommended workflow: two-step apply

**Step 1 — Deactivate the transformer:**

In the pipeline's `main.tf`, temporarily change the status:

```hcl
resource "awscc_b2bi_transformer" "inbound_837p" {
  # ...
  status = "inactive"   # ← change from "active"
  # ...
}
```

Apply to deactivate:

```bash
terraform apply -var-file=b2bi-reveleer.tfvars
```

**Step 2 — Edit and reactivate:**

Make your JSONATA or config changes, then set it back:

```hcl
resource "awscc_b2bi_transformer" "inbound_837p" {
  # ...
  status = "active"     # ← set back to "active"
  # ...
}
```

Apply again:

```bash
terraform apply -var-file=b2bi-reveleer.tfvars
```

### Quick reference (copy-paste)

```bash
cd environments/dev/b2bi-reveleer

# 1. Deactivate
sed -i 's/status = "active"/status = "inactive"/' main.tf
terraform apply -var-file=b2bi-reveleer.tfvars -auto-approve

# 2. Edit your JSONATA file, then reactivate
sed -i 's/status = "inactive"/status = "active"/' main.tf
terraform apply -var-file=b2bi-reveleer.tfvars -auto-approve
```

On Windows (PowerShell):

```powershell
cd environments\dev\b2bi-reveleer

# 1. Deactivate
(Get-Content main.tf) -replace 'status = "active"', 'status = "inactive"' | Set-Content main.tf
terraform apply -var-file=b2bi-reveleer.tfvars -auto-approve

# 2. Edit your JSONATA file, then reactivate
(Get-Content main.tf) -replace 'status = "inactive"', 'status = "active"' | Set-Content main.tf
terraform apply -var-file=b2bi-reveleer.tfvars -auto-approve
```

> **Note:** While the transformer is inactive, the partnership's inbound processing is paused — no files will be validated. Keep the deactivation window short.
