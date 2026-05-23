# B2BI Scripius 834 - Benefit Enrollment Inbound

Terraform component for **Scripius 834 Benefit Enrollment** inbound EDI validation via AWS B2B Data Interchange.

## Architecture

```
S3: scripius/inbound/834/input/  →  Transformer (JSONATA)  →  S3: scripius/inbound/834/output/
                                         ↑
                                   Capability (X12_834_X220)
                                         ↑
                                   Partnership (Scripius)
                                         ↑
                                   Shared Profile (b2bi-shared)
```

## Resources Created

| Resource | Type | Purpose |
|----------|------|---------|
| Transformer | `awscc_b2bi_transformer` | JSONATA validation for 834 enrollment |
| Capability | `awscc_b2bi_capability` | Inbound 834 EDI processing |
| Partnership | `awscc_b2bi_partnership` | Scripius trading partner |

## Prerequisites

- `b2bi-shared` component deployed (provides shared B2BI profile)
- S3 bucket `qhs-xfer` exists with appropriate permissions

## Usage

```bash
cd environments/dev/b2bi-scripius-834
terraform init
terraform plan -var-file=b2bi-scripius-834.tfvars
terraform apply -var-file=b2bi-scripius-834.tfvars
```

## JSONATA Mapping

The validation mapping is in `mappings/scripius-834-mapping.jsonata`. It validates:
- ISA/GS/ST envelope structure (005010X220A1)
- Member-level fields (INS, REF, NM1, N3, N4, DMG)
- Health Coverage (HD/DTP) per Scripius companion guide requirements

## Files

| File | Purpose |
|------|---------|
| `main.tf` | Transformer, Capability, Partnership resources |
| `variables.tf` | Input variables with defaults |
| `outputs.tf` | Resource IDs and ARNs |
| `backend.tf` | S3 remote state configuration |
| `providers.tf` | AWSCC + AWS provider config |
| `b2bi-scripius-834.tfvars` | Dev environment values |
| `mappings/scripius-834-mapping.jsonata` | EDI validation logic |
