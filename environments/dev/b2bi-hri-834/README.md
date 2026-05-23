# B2BI HRI 834 Component

Manages the AWS B2B Data Interchange (B2BI) pipeline for Health Resources Inc. (HRI) 834 Benefit Enrollment inbound validation.

## Architecture

```
S3: hri/inbound/834/input/ → Transformer (JSONATA validation) → Capability → S3: hri/inbound/834/output/
                                                                   ↓
                                                              Partnership (HRI)
                                                                   ↓
                                                           Profile (from b2bi-shared)
```

## Resources

| Resource | Type | Description |
|----------|------|-------------|
| `awscc_b2bi_transformer.inbound_834` | Transformer | JSONATA validation for 834 enrollment |
| `awscc_b2bi_capability.inbound_834` | Capability | Inbound EDI processing with S3 paths |
| `awscc_b2bi_partnership.hri_834` | Partnership | HRI trading partner relationship |
| `awscc_b2bi_profile.shared` | Profile | Shared B2BI Profile from b2bi-shared |

## Dependencies

- **b2bi-shared**: Provides the shared B2BI Profile

## Usage

```bash
# Must deploy b2bi-shared first
cd environments/dev/b2bi-hri-834
terraform init
terraform plan -var-file=b2bi-hri-834.tfvars
terraform apply -var-file=b2bi-hri-834.tfvars
```

## HRI 834 Characteristics

Per HRI companion guide:
- **Payer (1000B)**: N101=IN, N103=FI (Federal Tax ID), N104=35-1682400
- **INS02 relationship codes**: 18 (Subscriber/Self), 01 (Spouse), 17 (Step-Child), 19 (Child)
- **REF*0F**: Employee ID or Group+Policy Number (required; group/plan specific — supplied by HRI)
- **REF*1L**: Group/Policy Number (situational; group/plan specific — supplied by HRI)
- **Member DTP**: 345 (Eligibility), 341 (Employment Begin), 336 (Hire Date — Subscriber only)
- **NM108**: 34 (SSN qualifier, situational)
- **DMG03 gender codes**: F (Female), M (Male), U (Unknown)
- **PER contact types**: TE, WP, MP, DF (email/EM not ingested by HRI)
- **2300 DTP**: 348 (Benefit Begin, required), 345 (Eligibility), 543 (Term — only when not plan term date)
- **HD01**: 001, 021, 024 (Addition/Termination)

## Validation

The JSONATA transformer validates HRI-specific 834 rules:
- ISA/GS/ST envelope segments (GS01=BE, GS08=005010X220A1)
- BGN segment (purpose code, action code, date format)
- Loop 1000A (Plan Sponsor P5 with identifier)
- Loop 1000B (HRI Payer: N101=IN, N103=FI, N104=35-1682400)
- Loop 2000 INS: subscriber=18, dependent in [01, 17, 19]
- REF*0F (Subscriber Number / Employee ID) required
- REF*1L (Group/Policy Number) validated if present
- DTP*336 (Hire Date) subscriber-only enforcement
- Loop 2100A (NM1 name, N3/N4 address situational, DMG demographics)
- Loop 2300 (HD coverage, DTP*348 benefit begin required, DTP*543 term situational)

## Editing Validation Rules

Edit `mappings/hri-834-mapping.jsonata` to modify validation rules.

See [B2BI_TERRAFORM_GUIDE.md](../../../B2BI_TERRAFORM_GUIDE.md) for full deployment guide.
