# B2BI Reveleer — Dev Environment

Manages all Reveleer EDI pipelines (837P + 837I + 834) as a single partnership with three capabilities.

## Resources

| Resource | Type | Purpose |
|----------|------|---------|
| `awscc_b2bi_transformer.inbound_837p` | Transformer | X12 837P parsing + JSONATA validation |
| `awscc_b2bi_transformer.inbound_837i` | Transformer | X12 837I parsing + JSONATA validation |
| `awscc_b2bi_capability.inbound_837p` | Capability | Inbound 837P processing with S3 I/O |
| `awscc_b2bi_capability.inbound_837i` | Capability | Inbound 837I processing with S3 I/O |
| `awscc_b2bi_transformer.inbound_834` | Transformer | X12 834 parsing + JSONATA enrollment validation |
| `awscc_b2bi_capability.inbound_834` | Capability | Inbound 834 enrollment processing with S3 I/O |
| `awscc_b2bi_partnership.reveleer` | Partnership | Single Reveleer partnership with all three capabilities |

Profile is shared from `b2bi-shared` component via remote state.

## S3 Paths

```
qhs-xfer/
└── reveleer/inbound/
    ├── 837P/
    │   ├── input/    ← Upload 837P EDI files here
    │   └── output/   ← Validated 837P output
    ├── 837I/
    │   ├── input/    ← Upload 837I EDI files here
    │   └── output/   ← Validated 837I output
    └── 834/
        ├── input/    ← Upload 834 enrollment files here
        └── output/   ← Validated 834 enrollment output
```

## Usage

```bash
terraform init
terraform plan -var-file=b2bi-reveleer.tfvars
terraform apply -var-file=b2bi-reveleer.tfvars
```

## Editing Validation Rules

- 837P: Edit `mappings/reveleer-837p-mapping.jsonata`
- 837I: Edit `mappings/reveleer-837i-mapping.jsonata`
- 834: Edit `mappings/reveleer-834-mapping.jsonata` (Medicare Risk enrollment — validates ISA/GS/BGN, sponsor/insurer loops, member INS/REF/DTP, HD03=AJ, REF*CE/E8, and Loop 2700 reporting categories)

See [B2BI_TERRAFORM_GUIDE.md](../../../B2BI_TERRAFORM_GUIDE.md) for full deployment guide.
