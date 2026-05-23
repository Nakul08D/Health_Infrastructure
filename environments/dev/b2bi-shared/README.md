# B2BI Shared Component

Manages the shared AWS B2B Data Interchange (B2BI) Profile used across all EDI pipelines.

## Architecture

The B2BI Profile is the organizational identity for EDI operations. It is created once here and referenced by:
- `b2bi-reveleer` (837P Professional + 837I Institutional Claims)
- `b2bi-cigna-834` (834 Benefit Enrollment)

## Usage

```bash
cd environments/dev/b2bi-shared
terraform init
terraform plan -var-file=b2bi-shared.tfvars
terraform apply -var-file=b2bi-shared.tfvars
```

## Deploy Order

**This component must be deployed FIRST** before any B2BI pipeline components.

```
b2bi-shared → b2bi-reveleer (837P + 837I)
            → b2bi-cigna-834 (834)
```

## Outputs

| Output | Description |
|--------|-------------|
| `profile_id` | B2BI Profile ID used by all pipeline components |
| `profile_arn` | B2BI Profile ARN |
| `profile_name` | B2BI Profile display name |
