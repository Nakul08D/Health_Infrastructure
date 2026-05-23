# B2BI CIGNA 834 Component

Manages the AWS B2B Data Interchange (B2BI) pipeline for CIGNA 834 Benefit Enrollment inbound validation.

## Architecture

```
S3: cigna/inbound/834/input/ → Transformer (JSONATA validation) → Capability → S3: cigna/inbound/834/output/
                                                                      ↓
                                                                 Partnership (CIGNA)
                                                                      ↓
                                                              Profile (from b2bi-shared)
```

## Resources

| Resource | Type | Description |
|----------|------|-------------|
| `awscc_b2bi_transformer.inbound_834` | Transformer | JSONATA validation for 834 enrollment |
| `awscc_b2bi_capability.inbound_834` | Capability | Inbound EDI processing with S3 paths |
| `awscc_b2bi_partnership.cigna_834` | Partnership | CIGNA trading partner relationship |

## Dependencies

- **b2bi-shared**: Provides the shared B2BI Profile

## Usage

```bash
# Must deploy b2bi-shared first
cd environments/dev/b2bi-cigna-834
terraform init
terraform plan -var-file=b2bi-cigna-834.tfvars
terraform apply -var-file=b2bi-cigna-834.tfvars
```

## Validation

The JSONATA transformer validates:
- ISA/GS/ST envelope segments (GS01=BE for enrollment)
- BGN segment (original transaction)
- Loop 1000A/1000B (Plan Sponsor / Insurer)
- Loop 2000 (INS segment: subscriber vs dependent)
- Loop 2100A (member name, SSN, address, DOB, gender)
- Loop 2300 (health coverage: insurance line, coverage level, dates)
- CIGNA-specific: group number max 5 chars, person code, REF segments
