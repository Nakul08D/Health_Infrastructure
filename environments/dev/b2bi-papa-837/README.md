# B2BI PAPA 837P - Inbound Professional Claims

Terraform component for PAPA's inbound 837P (Professional Claims) EDI pipeline using AWS B2B Data Interchange.

## Architecture

```
PAPA → S3 (papa/inbound/837P/input/) → B2BI Transformer (validation) → S3 (papa/inbound/837P/output/)
```

- **Transformer**: Parses X12 837P (005010X222A1), applies Qualexa incoming validation rules via JSONATA
- **Capability**: Routes inbound 837P files between S3 input/output locations
- **Partnership**: Links PAPA as a trading partner to the shared Qualexa B2BI profile

## Validation Rules

The JSONATA mapping (`mappings/papa-837p-mapping.jsonata`) implements the Qualexa 837 Trading Partner Validation Rules for 837P transactions:

| Area | Validations |
|------|------------|
| **Envelope (ISA/GS/ST)** | ISA01-ISA16 field validation, receiver ID = 861643803, version 00501/005010X222A1, separator checks |
| **1000A Submitter** | Name and identifier required |
| **1000B Receiver** | Must be "Qualexa" / "861643803" |
| **2010AA Billing Provider** | NPI (10-digit + Luhn), NM108="XX", address, state, ZIP, Tax ID (EI/SY) |
| **2000B/2010BA Subscriber** | SBR payer responsibility, name, DOB, gender, subscriber ID |
| **2010BB Payer** | Payer name and ID required |
| **2300 Claim** | CLM account number, charge amount, POS, frequency code, assignments, diagnosis (ICD-10), HI qualifier |
| **2400 Service Line** | SV1 procedure code, modifiers, charge, units, diagnosis pointer, service date |
| **2310B/2420A Rendering** | NPI validation |
| **2310C/E Service Facility** | NPI and address validation |
| **2320/2330A Other Payer** | Other payer info when secondary/tertiary |
| **PWK/HCP** | Repricing notes, edit codes (VCE/OCE/MCE/GPCS), pricing method |

Severity levels: `REJECT` (file-level), `ERROR` (claim-level), `WARNING`, `INFORMATIONAL`

## Prerequisites

Deploy `b2bi-shared` first (shared profile).

## Usage

```bash
cd environments/dev/b2bi-papa-837
terraform init
terraform plan -var-file=b2bi-papa-837.tfvars
terraform apply -var-file=b2bi-papa-837.tfvars
```

## S3 Directory Structure

```
qhs-xfer/
  papa/
    inbound/
      837P/
        input/    ← Drop raw 837P files here
        output/   ← Validated JSON output appears here
```

## Extending

To add 837I or other transaction types for PAPA, add additional transformer + capability resources to `main.tf` and create corresponding JSONATA mappings.
