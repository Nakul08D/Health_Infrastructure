# B2BI Avesis 834 Component

Manages the AWS B2B Data Interchange (B2BI) pipeline for Avesis 834 Benefit Enrollment inbound validation.

## Architecture

```
S3: avesis/inbound/834/input/ → Transformer (JSONATA validation) → Capability → S3: avesis/inbound/834/output/
                                                                      ↓
                                                                 Partnership (Avesis)
                                                                      ↓
                                                              Profile (from b2bi-shared)
```

## Resources

| Resource | Type | Description |
|----------|------|-------------|
| `awscc_b2bi_transformer.inbound_834` | Transformer | JSONATA validation for 834 enrollment |
| `awscc_b2bi_capability.inbound_834` | Capability | Inbound EDI processing with S3 paths |
| `awscc_b2bi_partnership.avesis_834` | Partnership | Avesis trading partner relationship |

## Dependencies

- **b2bi-shared**: Provides the shared B2BI Profile

## Usage

```bash
# Must deploy b2bi-shared first
cd environments/dev/b2bi-avesis-834
terraform init
terraform plan -var-file=b2bi-avesis-834.tfvars
terraform apply -var-file=b2bi-avesis-834.tfvars
```

## Avesis 834 Characteristics

From the sample file:
- **ISA**: ZZ qualifiers, Qualexa → 352728506 (Avesis)
- **GS**: BE, 005010X220A1
- **Structure**: Multiple ST/SE per file (one member per transaction)
- **BGN08**: 4 (Verify)
- **INS03**: 030 (Audit), INS05=A (Active), INS06=D, INS08=AC
- **REF*0F**: Subscriber Number (VoyagerID)
- **REF*F6**: HICN
- **HD03**: HLT (Health), plan code HMIHMOPOS
- **REF*1L**: Group/Policy Number (HMH8879)

## Validation

The JSONATA transformer validates common 834 rules:
- ISA/GS/ST envelope segments (GS01=BE, GS08=005010X220A1)
- BGN segment (purpose code, action code, date format)
- Loop 1000A/1000B (Plan Sponsor / Insurer with identifiers)
- Loop 2000 (INS: subscriber/dependent, maintenance type, benefit status)
- REF*0F (Subscriber Number) required
- DTP dates (356/357/303) format validation
- Loop 2100A (NM1 name, N3/N4 address, DMG demographics)
- Loop 2300 (HD coverage, DTP*348 benefit begin required)

## Editing Validation Rules

Edit `mappings/avesis-834-mapping.jsonata` to modify validation rules.

See [B2BI_TERRAFORM_GUIDE.md](../../../B2BI_TERRAFORM_GUIDE.md) for full deployment guide.
