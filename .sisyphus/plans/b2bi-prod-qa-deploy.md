# Deploy B2BI to Prod & QA — Full Infrastructure Plan

## TL;DR

> **Quick Summary**: Deploy all 5 B2BI component directories to prod (mirroring dev), update S3 bucket policies in dev + prod, add S3→SQS event notifications in prod + QA, update cross-region S3 replication rules between dev↔QA for new vendors, and inject trading partner ID environment variables into data-pipelines-python across all 3 environments.
>
> **Deliverables**:
> - 5 prod B2BI component directories (`b2bi-shared`, `b2bi-reveleer`, `b2bi-cigna-834`, `b2bi-avesis-834`, `b2bi-scripius-834`)
> - Updated bucket policies in `environments/dev/shared/main.tf` and `environments/prod/shared/main.tf`
> - S3 event notifications in `environments/prod/shared/main.tf` and `environments/qa/shared/main.tf`
> - Updated S3 replication rules in `environments/dev/shared/main.tf` (dev→QA) and `environments/qa/shared/main.tf` (QA→dev)
> - Trading partner ID env vars in `dpp.tfvars` for dev, QA, and prod
>
> **Estimated Effort**: Large
> **Parallel Execution**: YES — 4 waves
> **Critical Path**: Task 1 (prod b2bi-shared) → Tasks 2-5 (vendor B2BI stacks) → Task 12 (trading partner IDs)

---

## Context

### Original Request
Implement GitHub Issue #54: "Deploy AWS B2BI Infrastructure to Prod & QA, Add Trading Partner IDs to Data Pipelines." 6 acceptance criteria, 17+ sub-tasks. User wants dev B2BI structure mirrored to prod, QA to have logical S3 replication rules, and a detailed implementation plan.

### Interview Summary
**Key Discussions**:
- Dev is the source of truth for all B2BI components — prod must mirror exact file layout
- Prod B2BI-Reveleer exists but uses outdated CloudFormation — needs complete rewrite to native AWSCC
- QA doesn't have B2BI directly (us-west-1 doesn't support it) — uses cross-region S3 replication from dev
- Reveleer inbound 834 should route to the core-api queue (`QHSCOREAPIJOBRUNNER`), not data-pipelines-python queue
- Trading partner IDs are unknown until `terraform apply` — use `"TBD-after-apply"` placeholders

**Research Findings**:
- Dev has 5 B2BI components: `b2bi-shared`, `b2bi-reveleer` (837P+837I+834), `b2bi-cigna-834`, `b2bi-avesis-834`, `b2bi-scripius-834`
- Prod shared already has SQS queues: `QHSCOREAPIJOBRUNNER-PROD` and `data-pipelines-python-queue-prod`
- Dev shared bucket policy covers Reveleer 837P+837I and Cigna 834, but is MISSING Avesis, Scripius, and Reveleer 834
- Prod shared bucket policy covers ONLY Reveleer 837P — missing everything else
- Dev→QA replication covers only Reveleer 837P+837I output/failed — missing all 834 vendors
- QA→Dev replication covers only Reveleer 837P+837I input — missing all 834 vendors
- No S3 event notifications exist in any environment

### Metis Review
**Identified Gaps** (addressed):
- S3 notification overwrite risk: Will use single authoritative `aws_s3_bucket_notification` per bucket enumerating ALL queue configs
- Prod Reveleer rewrite strategy: Create fresh AWSCC-native resources alongside existing CloudFormation (CFN cleanup is separate)
- Replication loop risk: Mitigated by existing prefix partitioning (input one way, output/failed the other)
- Trading partner ID source: Placeholder values until `terraform apply` creates partnerships

---

## Work Objectives

### Core Objective
Deploy all B2BI vendor pipelines to production, enable S3 event-driven processing in prod and QA, update cross-region replication for all vendors, and inject trading partner IDs into data-pipelines-python.

### Concrete Deliverables
- `environments/prod/b2bi-shared/` — 7 files (main.tf, variables.tf, outputs.tf, backend.tf, providers.tf, b2bi-shared.tfvars.example, README.md)
- `environments/prod/b2bi-reveleer/` — Complete rewrite: 8 files (main.tf, variables.tf, outputs.tf, backend.tf, providers.tf, b2bi-reveleer.tfvars.example, README.md) + `mappings/` directory (3 JSONATA files)
- `environments/prod/b2bi-cigna-834/` — 8 files + `mappings/` (1 JSONATA file)
- `environments/prod/b2bi-avesis-834/` — 8 files + `mappings/` (1 JSONATA file)
- `environments/prod/b2bi-scripius-834/` — 8 files + `mappings/` (1 JSONATA file)
- Updated `environments/dev/shared/main.tf` — bucket policy + replication rules for Avesis, Scripius, Reveleer 834
- Updated `environments/prod/shared/main.tf` — bucket policy for ALL vendors + S3→SQS event notifications
- Updated `environments/qa/shared/main.tf` — S3→SQS event notifications + replication rules for new vendors
- Updated `environments/{dev,qa,prod}/data-pipelines-python/dpp.tfvars` — trading partner ID env vars

### Definition of Done
- [x] All prod B2BI component directories exist and mirror dev structure
- [x] `./terraform.sh plan -var-file=<tfvars>` exits 0 for each new/updated component (syntax validation)
- [x] Prod bucket policy includes B2BI statements for ALL vendors (Reveleer 837P/837I/834, Cigna 834, Avesis 834, Scripius 834)
- [x] Dev bucket policy includes B2BI statements for ALL vendors
- [x] S3 event notifications configured for prod and QA buckets
- [x] Dev→QA replication rules include all vendor output/failed prefixes
- [x] QA→Dev replication rules include all vendor input prefixes
- [x] Trading partner ID env vars present in all 3 dpp.tfvars files

### Must Have
- All prod B2BI files mirror dev's structure (same variables, same resource patterns, same lifecycle blocks)
- All transformers have `lifecycle { ignore_changes = [tags] }` — required due to AWSCC provider tag reordering bug
- Prod B2BI region is `us-east-1` (prod AWS region)
- Prod S3 bucket is `qhs-xfer-prod` (not `qhs-xfer`)
- Backend for prod B2BI components: bucket `terraform-state-bucket-dev1925`, region `us-east-2`, DynamoDB `terraform-locks-prod`
- Provider versions: AWSCC `~> 1.0`, AWS `~> 6.0`, Terraform `>= 1.0`
- Single authoritative `aws_s3_bucket_notification` resource per bucket (prevents overwrite of existing notifications)
- Reveleer 834 output notifications route to `QHSCOREAPIJOBRUNNER` queue (not data-pipelines-python queue)

### Must NOT Have (Guardrails)
- Do NOT modify any existing B2BI resources in dev (only shared/main.tf bucket policies and replication)
- Do NOT attempt to import or migrate the existing prod CloudFormation B2BI stack — create fresh AWSCC resources
- Do NOT delete or modify the existing `environments/prod/b2bi-reveleer/` CloudFormation code — the rewrite replaces the content in-place
- Do NOT expand scope beyond the 6 acceptance criteria (no monitoring, alarms, new vendors, or Lambda additions)
- Do NOT add `condition` blocks to dev bucket policy B2BI statements (dev doesn't use them; prod does)
- Do NOT change SQS queue names, DLQ configurations, or redrive policies
- Do NOT modify any `terraform_remote_state` references in existing components outside the scope
- Do NOT create new S3 buckets — use existing `qhs-xfer`, `qhs-xfer-qa`, `qhs-xfer-prod`

---

## Verification Strategy

> **ZERO HUMAN INTERVENTION** — ALL verification is agent-executed. No exceptions.

### Test Decision
- **Infrastructure exists**: NO (this is a Terraform infrastructure repo, not application code)
- **Automated tests**: None (Terraform validation via `terraform validate` and `terraform plan` serve as verification)
- **Framework**: N/A

### QA Policy
Every task MUST include agent-executed QA scenarios. Evidence saved to `.sisyphus/evidence/task-{N}-{scenario-slug}.{ext}`.

- **Terraform files**: Use Bash — `terraform validate`, `terraform fmt -check`, syntax verification
- **Content verification**: Use Grep/Read — verify specific resource blocks, variable names, policy statements exist
- **Cross-reference checks**: Use Read — compare prod files against dev source of truth

---

## Execution Strategy

### Parallel Execution Waves

```
Wave 1 (Start Immediately — prod B2BI shared + dev/prod/QA shared updates):
├── Task 1: Create environments/prod/b2bi-shared/ [quick]
├── Task 6: Update dev shared bucket policy for missing vendors [quick]
├── Task 7: Update prod shared bucket policy for ALL vendors [unspecified-high]
├── Task 8: Add S3 event notifications to prod shared [unspecified-high]
├── Task 9: Update dev shared S3 replication rules (dev→QA) [unspecified-high]
├── Task 10: Update QA shared S3 replication rules (QA→dev) [unspecified-high]
└── Task 11: Add S3 event notifications to QA shared [unspecified-high]

Wave 2 (After Task 1 — prod B2BI vendor stacks, MAX PARALLEL):
├── Task 2: Rewrite environments/prod/b2bi-reveleer/ [unspecified-high]
├── Task 3: Create environments/prod/b2bi-cigna-834/ [quick]
├── Task 4: Create environments/prod/b2bi-avesis-834/ [quick]
└── Task 5: Create environments/prod/b2bi-scripius-834/ [quick]

Wave 3 (After Wave 2 — trading partner IDs):
└── Task 12: Add trading partner ID env vars to all 3 dpp.tfvars [quick]

Wave FINAL (After ALL tasks — independent review, 4 parallel):
├── Task F1: Plan compliance audit [oracle]
├── Task F2: Code quality review — terraform fmt + validate [unspecified-high]
├── Task F3: Cross-reference QA — verify prod mirrors dev [unspecified-high]
└── Task F4: Scope fidelity check [deep]

Critical Path: Task 1 → Task 2 → Task 12 → F1-F4
Parallel Speedup: ~65% faster than sequential
Max Concurrent: 7 (Wave 1)
```

### Dependency Matrix

| Task | Depends On | Blocks | Wave |
|------|-----------|--------|------|
| 1 | — | 2, 3, 4, 5 | 1 |
| 2 | 1 | 12 | 2 |
| 3 | 1 | 12 | 2 |
| 4 | 1 | 12 | 2 |
| 5 | 1 | 12 | 2 |
| 6 | — | — | 1 |
| 7 | — | — | 1 |
| 8 | — | — | 1 |
| 9 | — | — | 1 |
| 10 | — | — | 1 |
| 11 | — | — | 1 |
| 12 | 2, 3, 4, 5 | F1-F4 | 3 |
| F1-F4 | ALL | — | FINAL |

### Agent Dispatch Summary

- **Wave 1**: 7 tasks — T1 → `quick`, T6 → `quick`, T7 → `unspecified-high`, T8 → `unspecified-high`, T9 → `unspecified-high`, T10 → `unspecified-high`, T11 → `unspecified-high`
- **Wave 2**: 4 tasks — T2 → `unspecified-high`, T3 → `quick`, T4 → `quick`, T5 → `quick`
- **Wave 3**: 1 task — T12 → `quick`
- **Wave FINAL**: 4 tasks — F1 → `oracle`, F2 → `unspecified-high`, F3 → `unspecified-high`, F4 → `deep`

---

## TODOs

> Implementation + Test = ONE Task. Never separate.
> EVERY task MUST have: Recommended Agent Profile + Parallelization info + QA Scenarios.
> **A task WITHOUT QA Scenarios is INCOMPLETE. No exceptions.**

- [x] 1. Create `environments/prod/b2bi-shared/` — Prod B2BI Shared Profile

  **What to do**:
  - Create directory `environments/prod/b2bi-shared/`
  - Create `main.tf`: Single `awscc_b2bi_profile` resource, identical structure to `environments/dev/b2bi-shared/main.tf` (22 lines). Uses `var.profile_name`, `var.profile_business_name`, etc. No changes to resource logic — only environment-specific values differ via tfvars.
  - Create `variables.tf`: Mirror `environments/dev/b2bi-shared/variables.tf` exactly (41 lines). Variables: `aws_region` (default `"us-east-1"` — prod region, NOT `us-east-2`), `environment` (default `"prod"`), `profile_name`, `profile_business_name`, `profile_email`, `profile_phone`, `profile_logging`.
  - Create `outputs.tf`: Mirror `environments/dev/b2bi-shared/outputs.tf` exactly (14 lines). Outputs: `profile_id`, `profile_arn`, `profile_name`.
  - Create `backend.tf`: S3 backend with `key = "b2bi-shared/terraform.tfstate"`, `encrypt = true`, `dynamodb_table = "terraform-locks-prod"`. Note: use partial config pattern (bucket/region via `-backend-config` flags) matching `environments/prod/shared/backend.tf` style.
  - Create `providers.tf`: Mirror `environments/dev/b2bi-shared/providers.tf`. Required providers: `awscc = { source = "hashicorp/awscc", version = "~> 1.0" }`, `aws = { source = "hashicorp/aws", version = "~> 6.0" }`. Terraform `required_version = ">= 1.0"`. Provider `awscc { region = var.aws_region }`, Provider `aws { region = var.aws_region }`.
  - Create `b2bi-shared.tfvars.example`: Template with placeholder values for all variables.

  **Must NOT do**:
  - Do NOT use `us-east-2` for the region default — prod is `us-east-1`
  - Do NOT add any resources beyond what dev has (no extra tags, no extra outputs)
  - Do NOT hardcode the state bucket in backend.tf — use partial config pattern

  **Recommended Agent Profile**:
  - **Category**: `quick`
    - Reason: Simple file scaffolding with known patterns — copy dev structure with prod values
  - **Skills**: []
    - No specialized skills needed — straightforward file creation
  - **Skills Evaluated but Omitted**:
    - `playwright`: No browser interaction needed
    - `git-master`: No git operations in this task

  **Parallelization**:
  - **Can Run In Parallel**: YES
  - **Parallel Group**: Wave 1 (with Tasks 6, 7, 8, 9, 10, 11)
  - **Blocks**: Tasks 2, 3, 4, 5 (vendor stacks need b2bi-shared profile_id)
  - **Blocked By**: None (can start immediately)

  **References**:

  **Pattern References** (existing code to follow):
  - `environments/dev/b2bi-shared/main.tf` — Exact resource structure to mirror (awscc_b2bi_profile)
  - `environments/dev/b2bi-shared/variables.tf` — All variable definitions to copy (change defaults for prod)
  - `environments/dev/b2bi-shared/outputs.tf` — All output definitions to copy verbatim
  - `environments/dev/b2bi-shared/providers.tf` — Provider block structure with AWSCC + AWS

  **API/Type References**:
  - `environments/dev/b2bi-shared/backend.tf` — Backend config pattern (S3 key, DynamoDB table format)
  - `environments/prod/shared/backend.tf` — Prod backend partial config pattern (key + encrypt + dynamodb_table only, rest via -backend-config)

  **External References**:
  - AWSCC B2BI Profile: https://registry.terraform.io/providers/hashicorp/awscc/latest/docs/resources/b2bi_profile

  **WHY Each Reference Matters**:
  - Dev b2bi-shared is the canonical source — copy every file, change only `aws_region` default (`us-east-1`), `environment` default (`prod`), and `dynamodb_table` (`terraform-locks-prod`)
  - Prod shared backend.tf shows the partial config pattern used in prod (no bucket/region in file)

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY):**

  ```
  Scenario: Directory structure matches dev
    Tool: Bash
    Preconditions: Task complete
    Steps:
      1. Run: ls -la environments/prod/b2bi-shared/
      2. Assert files exist: main.tf, variables.tf, outputs.tf, backend.tf, providers.tf, b2bi-shared.tfvars.example
      3. Run: diff <(grep "resource\|variable\|output" environments/dev/b2bi-shared/main.tf) <(grep "resource\|variable\|output" environments/prod/b2bi-shared/main.tf)
      4. Assert: resource names are identical
    Expected Result: All 6 files present; resource/variable/output names match dev exactly
    Failure Indicators: Missing files, different resource names, missing providers
    Evidence: .sisyphus/evidence/task-1-dir-structure.txt

  Scenario: Prod-specific values are correct
    Tool: Bash (grep)
    Preconditions: Files created
    Steps:
      1. Run: grep 'default.*=.*"us-east-1"' environments/prod/b2bi-shared/variables.tf
      2. Assert: aws_region default is "us-east-1" (NOT us-east-2)
      3. Run: grep 'default.*=.*"prod"' environments/prod/b2bi-shared/variables.tf
      4. Assert: environment default is "prod"
      5. Run: grep 'dynamodb_table.*=.*"terraform-locks-prod"' environments/prod/b2bi-shared/backend.tf
      6. Assert: DynamoDB table is terraform-locks-prod
      7. Run: grep 'key.*=.*"b2bi-shared/terraform.tfstate"' environments/prod/b2bi-shared/backend.tf
      8. Assert: State key is b2bi-shared/terraform.tfstate
    Expected Result: All 4 grep commands return exactly 1 match each
    Failure Indicators: Wrong region, wrong environment, wrong DynamoDB table, wrong state key
    Evidence: .sisyphus/evidence/task-1-prod-values.txt

  Scenario: Provider versions match dev
    Tool: Bash (grep)
    Preconditions: providers.tf created
    Steps:
      1. Run: grep 'version.*=.*"~> 1.0"' environments/prod/b2bi-shared/providers.tf
      2. Assert: AWSCC version constraint present
      3. Run: grep 'version.*=.*"~> 6.0"' environments/prod/b2bi-shared/providers.tf
      4. Assert: AWS version constraint present
      5. Run: grep 'required_version.*=.*">= 1.0"' environments/prod/b2bi-shared/providers.tf
      6. Assert: Terraform version constraint present
    Expected Result: All 3 version constraints present
    Failure Indicators: Missing or wrong version constraints
    Evidence: .sisyphus/evidence/task-1-providers.txt
  ```

  **Evidence to Capture:**
  - [ ] task-1-dir-structure.txt
  - [ ] task-1-prod-values.txt
  - [ ] task-1-providers.txt

  **Commit**: YES
  - Message: `feat(b2bi): add prod b2bi-shared component`
  - Files: `environments/prod/b2bi-shared/*`
  - Pre-commit: `terraform fmt -check environments/prod/b2bi-shared/`

- [x] 2. Rewrite `environments/prod/b2bi-reveleer/` — Native AWSCC (Replace CloudFormation)

  **What to do**:
  - **REPLACE** the entire contents of `environments/prod/b2bi-reveleer/` with native AWSCC resources mirroring `environments/dev/b2bi-reveleer/`
  - Delete or overwrite `main.tf` (currently 79 lines of CloudFormation `aws_cloudformation_stack`) with native AWSCC code mirroring dev's `main.tf` (243 lines):
    - 3 `awscc_b2bi_transformer` resources: `reveleer_837p_transformer`, `reveleer_837i_transformer`, `reveleer_834_transformer` — each with `edi_type`, `mapping_template` (from JSONATA file), `sample_documents`, `status = "active"`, and `lifecycle { ignore_changes = [tags] }`
    - 3 `awscc_b2bi_capability` resources: `reveleer_837p_capability`, `reveleer_837i_capability`, `reveleer_834_capability` — each with `type = "edi"`, `configuration` block referencing transformer and S3 locations
    - 1 `awscc_b2bi_partnership` resource: `reveleer_partnership` — with `profile_id` from remote state, `capabilities` list, `email`, `name`
    - 1 `data "terraform_remote_state" "b2bi_shared"` — pointing to `b2bi-shared/terraform.tfstate` in the PROD state bucket (use partial config or the full bucket reference as per dev pattern)
  - Overwrite `variables.tf` mirroring dev (95 lines): `aws_region` (default `"us-east-1"`), `environment` (default `"prod"`), `prefix_837p` (default `"Reveleer-837P"`), `prefix_837i` (default `"Reveleer-837I"`), `prefix_834` (default `"Reveleer-834"`), `s3_bucket_name` (default `"qhs-xfer-prod"` — NOT `qhs-xfer`), S3 keys for each transaction type, `partnership_name`, `partnership_email`, `validate_edi` (default `true`)
  - Overwrite `outputs.tf` mirroring dev (124 lines): outputs for all 3 transformers, 3 capabilities, and 1 partnership
  - Overwrite `backend.tf`: `key = "b2bi-reveleer/terraform.tfstate"`, `dynamodb_table = "terraform-locks-prod"`, partial config pattern
  - Create/overwrite `providers.tf`: same as Task 1 providers
  - Create `b2bi-reveleer.tfvars.example`
  - Create `mappings/` directory with 3 JSONATA files copied BYTE-IDENTICAL from dev:
    - `mappings/reveleer-837p-mapping.jsonata` ← copy from `environments/dev/b2bi-reveleer/mappings/reveleer-837p-mapping.jsonata` (589 lines)
    - `mappings/reveleer-837i-mapping.jsonata` ← copy from `environments/dev/b2bi-reveleer/mappings/reveleer-837i-mapping.jsonata` (862 lines)
    - `mappings/reveleer-834-mapping.jsonata` ← copy from `environments/dev/b2bi-reveleer/mappings/reveleer-834-mapping.jsonata` (579 lines)
  - The `terraform_remote_state` data source must reference: `backend = "s3"`, config with `key = "b2bi-shared/terraform.tfstate"`. For prod, check how the existing CloudFormation file references shared state — it uses `bucket = "terraform-state-bucket-dev1925"`, `key = "shared-prod/terraform.tfstate"`, `region = "us-east-2"` for the shared infra. BUT for b2bi-shared, the key should be `b2bi-shared/terraform.tfstate`. Match dev's remote_state pattern but with prod's bucket.

  **Must NOT do**:
  - Do NOT preserve any CloudFormation code — this is a complete replacement
  - Do NOT attempt `terraform import` of existing CFN-managed resources
  - Do NOT change JSONATA mapping content — must be byte-identical to dev
  - Do NOT omit `lifecycle { ignore_changes = [tags] }` on ANY transformer
  - Do NOT use `us-east-2` for region default — prod B2BI is in `us-east-1`
  - Do NOT use `qhs-xfer` as bucket name — prod bucket is `qhs-xfer-prod`

  **Recommended Agent Profile**:
  - **Category**: `unspecified-high`
    - Reason: Complex rewrite involving multiple resources, remote state references, and JSONATA file copies. Needs careful attention to prod-specific values while mirroring dev structure exactly.
  - **Skills**: []
    - No specialized skills needed — file creation and copying
  - **Skills Evaluated but Omitted**:
    - `playwright`: No browser interaction
    - `git-master`: No git operations in this task

  **Parallelization**:
  - **Can Run In Parallel**: YES (with Tasks 3, 4, 5)
  - **Parallel Group**: Wave 2 (with Tasks 3, 4, 5)
  - **Blocks**: Task 12 (trading partner IDs need partnership outputs)
  - **Blocked By**: Task 1 (needs b2bi-shared profile_id via remote state)

  **References**:

  **Pattern References** (existing code to follow):
  - `environments/dev/b2bi-reveleer/main.tf` — EXACT resource structure to mirror (3 transformers, 3 capabilities, 1 partnership, 1 remote_state data source). Lines 1-243.
  - `environments/dev/b2bi-reveleer/variables.tf` — All variable definitions (95 lines). Change defaults: `aws_region` → `us-east-1`, `environment` → `prod`, `s3_bucket_name` → `qhs-xfer-prod`
  - `environments/dev/b2bi-reveleer/outputs.tf` — All output definitions (124 lines) — copy verbatim
  - `environments/dev/b2bi-reveleer/backend.tf` — Backend pattern: change DynamoDB to `terraform-locks-prod`

  **API/Type References**:
  - `environments/prod/b2bi-reveleer/main.tf` (CURRENT — lines 1-79) — shows the OLD CloudFormation approach. Reference ONLY to understand what remote_state config prod uses (bucket, region). Do NOT copy any resource patterns from this file.
  - `environments/prod/b2bi-reveleer/backend.tf` — existing backend config to preserve key name

  **Test References**:
  - `environments/dev/b2bi-reveleer/mappings/reveleer-837p-mapping.jsonata` (589 lines) — copy verbatim
  - `environments/dev/b2bi-reveleer/mappings/reveleer-837i-mapping.jsonata` (862 lines) — copy verbatim
  - `environments/dev/b2bi-reveleer/mappings/reveleer-834-mapping.jsonata` (579 lines) — copy verbatim

  **WHY Each Reference Matters**:
  - Dev b2bi-reveleer is the canonical source for ALL resources — prod must be structurally identical
  - The existing prod b2bi-reveleer main.tf shows that prod references `terraform-state-bucket-dev1925` for state bucket — use this for the remote_state data source
  - JSONATA mappings define the EDI-to-JSON transformation logic — they must be identical across environments

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY):**

  ```
  Scenario: Resource structure matches dev
    Tool: Bash
    Preconditions: Task complete
    Steps:
      1. Run: grep -c "awscc_b2bi_transformer" environments/prod/b2bi-reveleer/main.tf
      2. Assert: count is 3 (837P, 837I, 834)
      3. Run: grep -c "awscc_b2bi_capability" environments/prod/b2bi-reveleer/main.tf
      4. Assert: count is 3
      5. Run: grep -c "awscc_b2bi_partnership" environments/prod/b2bi-reveleer/main.tf
      6. Assert: count is 1
      7. Run: grep -c "lifecycle" environments/prod/b2bi-reveleer/main.tf
      8. Assert: count is 3 (one per transformer)
      9. Run: grep "aws_cloudformation_stack" environments/prod/b2bi-reveleer/main.tf
      10. Assert: NO matches (CloudFormation code is gone)
    Expected Result: 3 transformers, 3 capabilities, 1 partnership, 3 lifecycle blocks, 0 CloudFormation references
    Failure Indicators: Wrong resource counts, CloudFormation code remaining, missing lifecycle blocks
    Evidence: .sisyphus/evidence/task-2-resource-structure.txt

  Scenario: JSONATA mappings are byte-identical to dev
    Tool: Bash
    Preconditions: Mappings copied
    Steps:
      1. Run: diff environments/dev/b2bi-reveleer/mappings/reveleer-837p-mapping.jsonata environments/prod/b2bi-reveleer/mappings/reveleer-837p-mapping.jsonata
      2. Assert: no diff output (identical)
      3. Run: diff environments/dev/b2bi-reveleer/mappings/reveleer-837i-mapping.jsonata environments/prod/b2bi-reveleer/mappings/reveleer-837i-mapping.jsonata
      4. Assert: no diff output (identical)
      5. Run: diff environments/dev/b2bi-reveleer/mappings/reveleer-834-mapping.jsonata environments/prod/b2bi-reveleer/mappings/reveleer-834-mapping.jsonata
      6. Assert: no diff output (identical)
    Expected Result: All 3 mapping files are byte-identical to dev
    Failure Indicators: Any diff output indicates mapping was modified
    Evidence: .sisyphus/evidence/task-2-mapping-diff.txt

  Scenario: Prod-specific values correct
    Tool: Bash (grep)
    Preconditions: Files created
    Steps:
      1. Run: grep 'default.*=.*"us-east-1"' environments/prod/b2bi-reveleer/variables.tf
      2. Assert: aws_region default is us-east-1
      3. Run: grep 'default.*=.*"qhs-xfer-prod"' environments/prod/b2bi-reveleer/variables.tf
      4. Assert: s3_bucket_name default is qhs-xfer-prod
      5. Run: grep 'default.*=.*"prod"' environments/prod/b2bi-reveleer/variables.tf
      6. Assert: environment default is prod
      7. Run: grep 'terraform_remote_state' environments/prod/b2bi-reveleer/main.tf
      8. Assert: remote state data source exists pointing to b2bi-shared state
    Expected Result: All prod-specific values correct, remote state configured
    Failure Indicators: Dev values leaked into prod files
    Evidence: .sisyphus/evidence/task-2-prod-values.txt

  Scenario: No CloudFormation remnants
    Tool: Bash (grep)
    Preconditions: Rewrite complete
    Steps:
      1. Run: grep -ri "cloudformation" environments/prod/b2bi-reveleer/
      2. Assert: zero matches
      3. Run: grep -ri "aws_cloudformation" environments/prod/b2bi-reveleer/
      4. Assert: zero matches
    Expected Result: No CloudFormation references anywhere in the directory
    Failure Indicators: Any CloudFormation string found
    Evidence: .sisyphus/evidence/task-2-no-cfn.txt
  ```

  **Evidence to Capture:**
  - [ ] task-2-resource-structure.txt
  - [ ] task-2-mapping-diff.txt
  - [ ] task-2-prod-values.txt
  - [ ] task-2-no-cfn.txt

  **Commit**: YES
  - Message: `feat(b2bi): rewrite prod b2bi-reveleer to native AWSCC`
  - Files: `environments/prod/b2bi-reveleer/*`
  - Pre-commit: `terraform fmt -check environments/prod/b2bi-reveleer/`

- [x] 3. Create `environments/prod/b2bi-cigna-834/` — Prod Cigna 834 Pipeline

  **What to do**:
  - Create directory `environments/prod/b2bi-cigna-834/`
  - Create `main.tf` mirroring `environments/dev/b2bi-cigna-834/main.tf` (100 lines):
    - 1 `awscc_b2bi_transformer` resource (`cigna_834_transformer`) with `lifecycle { ignore_changes = [tags] }` — NOTE: dev's cigna transformer does NOT have this lifecycle block, but our guardrail says ALL transformers MUST have it. ADD IT.
    - 1 `awscc_b2bi_capability` resource (`cigna_834_capability`)
    - 1 `awscc_b2bi_partnership` resource (`cigna_834_partnership`)
    - 1 `data "terraform_remote_state" "b2bi_shared"` pointing to `b2bi-shared/terraform.tfstate`
  - Create `variables.tf` mirroring dev (61 lines): `aws_region` (default `"us-east-1"`), `environment` (default `"prod"`), `prefix` (default `"Cigna-834"`), `s3_bucket_name` (default `"qhs-xfer-prod"`), `s3_input_key` (default `"cigna/inbound/834/input/"`), `s3_output_key` (default `"cigna/inbound/834/output/"`)
  - Create `outputs.tf` mirroring dev (44 lines)
  - Create `backend.tf`: `key = "b2bi-cigna-834/terraform.tfstate"`, `dynamodb_table = "terraform-locks-prod"`, partial config
  - Create `providers.tf`: same AWSCC + AWS provider pattern
  - Create `b2bi-cigna-834.tfvars.example`
  - Create `mappings/cigna-834-mapping.jsonata` — BYTE-IDENTICAL copy from `environments/dev/b2bi-cigna-834/mappings/cigna-834-mapping.jsonata` (547 lines)

  **Must NOT do**:
  - Do NOT omit `lifecycle { ignore_changes = [tags] }` on the transformer — even though dev is missing it, our guardrail requires it
  - Do NOT modify JSONATA mapping content
  - Do NOT use dev region or dev bucket name

  **Recommended Agent Profile**:
  - **Category**: `quick`
    - Reason: Straightforward directory scaffolding — mirror dev with prod values
  - **Skills**: []
  - **Skills Evaluated but Omitted**:
    - `playwright`: No browser interaction

  **Parallelization**:
  - **Can Run In Parallel**: YES (with Tasks 2, 4, 5)
  - **Parallel Group**: Wave 2
  - **Blocks**: Task 12
  - **Blocked By**: Task 1

  **References**:

  **Pattern References**:
  - `environments/dev/b2bi-cigna-834/main.tf` — Resource structure (1 transformer, 1 capability, 1 partnership). Note: dev is MISSING `lifecycle { ignore_changes = [tags] }` on the transformer — ADD it in prod.
  - `environments/dev/b2bi-cigna-834/variables.tf` — Variable definitions. Change: `aws_region` → `us-east-1`, `environment` → `prod`, `s3_bucket_name` → `qhs-xfer-prod`
  - `environments/dev/b2bi-cigna-834/outputs.tf` — Output definitions, copy verbatim
  - `environments/dev/b2bi-cigna-834/backend.tf` — Backend pattern
  - `environments/dev/b2bi-cigna-834/mappings/cigna-834-mapping.jsonata` (547 lines) — Copy verbatim

  **WHY Each Reference Matters**:
  - Dev cigna-834 is the source of truth for resource structure, but prod MUST add the lifecycle block that dev is missing
  - The 834-vendor pattern (prefix, s3_input_key, s3_output_key) is simpler than the reveleer pattern (no 837P/837I split)

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY):**

  ```
  Scenario: Resource structure correct with lifecycle block
    Tool: Bash
    Preconditions: Task complete
    Steps:
      1. Run: grep -c "awscc_b2bi_transformer" environments/prod/b2bi-cigna-834/main.tf
      2. Assert: count is 1
      3. Run: grep -c "awscc_b2bi_capability" environments/prod/b2bi-cigna-834/main.tf
      4. Assert: count is 1
      5. Run: grep -c "awscc_b2bi_partnership" environments/prod/b2bi-cigna-834/main.tf
      6. Assert: count is 1
      7. Run: grep -c "lifecycle" environments/prod/b2bi-cigna-834/main.tf
      8. Assert: count is 1 (lifecycle block on transformer)
    Expected Result: 1 transformer with lifecycle, 1 capability, 1 partnership
    Failure Indicators: Missing lifecycle block, wrong resource counts
    Evidence: .sisyphus/evidence/task-3-resource-structure.txt

  Scenario: JSONATA mapping byte-identical
    Tool: Bash
    Preconditions: Mapping copied
    Steps:
      1. Run: diff environments/dev/b2bi-cigna-834/mappings/cigna-834-mapping.jsonata environments/prod/b2bi-cigna-834/mappings/cigna-834-mapping.jsonata
      2. Assert: no diff output
    Expected Result: Mapping file identical to dev
    Failure Indicators: Any diff output
    Evidence: .sisyphus/evidence/task-3-mapping-diff.txt

  Scenario: Prod-specific values correct
    Tool: Bash (grep)
    Preconditions: Files created
    Steps:
      1. Run: grep 'default.*=.*"us-east-1"' environments/prod/b2bi-cigna-834/variables.tf
      2. Assert: region is us-east-1
      3. Run: grep 'default.*=.*"qhs-xfer-prod"' environments/prod/b2bi-cigna-834/variables.tf
      4. Assert: bucket is qhs-xfer-prod
      5. Run: grep 'default.*=.*"prod"' environments/prod/b2bi-cigna-834/variables.tf
      6. Assert: environment is prod
    Expected Result: All prod-specific values correct
    Failure Indicators: Dev values in prod files
    Evidence: .sisyphus/evidence/task-3-prod-values.txt
  ```

  **Evidence to Capture:**
  - [ ] task-3-resource-structure.txt
  - [ ] task-3-mapping-diff.txt
  - [ ] task-3-prod-values.txt

  **Commit**: YES (groups with Tasks 4, 5)
  - Message: `feat(b2bi): add prod b2bi-cigna-834, b2bi-avesis-834, b2bi-scripius-834`
  - Files: `environments/prod/b2bi-cigna-834/*`
  - Pre-commit: `terraform fmt -check environments/prod/b2bi-cigna-834/`

- [x] 4. Create `environments/prod/b2bi-avesis-834/` — Prod Avesis 834 Pipeline

  **What to do**:
  - Create directory `environments/prod/b2bi-avesis-834/`
  - Create `main.tf` mirroring `environments/dev/b2bi-avesis-834/main.tf`:
    - 1 `awscc_b2bi_transformer` resource (`avesis_834_transformer`) with `lifecycle { ignore_changes = [tags] }` — ADD lifecycle even if dev is missing it
    - 1 `awscc_b2bi_capability` resource (`avesis_834_capability`)
    - 1 `awscc_b2bi_partnership` resource (`avesis_834_partnership`)
    - 1 `data "terraform_remote_state" "b2bi_shared"` → `b2bi-shared/terraform.tfstate`
  - Create `variables.tf`: `aws_region` (default `"us-east-1"`), `environment` (default `"prod"`), `prefix` (default `"Avesis-834"`), `s3_bucket_name` (default `"qhs-xfer-prod"`), `s3_input_key` (default `"avesis/inbound/834/input/"`), `s3_output_key` (default `"avesis/inbound/834/output/"`)
  - Create `outputs.tf` mirroring dev
  - Create `backend.tf`: `key = "b2bi-avesis-834/terraform.tfstate"`, `dynamodb_table = "terraform-locks-prod"`
  - Create `providers.tf`: AWSCC `~> 1.0` + AWS `~> 6.0`
  - Create `b2bi-avesis-834.tfvars.example`
  - Create `mappings/avesis-834-mapping.jsonata` — BYTE-IDENTICAL copy from `environments/dev/b2bi-avesis-834/mappings/avesis-834-mapping.jsonata` (434 lines)

  **Must NOT do**:
  - Do NOT omit lifecycle block on transformer
  - Do NOT modify JSONATA mapping content
  - Do NOT use dev region/bucket values

  **Recommended Agent Profile**:
  - **Category**: `quick`
    - Reason: Same scaffolding pattern as Task 3 — copy dev with prod values
  - **Skills**: []
  - **Skills Evaluated but Omitted**:
    - `playwright`: No browser interaction

  **Parallelization**:
  - **Can Run In Parallel**: YES (with Tasks 2, 3, 5)
  - **Parallel Group**: Wave 2
  - **Blocks**: Task 12
  - **Blocked By**: Task 1

  **References**:

  **Pattern References**:
  - `environments/dev/b2bi-avesis-834/main.tf` — Resource structure (1 transformer, 1 capability, 1 partnership). Same pattern as cigna-834. ADD lifecycle block.
  - `environments/dev/b2bi-avesis-834/variables.tf` — Variable definitions. Change: `aws_region` → `us-east-1`, `environment` → `prod`, `s3_bucket_name` → `qhs-xfer-prod`
  - `environments/dev/b2bi-avesis-834/outputs.tf` — Copy verbatim
  - `environments/dev/b2bi-avesis-834/backend.tf` — Backend pattern
  - `environments/dev/b2bi-avesis-834/mappings/avesis-834-mapping.jsonata` (434 lines) — Copy verbatim

  **WHY Each Reference Matters**:
  - Avesis follows the exact same 834-vendor pattern as Cigna — only prefix, S3 keys, and resource names differ
  - Mapping file is vendor-specific and must be preserved exactly

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY):**

  ```
  Scenario: Resource structure correct with lifecycle block
    Tool: Bash
    Preconditions: Task complete
    Steps:
      1. Run: grep -c "awscc_b2bi_transformer" environments/prod/b2bi-avesis-834/main.tf
      2. Assert: count is 1
      3. Run: grep -c "lifecycle" environments/prod/b2bi-avesis-834/main.tf
      4. Assert: count is 1
      5. Run: grep -c "awscc_b2bi_capability" environments/prod/b2bi-avesis-834/main.tf
      6. Assert: count is 1
      7. Run: grep -c "awscc_b2bi_partnership" environments/prod/b2bi-avesis-834/main.tf
      8. Assert: count is 1
    Expected Result: 1 transformer with lifecycle, 1 capability, 1 partnership
    Failure Indicators: Missing lifecycle, wrong resource counts
    Evidence: .sisyphus/evidence/task-4-resource-structure.txt

  Scenario: JSONATA mapping byte-identical
    Tool: Bash
    Preconditions: Mapping copied
    Steps:
      1. Run: diff environments/dev/b2bi-avesis-834/mappings/avesis-834-mapping.jsonata environments/prod/b2bi-avesis-834/mappings/avesis-834-mapping.jsonata
      2. Assert: no diff output
    Expected Result: Mapping file identical to dev
    Failure Indicators: Any diff output
    Evidence: .sisyphus/evidence/task-4-mapping-diff.txt

  Scenario: Prod-specific values correct
    Tool: Bash (grep)
    Preconditions: Files created
    Steps:
      1. Run: grep 'default.*=.*"us-east-1"' environments/prod/b2bi-avesis-834/variables.tf
      2. Assert: region is us-east-1
      3. Run: grep 'default.*=.*"qhs-xfer-prod"' environments/prod/b2bi-avesis-834/variables.tf
      4. Assert: bucket is qhs-xfer-prod
    Expected Result: All prod-specific values correct
    Failure Indicators: Dev values leaked
    Evidence: .sisyphus/evidence/task-4-prod-values.txt
  ```

  **Evidence to Capture:**
  - [ ] task-4-resource-structure.txt
  - [ ] task-4-mapping-diff.txt
  - [ ] task-4-prod-values.txt

  **Commit**: YES (groups with Tasks 3, 5)
  - Message: `feat(b2bi): add prod b2bi-cigna-834, b2bi-avesis-834, b2bi-scripius-834`
  - Files: `environments/prod/b2bi-avesis-834/*`
  - Pre-commit: `terraform fmt -check environments/prod/b2bi-avesis-834/`

- [x] 5. Create `environments/prod/b2bi-scripius-834/` — Prod Scripius 834 Pipeline

  **What to do**:
  - Create directory `environments/prod/b2bi-scripius-834/`
  - Create `main.tf` mirroring `environments/dev/b2bi-scripius-834/main.tf`:
    - 1 `awscc_b2bi_transformer` resource (`scripius_834_transformer`) with `lifecycle { ignore_changes = [tags] }` — ADD lifecycle even if dev is missing it
    - 1 `awscc_b2bi_capability` resource (`scripius_834_capability`)
    - 1 `awscc_b2bi_partnership` resource (`scripius_834_partnership`)
    - 1 `data "terraform_remote_state" "b2bi_shared"` → `b2bi-shared/terraform.tfstate`
  - Create `variables.tf`: `aws_region` (default `"us-east-1"`), `environment` (default `"prod"`), `prefix` (default `"Scripius-834"`), `s3_bucket_name` (default `"qhs-xfer-prod"`), `s3_input_key` (default `"scripius/inbound/834/input/"`), `s3_output_key` (default `"scripius/inbound/834/output/"`)
  - Create `outputs.tf` mirroring dev
  - Create `backend.tf`: `key = "b2bi-scripius-834/terraform.tfstate"`, `dynamodb_table = "terraform-locks-prod"`
  - Create `providers.tf`: AWSCC `~> 1.0` + AWS `~> 6.0`
  - Create `b2bi-scripius-834.tfvars.example`
  - Create `mappings/scripius-834-mapping.jsonata` — BYTE-IDENTICAL copy from `environments/dev/b2bi-scripius-834/mappings/scripius-834-mapping.jsonata` (867 lines)

  **Must NOT do**:
  - Do NOT omit lifecycle block on transformer
  - Do NOT modify JSONATA mapping content
  - Do NOT use dev region/bucket values

  **Recommended Agent Profile**:
  - **Category**: `quick`
    - Reason: Same scaffolding pattern as Tasks 3 and 4
  - **Skills**: []
  - **Skills Evaluated but Omitted**:
    - `playwright`: No browser interaction

  **Parallelization**:
  - **Can Run In Parallel**: YES (with Tasks 2, 3, 4)
  - **Parallel Group**: Wave 2
  - **Blocks**: Task 12
  - **Blocked By**: Task 1

  **References**:

  **Pattern References**:
  - `environments/dev/b2bi-scripius-834/main.tf` — Resource structure. Same 834-vendor pattern. ADD lifecycle block.
  - `environments/dev/b2bi-scripius-834/variables.tf` — Variable definitions. Change prod values.
  - `environments/dev/b2bi-scripius-834/outputs.tf` — Copy verbatim
  - `environments/dev/b2bi-scripius-834/backend.tf` — Backend pattern
  - `environments/dev/b2bi-scripius-834/mappings/scripius-834-mapping.jsonata` (867 lines) — Copy verbatim

  **WHY Each Reference Matters**:
  - Same 834-vendor pattern — only prefix, S3 keys, resource names, and mapping file differ from Cigna/Avesis
  - Scripius mapping is the largest (867 lines) — byte-identical copy is critical

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY):**

  ```
  Scenario: Resource structure correct with lifecycle block
    Tool: Bash
    Preconditions: Task complete
    Steps:
      1. Run: grep -c "awscc_b2bi_transformer" environments/prod/b2bi-scripius-834/main.tf
      2. Assert: count is 1
      3. Run: grep -c "lifecycle" environments/prod/b2bi-scripius-834/main.tf
      4. Assert: count is 1
      5. Run: grep -c "awscc_b2bi_capability" environments/prod/b2bi-scripius-834/main.tf
      6. Assert: count is 1
      7. Run: grep -c "awscc_b2bi_partnership" environments/prod/b2bi-scripius-834/main.tf
      8. Assert: count is 1
    Expected Result: 1 transformer with lifecycle, 1 capability, 1 partnership
    Failure Indicators: Missing lifecycle, wrong resource counts
    Evidence: .sisyphus/evidence/task-5-resource-structure.txt

  Scenario: JSONATA mapping byte-identical
    Tool: Bash
    Preconditions: Mapping copied
    Steps:
      1. Run: diff environments/dev/b2bi-scripius-834/mappings/scripius-834-mapping.jsonata environments/prod/b2bi-scripius-834/mappings/scripius-834-mapping.jsonata
      2. Assert: no diff output
    Expected Result: Mapping file identical to dev
    Failure Indicators: Any diff output
    Evidence: .sisyphus/evidence/task-5-mapping-diff.txt

  Scenario: Prod-specific values correct
    Tool: Bash (grep)
    Preconditions: Files created
    Steps:
      1. Run: grep 'default.*=.*"us-east-1"' environments/prod/b2bi-scripius-834/variables.tf
      2. Assert: region is us-east-1
      3. Run: grep 'default.*=.*"qhs-xfer-prod"' environments/prod/b2bi-scripius-834/variables.tf
      4. Assert: bucket is qhs-xfer-prod
    Expected Result: All prod-specific values correct
    Failure Indicators: Dev values leaked
    Evidence: .sisyphus/evidence/task-5-prod-values.txt
  ```

  **Evidence to Capture:**
  - [ ] task-5-resource-structure.txt
  - [ ] task-5-mapping-diff.txt
  - [ ] task-5-prod-values.txt

  **Commit**: YES (groups with Tasks 3, 4)
  - Message: `feat(b2bi): add prod b2bi-cigna-834, b2bi-avesis-834, b2bi-scripius-834`
  - Files: `environments/prod/b2bi-scripius-834/*`
  - Pre-commit: `terraform fmt -check environments/prod/b2bi-scripius-834/`

- [x] 6. Update Dev Shared Bucket Policy — Add Missing B2BI Vendor Statements

  **What to do**:
  - Edit `environments/dev/shared/main.tf` — specifically the `aws_iam_policy_document.qhs_xfer_public_pdf` resource (bucket policy data source)
  - Currently (lines 241-326): has B2BI statements for Reveleer 837P+837I (lines 242-286) and Cigna 834 (lines 288-326)
  - ADD 3 new `statement` blocks for the MISSING vendors:
    1. **Avesis 834**: Same structure as Cigna 834 statement. Principals: `["b2bi.amazonaws.com"]`. Actions: `["s3:GetObject", "s3:GetObjectAttributes", "s3:PutObject", "s3:DeleteObject", "s3:ListBucket"]`. Resources: `arn:aws:s3:::qhs-xfer` and `arn:aws:s3:::qhs-xfer/avesis/inbound/834/*`. SID: descriptive like `"AllowB2BIAvesis834Access"`. NO condition blocks (dev doesn't use them).
    2. **Scripius 834**: Same pattern. Resources use `scripius/inbound/834/*`. SID: `"AllowB2BIScripius834Access"`.
    3. **Reveleer 834**: Same pattern. Resources use `reveleer/inbound/834/*`. SID: `"AllowB2BIReveleer834Access"`.
  - Follow the EXACT structure of the Cigna 834 statement block (lines 288-326) as the template — same actions, same principal format, only change the S3 prefix and SID.
  - Dev bucket policy does NOT use `condition` blocks on B2BI statements — do NOT add conditions.

  **Must NOT do**:
  - Do NOT modify existing Reveleer 837P/837I or Cigna 834 statements
  - Do NOT add `condition` blocks (dev pattern doesn't use them)
  - Do NOT modify any other resources in dev shared/main.tf
  - Do NOT change the bucket policy data source name or structure

  **Recommended Agent Profile**:
  - **Category**: `quick`
    - Reason: Adding 3 similar statement blocks following an existing pattern — straightforward append
  - **Skills**: []
  - **Skills Evaluated but Omitted**:
    - `playwright`: No browser interaction

  **Parallelization**:
  - **Can Run In Parallel**: YES
  - **Parallel Group**: Wave 1 (with Tasks 1, 7, 8, 9, 10, 11)
  - **Blocks**: None
  - **Blocked By**: None (can start immediately)

  **References**:

  **Pattern References**:
  - `environments/dev/shared/main.tf:288-326` — Cigna 834 B2BI statement — EXACT pattern to replicate for Avesis, Scripius, and Reveleer 834. Shows: statement structure, SID format, principal format, action list, resource ARN format with bucket + prefix.
  - `environments/dev/shared/main.tf:241-286` — Reveleer 837P+837I B2BI statements — shows the multi-prefix pattern. DON'T replicate this pattern (it covers 2 prefixes in the resources list); the 834 vendors each get their own statement.

  **WHY Each Reference Matters**:
  - The Cigna 834 statement (lines 288-326) is the template — follow its exact structure, just swap the prefix path
  - The Reveleer statement (lines 242-286) shows what NOT to do — it uses a different resource listing style (multiple prefixes). The 834 vendor statements each handle one prefix.
  - Dev does NOT use condition blocks — this is a deliberate difference from prod. Do not add conditions.

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY):**

  ```
  Scenario: All 5 B2BI vendor prefixes covered in dev bucket policy
    Tool: Bash (grep)
    Preconditions: Edit complete
    Steps:
      1. Run: grep -c "b2bi.amazonaws.com" environments/dev/shared/main.tf
      2. Assert: count is >= 5 (one principal line per statement, some statements may have 2)
      3. Run: grep "avesis/inbound/834" environments/dev/shared/main.tf
      4. Assert: at least 1 match (Avesis 834 prefix in bucket policy)
      5. Run: grep "scripius/inbound/834" environments/dev/shared/main.tf
      6. Assert: at least 1 match (Scripius 834 prefix)
      7. Run: grep "reveleer/inbound/834" environments/dev/shared/main.tf
      8. Assert: at least 1 match (Reveleer 834 prefix)
      9. Run: grep "cigna/inbound/834" environments/dev/shared/main.tf
      10. Assert: at least 1 match (Cigna 834 — pre-existing, verify not removed)
    Expected Result: All 5 vendor prefixes present in bucket policy
    Failure Indicators: Missing vendor prefix, removed existing statement
    Evidence: .sisyphus/evidence/task-6-bucket-policy-vendors.txt

  Scenario: Existing statements not modified
    Tool: Bash
    Preconditions: Edit complete
    Steps:
      1. Run: grep "AllowB2BIReveleer837" environments/dev/shared/main.tf
      2. Assert: existing Reveleer 837 SID still present
      3. Run: grep "AllowB2BICigna834\|Cigna.*834" environments/dev/shared/main.tf
      4. Assert: existing Cigna 834 SID still present
    Expected Result: Pre-existing statements unchanged
    Failure Indicators: Missing or modified existing SIDs
    Evidence: .sisyphus/evidence/task-6-existing-preserved.txt

  Scenario: No condition blocks added to dev
    Tool: Bash (grep)
    Preconditions: Edit complete
    Steps:
      1. Run: grep -A 30 "AllowB2BIAvesis" environments/dev/shared/main.tf | grep "condition"
      2. Assert: zero matches (no condition blocks)
      3. Run: grep -A 30 "AllowB2BIScripius" environments/dev/shared/main.tf | grep "condition"
      4. Assert: zero matches
      5. Run: grep -A 30 "AllowB2BIReveleer834" environments/dev/shared/main.tf | grep "condition"
      6. Assert: zero matches
    Expected Result: No condition blocks on new B2BI statements
    Failure Indicators: Condition blocks found (wrong — dev doesn't use them)
    Evidence: .sisyphus/evidence/task-6-no-conditions.txt
  ```

  **Evidence to Capture:**
  - [ ] task-6-bucket-policy-vendors.txt
  - [ ] task-6-existing-preserved.txt
  - [ ] task-6-no-conditions.txt

  **Commit**: YES
  - Message: `fix(shared): add missing B2BI vendor bucket policies to dev`
  - Files: `environments/dev/shared/main.tf`
  - Pre-commit: `terraform fmt -check environments/dev/shared/`

- [x] 7. Update Prod Shared Bucket Policy — Add ALL B2BI Vendor Statements

  **What to do**:
  - Edit `environments/prod/shared/main.tf` — specifically the `aws_iam_policy_document.qhs_xfer_prod_public_pdf` resource
  - Currently (lines 221-273): has B2BI statements for ONLY Reveleer 837P with `condition` blocks using `aws:SourceAccount`
  - ADD 5 new `statement` blocks for ALL missing vendors (prod needs COMPLETE coverage):
    1. **Reveleer 837I**: Same structure as existing 837P statement. Resources: `arn:aws:s3:::qhs-xfer-prod/reveleer/inbound/837I/*`. WITH `condition { test = "StringEquals", variable = "aws:SourceAccount", values = [data.aws_caller_identity.current.account_id] }`.
    2. **Reveleer 834**: Resources use `reveleer/inbound/834/*`. WITH condition block.
    3. **Cigna 834**: Resources use `cigna/inbound/834/*`. WITH condition block.
    4. **Avesis 834**: Resources use `avesis/inbound/834/*`. WITH condition block.
    5. **Scripius 834**: Resources use `scripius/inbound/834/*`. WITH condition block.
  - Follow the EXACT structure of the existing Reveleer 837P statement (lines 221-273) as the template — including the `condition` block.
  - Prod bucket policy DOES use `condition` blocks — this is different from dev. Maintain this pattern.
  - If `data.aws_caller_identity.current` is not already defined in prod/shared/main.tf, check — it likely is since the existing 837P statement uses it. If not, add a `data "aws_caller_identity" "current" {}` block.

  **Must NOT do**:
  - Do NOT modify the existing Reveleer 837P statement
  - Do NOT omit `condition` blocks (prod requires them — unlike dev)
  - Do NOT modify any other resources in prod shared/main.tf
  - Do NOT change SQS queues, DLQ configs, or any non-bucket-policy resources

  **Recommended Agent Profile**:
  - **Category**: `unspecified-high`
    - Reason: Prod bucket policy modifications require extra care — condition blocks, correct account identity reference, and ensuring no disruption to existing 1761-line file
  - **Skills**: []
  - **Skills Evaluated but Omitted**:
    - `playwright`: No browser interaction

  **Parallelization**:
  - **Can Run In Parallel**: YES
  - **Parallel Group**: Wave 1 (with Tasks 1, 6, 8, 9, 10, 11)
  - **Blocks**: None
  - **Blocked By**: None (can start immediately)

  **References**:

  **Pattern References**:
  - `environments/prod/shared/main.tf:221-273` — Existing Reveleer 837P B2BI statement WITH condition block — EXACT pattern to replicate for all new vendor statements. Shows: SID format, principal `["b2bi.amazonaws.com"]`, action list, resource ARN format with `qhs-xfer-prod`, condition block with `aws:SourceAccount`.
  - `environments/dev/shared/main.tf:288-326` — Dev's Cigna 834 statement for REFERENCE on what vendor prefixes look like. But do NOT follow dev's no-condition pattern — prod MUST have conditions.

  **API/Type References**:
  - `environments/prod/shared/main.tf` — Search for `data "aws_caller_identity"` to confirm it exists. The condition block references `data.aws_caller_identity.current.account_id`.

  **WHY Each Reference Matters**:
  - The existing prod 837P statement is the authoritative template — it has condition blocks that dev lacks
  - Prod needs ALL 6 vendor prefixes covered (837P existing + 5 new), not just the 3 dev currently has
  - The `aws:SourceAccount` condition prevents cross-account B2BI access — security requirement in prod

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY):**

  ```
  Scenario: All 6 B2BI vendor prefixes covered in prod bucket policy
    Tool: Bash (grep)
    Preconditions: Edit complete
    Steps:
      1. Run: grep "reveleer/inbound/837P\|reveleer/inbound/837I\|reveleer/inbound/834\|cigna/inbound/834\|avesis/inbound/834\|scripius/inbound/834" environments/prod/shared/main.tf | wc -l
      2. Assert: count >= 6 (one line per vendor prefix minimum)
      3. Run: grep "b2bi.amazonaws.com" environments/prod/shared/main.tf | wc -l
      4. Assert: count >= 6 (one principal per statement)
    Expected Result: All 6 vendor prefixes present in prod bucket policy
    Failure Indicators: Missing vendor prefix
    Evidence: .sisyphus/evidence/task-7-bucket-policy-vendors.txt

  Scenario: All new statements have condition blocks
    Tool: Bash (grep)
    Preconditions: Edit complete
    Steps:
      1. Run: grep -c "aws:SourceAccount" environments/prod/shared/main.tf
      2. Assert: count >= 6 (one per B2BI statement — existing 837P + 5 new)
    Expected Result: Every B2BI statement has aws:SourceAccount condition
    Failure Indicators: Missing condition blocks on new statements
    Evidence: .sisyphus/evidence/task-7-condition-blocks.txt

  Scenario: Existing 837P statement unchanged
    Tool: Bash
    Preconditions: Edit complete
    Steps:
      1. Run: grep "reveleer/inbound/837P" environments/prod/shared/main.tf
      2. Assert: line exists (not removed or modified)
    Expected Result: Existing 837P statement preserved
    Failure Indicators: Statement removed or modified
    Evidence: .sisyphus/evidence/task-7-existing-preserved.txt
  ```

  **Evidence to Capture:**
  - [ ] task-7-bucket-policy-vendors.txt
  - [ ] task-7-condition-blocks.txt
  - [ ] task-7-existing-preserved.txt

  **Commit**: YES
  - Message: `feat(shared): add B2BI vendor bucket policies to prod`
  - Files: `environments/prod/shared/main.tf`
  - Pre-commit: `terraform fmt -check environments/prod/shared/`

- [x] 8. Add S3→SQS Event Notifications to Prod Shared

  **What to do**:
  - Edit `environments/prod/shared/main.tf` — add a SINGLE `aws_s3_bucket_notification` resource for the `qhs-xfer-prod` bucket
  - **CRITICAL**: Use ONE `aws_s3_bucket_notification` resource with ALL queue configurations inside it. Multiple `aws_s3_bucket_notification` resources on the same bucket will OVERWRITE each other — only the last one applied survives.
  - If an `aws_s3_bucket_notification` already exists for `qhs-xfer-prod`, ADD the new queue blocks to it. If none exists, create one.
  - Queue routing rules:
    - **Reveleer 834 output** → `QHSCOREAPIJOBRUNNER-PROD` queue: `queue { queue_arn = aws_sqs_queue.coreapi_job_runner.arn, events = ["s3:ObjectCreated:*"], filter_prefix = "reveleer/inbound/834/output/" }`
    - **Cigna 834 output** → `data-pipelines-python-queue-prod`: `queue { queue_arn = aws_sqs_queue.data_pipelines_python.arn, events = ["s3:ObjectCreated:*"], filter_prefix = "cigna/inbound/834/output/" }`
    - **Avesis 834 output** → `data-pipelines-python-queue-prod`: `queue { queue_arn = aws_sqs_queue.data_pipelines_python.arn, events = ["s3:ObjectCreated:*"], filter_prefix = "avesis/inbound/834/output/" }`
    - **Scripius 834 output** → `data-pipelines-python-queue-prod`: `queue { queue_arn = aws_sqs_queue.data_pipelines_python.arn, events = ["s3:ObjectCreated:*"], filter_prefix = "scripius/inbound/834/output/" }`
    - **Reveleer 837P output** → `data-pipelines-python-queue-prod`: `queue { queue_arn = aws_sqs_queue.data_pipelines_python.arn, events = ["s3:ObjectCreated:*"], filter_prefix = "reveleer/inbound/837P/output/" }`
    - **Reveleer 837I output** → `data-pipelines-python-queue-prod`: `queue { queue_arn = aws_sqs_queue.data_pipelines_python.arn, events = ["s3:ObjectCreated:*"], filter_prefix = "reveleer/inbound/837I/output/" }`
  - Also need `aws_sqs_queue_policy` on each queue to allow S3 to send messages. Check if these already exist — if not, add them. The policy must allow `sqs:SendMessage` from `s3.amazonaws.com` with condition on the bucket ARN.
  - Notifications trigger on the `/output/` prefix (where B2BI writes transformed files), NOT on `/input/`.

  **Must NOT do**:
  - Do NOT create multiple `aws_s3_bucket_notification` resources for the same bucket
  - Do NOT modify existing SQS queue names, DLQ configs, or redrive policies
  - Do NOT route Reveleer 834 to data-pipelines-python queue — it goes to QHSCOREAPIJOBRUNNER-PROD
  - Do NOT add notifications for `/input/` or `/failed/` prefixes — only `/output/`

  **Recommended Agent Profile**:
  - **Category**: `unspecified-high`
    - Reason: S3 notification configuration with multiple queues requires careful routing logic and SQS policy setup. Single-resource-per-bucket constraint is critical to get right.
  - **Skills**: []
  - **Skills Evaluated but Omitted**:
    - `playwright`: No browser interaction

  **Parallelization**:
  - **Can Run In Parallel**: YES
  - **Parallel Group**: Wave 1 (with Tasks 1, 6, 7, 9, 10, 11)
  - **Blocks**: None
  - **Blocked By**: None (can start immediately)

  **References**:

  **Pattern References**:
  - `environments/prod/shared/main.tf:765` — `aws_sqs_queue.coreapi_job_runner` (queue name `QHSCOREAPIJOBRUNNER-PROD`) — target for Reveleer 834 notifications
  - `environments/prod/shared/main.tf:838` — `aws_sqs_queue.data_pipelines_python` (queue name `data-pipelines-python-queue-prod`) — target for all other vendor notifications
  - `environments/prod/shared/main.tf:110` — `aws_s3_bucket.qhs_xfer_prod` — the bucket to attach notifications to

  **External References**:
  - Terraform `aws_s3_bucket_notification`: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_notification
  - Terraform `aws_sqs_queue_policy`: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/sqs_queue_policy

  **WHY Each Reference Matters**:
  - Must reference the exact Terraform resource names (`coreapi_job_runner`, `data_pipelines_python`) to get ARNs for the notification config
  - The bucket resource name (`qhs_xfer_prod`) is needed for the `aws_s3_bucket_notification.bucket` argument
  - Single-notification-resource guardrail prevents the common Terraform pitfall of overwriting notifications

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY):**

  ```
  Scenario: Single notification resource with all queue configs
    Tool: Bash (grep)
    Preconditions: Edit complete
    Steps:
      1. Run: grep -c 'aws_s3_bucket_notification' environments/prod/shared/main.tf
      2. Assert: count is exactly 1 (single resource declaration + potential references)
      3. Run: grep -c 'filter_prefix' environments/prod/shared/main.tf
      4. Assert: count is 6 (one per vendor output prefix)
      5. Run: grep 'filter_prefix.*reveleer/inbound/834/output' environments/prod/shared/main.tf
      6. Assert: match found (Reveleer 834 notification exists)
    Expected Result: Single aws_s3_bucket_notification with 6 queue blocks
    Failure Indicators: Multiple notification resources, missing filter prefixes
    Evidence: .sisyphus/evidence/task-8-notification-structure.txt

  Scenario: Reveleer 834 routes to core-api queue
    Tool: Bash (grep)
    Preconditions: Edit complete
    Steps:
      1. Run: grep -B5 -A5 'reveleer/inbound/834/output' environments/prod/shared/main.tf | grep 'coreapi_job_runner'
      2. Assert: match found — Reveleer 834 notification references coreapi queue
      3. Run: grep -B5 -A5 'cigna/inbound/834/output' environments/prod/shared/main.tf | grep 'data_pipelines_python'
      4. Assert: match found — Cigna 834 routes to data-pipelines-python queue
    Expected Result: Reveleer 834 → coreapi, all others → data-pipelines-python
    Failure Indicators: Wrong queue routing
    Evidence: .sisyphus/evidence/task-8-queue-routing.txt

  Scenario: SQS queue policies allow S3 notifications
    Tool: Bash (grep)
    Preconditions: Edit complete
    Steps:
      1. Run: grep -c 'sqs:SendMessage' environments/prod/shared/main.tf
      2. Assert: count >= 2 (policies for both queues)
      3. Run: grep 's3.amazonaws.com' environments/prod/shared/main.tf
      4. Assert: matches found in SQS policy context
    Expected Result: SQS policies allow S3 to send messages
    Failure Indicators: Missing SQS policies — notifications would fail at runtime
    Evidence: .sisyphus/evidence/task-8-sqs-policies.txt
  ```

  **Evidence to Capture:**
  - [ ] task-8-notification-structure.txt
  - [ ] task-8-queue-routing.txt
  - [ ] task-8-sqs-policies.txt

  **Commit**: YES
  - Message: `feat(shared): add S3 event notifications to prod`
  - Files: `environments/prod/shared/main.tf`
  - Pre-commit: `terraform fmt -check environments/prod/shared/`

- [x] 9. Update Dev→QA S3 Replication Rules for New Vendors

  **What to do**:
  - Edit `environments/dev/shared/main.tf` — specifically the `aws_s3_bucket_replication_configuration` resource and the associated IAM policy
  - Currently: replication covers only Reveleer 837P+837I output/failed prefixes (4 rules, priorities 0-3)
  - ADD new replication rules for ALL 834 vendor output/failed prefixes (dev→QA direction = output/failed):
    1. **Cigna 834 output**: `rule { id = "cigna-834-output", priority = 4, status = "Enabled", filter { prefix = "cigna/inbound/834/output/" }, destination { bucket = "arn:aws:s3:::qhs-xfer-qa", ... } }`
    2. **Cigna 834 failed**: `rule { id = "cigna-834-failed", priority = 5, filter { prefix = "cigna/inbound/834/failed/" }, ... }`
    3. **Avesis 834 output**: `rule { priority = 6, filter { prefix = "avesis/inbound/834/output/" }, ... }`
    4. **Avesis 834 failed**: `rule { priority = 7, filter { prefix = "avesis/inbound/834/failed/" }, ... }`
    5. **Scripius 834 output**: `rule { priority = 8, filter { prefix = "scripius/inbound/834/output/" }, ... }`
    6. **Scripius 834 failed**: `rule { priority = 9, filter { prefix = "scripius/inbound/834/failed/" }, ... }`
    7. **Reveleer 834 output**: `rule { priority = 10, filter { prefix = "reveleer/inbound/834/output/" }, ... }`
    8. **Reveleer 834 failed**: `rule { priority = 11, filter { prefix = "reveleer/inbound/834/failed/" }, ... }`
  - Each new rule must follow the EXACT structure of existing replication rules (priorities 0-3). Check the existing rules for: `status`, `delete_marker_replication`, `destination` block (bucket ARN, storage_class if any).
  - Update the IAM replication policy to include the new S3 prefixes — the policy must allow `s3:GetObjectVersion`, `s3:GetObjectVersionForReplication`, `s3:ReplicateObject`, etc. for the new prefixes.
  - Destination bucket: `arn:aws:s3:::qhs-xfer-qa` (existing — don't change)
  - Start priorities at 4 (after existing 0-3)

  **Must NOT do**:
  - Do NOT modify existing replication rules (priorities 0-3)
  - Do NOT change the destination bucket
  - Do NOT add replication for `/input/` prefixes (those go QA→dev, handled in Task 10)
  - Do NOT modify the replication IAM role — only update the policy

  **Recommended Agent Profile**:
  - **Category**: `unspecified-high`
    - Reason: Replication rules require exact structure matching, correct priority numbering, and IAM policy updates. 8 new rules in a 1205-line file.
  - **Skills**: []
  - **Skills Evaluated but Omitted**:
    - `playwright`: No browser interaction

  **Parallelization**:
  - **Can Run In Parallel**: YES
  - **Parallel Group**: Wave 1 (with Tasks 1, 6, 7, 8, 10, 11)
  - **Blocks**: None
  - **Blocked By**: None (can start immediately)

  **References**:

  **Pattern References**:
  - `environments/dev/shared/main.tf:335-484` — Existing replication configuration. Shows: IAM role, replication policy with S3 prefix permissions, 4 replication rules (priorities 0-3) for Reveleer 837P+837I output/failed. Each rule has: `id`, `priority`, `status = "Enabled"`, `filter { prefix = "..." }`, `destination { bucket = "arn:aws:s3:::qhs-xfer-qa" }`, `delete_marker_replication { status = "Enabled" }`.
  - `environments/dev/shared/main.tf:335-380` (approx) — IAM replication policy document. Shows which S3 actions and resource ARNs are permitted for replication. New prefixes must be added here too.

  **WHY Each Reference Matters**:
  - The existing 4 replication rules are the exact template — copy the structure, change only the prefix and priority number
  - The IAM policy must be updated in parallel or replication will fail silently (no permissions for new prefixes)
  - Priority numbers must be unique and sequential — start at 4 after existing 0-3

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY):**

  ```
  Scenario: All 834 vendor output/failed replication rules exist
    Tool: Bash (grep)
    Preconditions: Edit complete
    Steps:
      1. Run: grep -c "priority" environments/dev/shared/main.tf | head -1 (in replication context)
      2. Better: grep "cigna/inbound/834/output\|cigna/inbound/834/failed\|avesis/inbound/834/output\|avesis/inbound/834/failed\|scripius/inbound/834/output\|scripius/inbound/834/failed\|reveleer/inbound/834/output\|reveleer/inbound/834/failed" environments/dev/shared/main.tf | wc -l
      3. Assert: count is 8 (output + failed for each of 4 vendors)
    Expected Result: 8 new replication rule prefixes present
    Failure Indicators: Missing vendor prefixes, wrong prefix paths
    Evidence: .sisyphus/evidence/task-9-replication-rules.txt

  Scenario: Existing replication rules unchanged
    Tool: Bash (grep)
    Preconditions: Edit complete
    Steps:
      1. Run: grep "reveleer/inbound/837P/output\|reveleer/inbound/837P/failed\|reveleer/inbound/837I/output\|reveleer/inbound/837I/failed" environments/dev/shared/main.tf | wc -l
      2. Assert: count is 4 (existing rules preserved)
    Expected Result: Pre-existing Reveleer 837 rules unchanged
    Failure Indicators: Missing or modified existing rules
    Evidence: .sisyphus/evidence/task-9-existing-preserved.txt

  Scenario: IAM policy covers new prefixes
    Tool: Bash (grep)
    Preconditions: Edit complete
    Steps:
      1. Run: grep "avesis/inbound/834" environments/dev/shared/main.tf | grep -v "^#" | wc -l
      2. Assert: count >= 2 (at least in replication rule + IAM policy)
      3. Run: grep "scripius/inbound/834" environments/dev/shared/main.tf | grep -v "^#" | wc -l
      4. Assert: count >= 2
    Expected Result: IAM policy includes new vendor prefixes for replication permissions
    Failure Indicators: Prefixes only in rules but not in IAM policy
    Evidence: .sisyphus/evidence/task-9-iam-policy.txt
  ```

  **Evidence to Capture:**
  - [ ] task-9-replication-rules.txt
  - [ ] task-9-existing-preserved.txt
  - [ ] task-9-iam-policy.txt

  **Commit**: YES (groups with Task 10)
  - Message: `feat(shared): update S3 replication rules for new B2BI vendors`
  - Files: `environments/dev/shared/main.tf`
  - Pre-commit: `terraform fmt -check environments/dev/shared/`

- [x] 10. Update QA-to-Dev S3 Replication Rules for New Vendors

  **What to do**:
  - Edit `environments/qa/shared/main.tf` — the `aws_s3_bucket_replication_configuration` resource and associated IAM policy
  - QA-to-dev replication is the REVERSE direction of dev-to-QA: QA replicates **input** prefixes to dev (so data uploaded to QA input folders gets replicated to dev for processing)
  - Currently: covers only Reveleer 837P+837I input prefixes
  - ADD new replication rules for ALL 834 vendor **input** prefixes (QA-to-dev = input):
    1. **Cigna 834 input**: `filter { prefix = "cigna/inbound/834/input/" }`, destination `arn:aws:s3:::qhs-xfer`
    2. **Avesis 834 input**: `filter { prefix = "avesis/inbound/834/input/" }`
    3. **Scripius 834 input**: `filter { prefix = "scripius/inbound/834/input/" }`
    4. **Reveleer 834 input**: `filter { prefix = "reveleer/inbound/834/input/" }`
  - Follow the EXACT structure of existing QA replication rules. Match: `status`, `delete_marker_replication`, `destination` block structure.
  - Update the IAM replication policy to include new S3 prefixes
  - Destination bucket: `arn:aws:s3:::qhs-xfer` (dev bucket — existing pattern)
  - Assign sequential priorities after existing rules

  **Must NOT do**:
  - Do NOT modify existing replication rules
  - Do NOT add replication for output/failed prefixes (those go dev-to-QA, handled in Task 9)
  - Do NOT change the destination bucket
  - Do NOT modify the replication IAM role

  **Recommended Agent Profile**:
  - **Category**: `unspecified-high`
    - Reason: Same complexity as Task 9 but reverse direction. Must handle QA-specific file (873 lines) with correct prefix direction.
  - **Skills**: []
  - **Skills Evaluated but Omitted**:
    - `playwright`: No browser interaction

  **Parallelization**:
  - **Can Run In Parallel**: YES
  - **Parallel Group**: Wave 1 (with Tasks 1, 6, 7, 8, 9, 11)
  - **Blocks**: None
  - **Blocked By**: None (can start immediately)

  **References**:

  **Pattern References**:
  - `environments/qa/shared/main.tf` — Existing QA-to-dev replication rules for Reveleer 837P+837I input prefixes. Shows: rule structure, priority numbering, destination bucket `arn:aws:s3:::qhs-xfer`, IAM policy for replication permissions. Search for `aws_s3_bucket_replication_configuration` to find the exact location.
  - `environments/dev/shared/main.tf:335-484` — Dev-to-QA replication for cross-reference. Shows the reverse direction pattern. Do NOT copy this — it uses output/failed prefixes. QA uses input prefixes.

  **WHY Each Reference Matters**:
  - QA replication rules are the template — same structure, just add new vendor input prefixes
  - Dev replication is for REFERENCE only — confirms the bidirectional pattern (dev does output/failed, QA does input)
  - The IAM policy in QA must be updated with the same new prefixes

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY):**

  ```
  Scenario: All 834 vendor input replication rules exist
    Tool: Bash (grep)
    Preconditions: Edit complete
    Steps:
      1. Run: grep "cigna/inbound/834/input\|avesis/inbound/834/input\|scripius/inbound/834/input\|reveleer/inbound/834/input" environments/qa/shared/main.tf | wc -l
      2. Assert: count is 4 (one input rule per vendor)
    Expected Result: 4 new replication rules for vendor input prefixes
    Failure Indicators: Missing vendor input prefixes
    Evidence: .sisyphus/evidence/task-10-replication-rules.txt

  Scenario: Direction is correct (input only, not output/failed)
    Tool: Bash (grep)
    Preconditions: Edit complete
    Steps:
      1. Run: grep "834/output\|834/failed" environments/qa/shared/main.tf
      2. Assert: zero matches in replication context (QA does not replicate output/failed — that is dev's job)
    Expected Result: No output/failed prefixes in QA replication rules
    Failure Indicators: Output or failed prefixes found in QA replication
    Evidence: .sisyphus/evidence/task-10-direction-check.txt

  Scenario: Existing replication rules unchanged
    Tool: Bash (grep)
    Preconditions: Edit complete
    Steps:
      1. Run: grep "reveleer/inbound/837P/input\|reveleer/inbound/837I/input" environments/qa/shared/main.tf | wc -l
      2. Assert: count >= 2 (existing rules preserved)
    Expected Result: Pre-existing Reveleer 837 input rules unchanged
    Failure Indicators: Missing or modified existing rules
    Evidence: .sisyphus/evidence/task-10-existing-preserved.txt
  ```

  **Evidence to Capture:**
  - [ ] task-10-replication-rules.txt
  - [ ] task-10-direction-check.txt
  - [ ] task-10-existing-preserved.txt

  **Commit**: YES (groups with Task 9)
  - Message: `feat(shared): update S3 replication rules for new B2BI vendors`
  - Files: `environments/qa/shared/main.tf`
  - Pre-commit: `terraform fmt -check environments/qa/shared/`

- [x] 11. Add S3-to-SQS Event Notifications to QA Shared

  **What to do**:
  - Edit `environments/qa/shared/main.tf` — add a SINGLE `aws_s3_bucket_notification` resource for the `qhs-xfer-qa` bucket
  - **CRITICAL**: Same single-resource-per-bucket rule as Task 8. ONE `aws_s3_bucket_notification` with ALL queue configs inside.
  - Queue routing rules (mirror prod routing logic):
    - **Reveleer 834 output** goes to `QHSCOREAPIJOBRUNNER-QA` queue: `queue { queue_arn = aws_sqs_queue.coreapi_job_runner.arn, events = ["s3:ObjectCreated:*"], filter_prefix = "reveleer/inbound/834/output/" }`
    - **Cigna 834 output** goes to `data-pipelines-python-queue-qa`: `queue { queue_arn = aws_sqs_queue.data_pipelines_python.arn, events = ["s3:ObjectCreated:*"], filter_prefix = "cigna/inbound/834/output/" }`
    - **Avesis 834 output** goes to `data-pipelines-python-queue-qa`: same pattern, `filter_prefix = "avesis/inbound/834/output/"`
    - **Scripius 834 output** goes to `data-pipelines-python-queue-qa`: same pattern, `filter_prefix = "scripius/inbound/834/output/"`
    - **Reveleer 837P output** goes to `data-pipelines-python-queue-qa`: `filter_prefix = "reveleer/inbound/837P/output/"`
    - **Reveleer 837I output** goes to `data-pipelines-python-queue-qa`: `filter_prefix = "reveleer/inbound/837I/output/"`
  - Also need `aws_sqs_queue_policy` on each queue allowing S3 to send messages (same as Task 8 pattern).
  - Verify QA SQS queue Terraform resource names: look for `aws_sqs_queue.coreapi_job_runner` and `aws_sqs_queue.data_pipelines_python` in QA shared.

  **Must NOT do**:
  - Do NOT create multiple `aws_s3_bucket_notification` resources for the same bucket
  - Do NOT modify SQS queue names, DLQ configs, or redrive policies
  - Do NOT route Reveleer 834 to data-pipelines-python queue — it goes to QHSCOREAPIJOBRUNNER-QA
  - Do NOT add notifications for input or failed prefixes — only output

  **Recommended Agent Profile**:
  - **Category**: `unspecified-high`
    - Reason: Same complexity as Task 8 — S3 notification + SQS policy for QA environment
  - **Skills**: []
  - **Skills Evaluated but Omitted**:
    - `playwright`: No browser interaction

  **Parallelization**:
  - **Can Run In Parallel**: YES
  - **Parallel Group**: Wave 1 (with Tasks 1, 6, 7, 8, 9, 10)
  - **Blocks**: None
  - **Blocked By**: None (can start immediately)

  **References**:

  **Pattern References**:
  - `environments/qa/shared/main.tf` — Search for `aws_sqs_queue` to find QA queue resource names. Expected: `coreapi_job_runner` (name `QHSCOREAPIJOBRUNNER-QA`) and `data_pipelines_python` (name `data-pipelines-python-queue-qa`). Also find the S3 bucket resource name for `qhs-xfer-qa`.
  - Task 8 output (environments/prod/shared/main.tf notification) — Reference for the EXACT same notification + SQS policy pattern. QA mirrors prod routing logic with QA queue names.

  **WHY Each Reference Matters**:
  - QA queue resource names are needed for ARN references in the notification config
  - Task 8 establishes the pattern — QA follows the same routing logic (Reveleer 834 goes to coreapi, everything else goes to data-pipelines-python)

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY):**

  ```
  Scenario: Single notification resource with all queue configs
    Tool: Bash (grep)
    Preconditions: Edit complete
    Steps:
      1. Run: grep -c 'aws_s3_bucket_notification' environments/qa/shared/main.tf
      2. Assert: count is 1 (single resource)
      3. Run: grep -c 'filter_prefix' environments/qa/shared/main.tf
      4. Assert: count is 6 (one per vendor output prefix)
    Expected Result: Single aws_s3_bucket_notification with 6 queue blocks
    Failure Indicators: Multiple notification resources, missing prefixes
    Evidence: .sisyphus/evidence/task-11-notification-structure.txt

  Scenario: Reveleer 834 routes to coreapi queue in QA
    Tool: Bash (grep)
    Preconditions: Edit complete
    Steps:
      1. Run: grep -B5 -A5 'reveleer/inbound/834/output' environments/qa/shared/main.tf | grep 'coreapi_job_runner'
      2. Assert: match found
    Expected Result: Reveleer 834 goes to coreapi queue in QA
    Failure Indicators: Reveleer 834 routing to wrong queue
    Evidence: .sisyphus/evidence/task-11-queue-routing.txt

  Scenario: SQS policies allow S3 notifications
    Tool: Bash (grep)
    Preconditions: Edit complete
    Steps:
      1. Run: grep -c 'sqs:SendMessage' environments/qa/shared/main.tf
      2. Assert: count >= 2 (policies for both queues)
    Expected Result: SQS policies present
    Failure Indicators: Missing policies
    Evidence: .sisyphus/evidence/task-11-sqs-policies.txt
  ```

  **Evidence to Capture:**
  - [ ] task-11-notification-structure.txt
  - [ ] task-11-queue-routing.txt
  - [ ] task-11-sqs-policies.txt

  **Commit**: YES
  - Message: `feat(shared): add S3 event notifications to QA`
  - Files: `environments/qa/shared/main.tf`
  - Pre-commit: `terraform fmt -check environments/qa/shared/`

- [x] 12. Add Trading Partner ID Environment Variables to All 3 dpp.tfvars

  **What to do**:
  - Edit `environments/dev/data-pipelines-python/dpp.tfvars` — add trading partner ID entries to the `extra_environment` list (currently lines 48-59)
  - Edit `environments/qa/data-pipelines-python/dpp.tfvars` — add trading partner ID entries to the `extra_environment` list (currently lines 116-119)
  - Edit `environments/prod/data-pipelines-python/dpp.tfvars` — add trading partner ID entries to the `extra_environment` list (currently lines 102-161)
  - For EACH file, append these entries to the `extra_environment` list:
    ```
    { name = "B2BI_REVELEER_TRADING_PARTNER_ID", value = "TBD-after-apply" },
    { name = "B2BI_CIGNA_TRADING_PARTNER_ID", value = "TBD-after-apply" },
    { name = "B2BI_AVESIS_TRADING_PARTNER_ID", value = "TBD-after-apply" },
    { name = "B2BI_SCRIPIUS_TRADING_PARTNER_ID", value = "TBD-after-apply" },
    ```
  - `extra_environment` is typed as `list(object({ name = string, value = string }))` — follow the existing entry format exactly (spacing, quotes, comma placement)
  - The values are `"TBD-after-apply"` because actual partnership IDs are only known after `terraform apply` creates the B2BI partnership resources. After apply, these should be updated with real IDs from the partnership outputs.

  **Must NOT do**:
  - Do NOT modify any existing `extra_environment` entries
  - Do NOT add entries outside the `extra_environment` list
  - Do NOT use actual IDs (they don't exist yet) — use placeholders
  - Do NOT change the list format or add non-conforming entries

  **Recommended Agent Profile**:
  - **Category**: `quick`
    - Reason: Simple append to 3 tfvars files — known format, known values
  - **Skills**: []
  - **Skills Evaluated but Omitted**:
    - `playwright`: No browser interaction

  **Parallelization**:
  - **Can Run In Parallel**: NO (depends on Wave 2 completion)
  - **Parallel Group**: Wave 3 (solo — after Tasks 2-5 complete)
  - **Blocks**: F1-F4 (final verification)
  - **Blocked By**: Tasks 2, 3, 4, 5 (trading partner IDs reference B2BI partnership outputs)

  **References**:

  **Pattern References**:
  - `environments/dev/data-pipelines-python/dpp.tfvars:48-59` — Existing `extra_environment` list in dev. Shows: entry format `{ name = "KEY", value = "val" }`, comma placement, indentation. Append new entries before the closing `]`.
  - `environments/qa/data-pipelines-python/dpp.tfvars:116-119` — QA's `extra_environment` list. Smaller but same format.
  - `environments/prod/data-pipelines-python/dpp.tfvars:102-161` — Prod's `extra_environment` list. Largest — append carefully.

  **WHY Each Reference Matters**:
  - Each file has a slightly different `extra_environment` list length — must find the correct insertion point (before the closing `]`)
  - Format consistency is critical — mismatched quotes, missing commas, or wrong indentation will cause Terraform parse errors
  - The `TBD-after-apply` value is intentional — real IDs come from `awscc_b2bi_partnership` resource outputs after `terraform apply`

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY):**

  ```
  Scenario: Trading partner ID env vars present in all 3 files
    Tool: Bash (grep)
    Preconditions: All 3 files edited
    Steps:
      1. Run: grep -c "TRADING_PARTNER_ID" environments/dev/data-pipelines-python/dpp.tfvars
      2. Assert: count is 4 (Reveleer, Cigna, Avesis, Scripius)
      3. Run: grep -c "TRADING_PARTNER_ID" environments/qa/data-pipelines-python/dpp.tfvars
      4. Assert: count is 4
      5. Run: grep -c "TRADING_PARTNER_ID" environments/prod/data-pipelines-python/dpp.tfvars
      6. Assert: count is 4
    Expected Result: 4 trading partner ID entries in each of the 3 files (12 total)
    Failure Indicators: Missing entries in any file, wrong count
    Evidence: .sisyphus/evidence/task-12-trading-partner-ids.txt

  Scenario: Placeholder values correct
    Tool: Bash (grep)
    Preconditions: Files edited
    Steps:
      1. Run: grep "TRADING_PARTNER_ID.*TBD-after-apply" environments/dev/data-pipelines-python/dpp.tfvars | wc -l
      2. Assert: count is 4
      3. Run: grep "TRADING_PARTNER_ID.*TBD-after-apply" environments/prod/data-pipelines-python/dpp.tfvars | wc -l
      4. Assert: count is 4
    Expected Result: All entries use TBD-after-apply placeholder
    Failure Indicators: Wrong or missing placeholder values
    Evidence: .sisyphus/evidence/task-12-placeholder-values.txt

  Scenario: Existing entries not modified
    Tool: Bash
    Preconditions: Files edited
    Steps:
      1. Run: grep -c "name.*=.*value.*=" environments/dev/data-pipelines-python/dpp.tfvars
      2. Assert: count > 4 (existing entries + 4 new ones)
      3. Run: grep -c "name.*=.*value.*=" environments/prod/data-pipelines-python/dpp.tfvars
      4. Assert: count > 4 (existing entries + 4 new ones)
    Expected Result: Pre-existing entries preserved, new entries appended
    Failure Indicators: Fewer entries than expected (existing entries deleted)
    Evidence: .sisyphus/evidence/task-12-existing-preserved.txt
  ```

  **Evidence to Capture:**
  - [ ] task-12-trading-partner-ids.txt
  - [ ] task-12-placeholder-values.txt
  - [ ] task-12-existing-preserved.txt

  **Commit**: YES
  - Message: `feat(dpp): add B2BI trading partner ID env vars`
  - Files: `environments/dev/data-pipelines-python/dpp.tfvars`, `environments/qa/data-pipelines-python/dpp.tfvars`, `environments/prod/data-pipelines-python/dpp.tfvars`
  - Pre-commit: N/A (tfvars don't need fmt check)

---

## Final Verification Wave (MANDATORY — after ALL implementation tasks)

> 4 review agents run in PARALLEL. ALL must APPROVE. Rejection → fix → re-run.

- [x] F1. **Plan Compliance Audit** — `oracle`
  Read `.sisyphus/plans/b2bi-prod-qa-deploy.md` end-to-end. For each "Must Have": verify implementation exists (read files, check resource blocks). For each "Must NOT Have": search codebase for forbidden patterns — reject with file:line if found. Check evidence files exist in `.sisyphus/evidence/`. Compare deliverables against plan.
  Output: `Must Have [N/N] | Must NOT Have [N/N] | Tasks [N/N] | VERDICT: APPROVE/REJECT`

- [x] F2. **Code Quality Review — Terraform Validation** — `unspecified-high`
  For every new/modified Terraform file: run `terraform fmt -check` (in each component dir). Run `terraform validate` (after `terraform init`). Check for: hardcoded values that should be variables, missing `lifecycle` blocks on transformers, inconsistent naming patterns, missing tags. Compare prod providers.tf against dev providers.tf for version consistency.
  Output: `Format [PASS/FAIL] | Validate [N pass/N fail] | Issues [N clean/N issues] | VERDICT`

- [x] F3. **Cross-Reference QA — Prod Mirrors Dev** — `unspecified-high`
  For each prod B2BI component: diff resource structure against dev counterpart. Verify: same resource types, same variable names, same output names, same lifecycle blocks. Verify only environment-specific values differ (region, bucket name, state backend). Check JSONATA mapping files are identical copies. Verify bucket policy statements cover all required vendor prefixes.
  Output: `Components [N/N match] | Mappings [N/N identical] | Policies [N/N complete] | VERDICT`

- [x] F4. **Scope Fidelity Check** — `deep`
  For each task: read "What to do", read actual file changes. Verify 1:1 — everything in spec was built (no missing), nothing beyond spec was built (no creep). Check "Must NOT do" compliance. Detect if any existing dev B2BI resources were modified (forbidden). Flag unaccounted file changes.
  Output: `Tasks [N/N compliant] | Creep [CLEAN/N issues] | Unaccounted [CLEAN/N files] | VERDICT`

---

## Commit Strategy

| Group | Message | Files | Pre-commit |
|-------|---------|-------|------------|
| Tasks 1 | `feat(b2bi): add prod b2bi-shared component` | `environments/prod/b2bi-shared/*` | `terraform fmt -check` |
| Task 2 | `feat(b2bi): rewrite prod b2bi-reveleer to native AWSCC` | `environments/prod/b2bi-reveleer/*` | `terraform fmt -check` |
| Tasks 3-5 | `feat(b2bi): add prod b2bi-cigna-834, b2bi-avesis-834, b2bi-scripius-834` | `environments/prod/b2bi-{cigna,avesis,scripius}-834/*` | `terraform fmt -check` |
| Task 6 | `fix(shared): add missing B2BI vendor bucket policies to dev` | `environments/dev/shared/main.tf` | `terraform fmt -check` |
| Task 7 | `feat(shared): add B2BI vendor bucket policies to prod` | `environments/prod/shared/main.tf` | `terraform fmt -check` |
| Task 8 | `feat(shared): add S3 event notifications to prod` | `environments/prod/shared/main.tf` | `terraform fmt -check` |
| Tasks 9-10 | `feat(shared): update S3 replication rules for new B2BI vendors` | `environments/{dev,qa}/shared/main.tf` | `terraform fmt -check` |
| Task 11 | `feat(shared): add S3 event notifications to QA` | `environments/qa/shared/main.tf` | `terraform fmt -check` |
| Task 12 | `feat(dpp): add B2BI trading partner ID env vars` | `environments/{dev,qa,prod}/data-pipelines-python/dpp.tfvars` | N/A |

---

## Success Criteria

### Verification Commands
```bash
# Verify all prod B2BI directories exist
ls environments/prod/b2bi-shared/ environments/prod/b2bi-reveleer/ environments/prod/b2bi-cigna-834/ environments/prod/b2bi-avesis-834/ environments/prod/b2bi-scripius-834/

# Verify JSONATA mappings copied
ls environments/prod/b2bi-reveleer/mappings/ environments/prod/b2bi-cigna-834/mappings/ environments/prod/b2bi-avesis-834/mappings/ environments/prod/b2bi-scripius-834/mappings/

# Verify bucket policy contains all vendors (dev)
grep -c "b2bi.amazonaws.com" environments/dev/shared/main.tf  # Expected: 8+ (4 statements × 2 principal lines)

# Verify bucket policy contains all vendors (prod)
grep -c "b2bi.amazonaws.com" environments/prod/shared/main.tf  # Expected: 8+

# Verify trading partner IDs in dpp.tfvars
grep "TRADING_PARTNER_ID" environments/dev/data-pipelines-python/dpp.tfvars environments/qa/data-pipelines-python/dpp.tfvars environments/prod/data-pipelines-python/dpp.tfvars
```

### Final Checklist
- [x] All "Must Have" items verified present
- [x] All "Must NOT Have" items verified absent
- [x] All 5 prod B2BI directories mirror dev structure
- [x] JSONATA mappings are byte-identical copies from dev
- [x] All lifecycle blocks present on transformers
- [x] S3 notifications use single authoritative resource per bucket
- [x] Reveleer 834 routes to core-api queue in all envs
