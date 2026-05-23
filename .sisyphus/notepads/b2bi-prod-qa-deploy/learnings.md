# B2BI Prod & QA Deploy - Learnings

## Key Conventions
- Prod region: `us-east-1` (NOT `us-east-2` which is dev)
- Prod bucket: `qhs-xfer-prod` (NOT `qhs-xfer`)
- Prod DynamoDB locks: `terraform-locks-prod`
- State bucket (all envs): `terraform-state-bucket-dev1925`

## B2BI Patterns
- ALL transformers need `lifecycle { ignore_changes = [tags] }` - AWSCC provider bug
- Dev bucket policy: NO condition blocks
- Prod bucket policy: MUST have `condition { aws:SourceAccount }` blocks
- Reveleer 834 → routes to QHSCOREAPIJOBRUNNER queue (not data-pipelines-python)
- All other vendors → data-pipelines-python queue

## S3 Notifications
- ONE `aws_s3_bucket_notification` per bucket - multiple will overwrite
- Notifications on `/output/` prefix only (not input/failed)

## Replication Direction
- Dev→QA: replicates output/failed prefixes
- QA→Dev: replicates input prefixes

## Trading Partner IDs
- Use `"TBD-after-apply"` placeholder - real IDs come from `terraform apply`

## Dev B2BI Bucket Policy Updates (2026-03-17)
- Added 6 new statement blocks (3 vendors × 2 statements each)
- Vendors: Avesis 834, Scripius 834, Reveleer 834
- Each vendor has: 1 read input statement + 1 write output/failed statement
- SID naming: `AllowB2BI{Vendor}{Type}` pattern (e.g., `AllowB2BIAvesis834ReadInput`)
- No condition blocks in dev (follows existing dev pattern)
- Verified: terraform fmt -check passes

## Prod B2BI Shared Profile (2026-03-17)
- Created `environments/prod/b2bi-shared/` directory structure
- Copied dev structure with prod-specific values
- Prod defaults: `aws_region = "us-east-1"`, `environment = "prod"`
- Backend: partial config with `key = "b2bi-shared/terraform.tfstate"`, `dynamodb_table = "terraform-locks-prod"`
- Verified: `terraform fmt -check` passes

---


## QA→Dev S3 Replication 834 Rules (2026-03-17)
- Added 4 new replication rules to `environments/qa/shared/main.tf` (priorities 2–5)
  - cigna/inbound/834/input/ (priority 2)
  - avesis/inbound/834/input/ (priority 3)
  - scripius/inbound/834/input/ (priority 4)
  - reveleer/inbound/834/input/ (priority 5)
- Existing rules (837P priority 0, 837I priority 1) preserved unchanged
- IAM policy `AllowSourceObjectReplication` and `AllowDestinationBucketWrite` both updated with 4 new prefixes (source ARN and dest ARN)
- `delete_marker_replication { status = "Disabled" }` pattern matches existing rules
- QA evidence: 12 matches for 834 input prefixes (3 occurrences per vendor across rule id/filter/dest+IAM×2)
- Verified: `terraform fmt -check` passes, no output/failed prefixes added

## Prod Shared Bucket Policy - 5 New B2BI Vendor Statements (2026-03-17)
- Added 10 new statement blocks (5 vendors × 2 statements each) to `environments/prod/shared/main.tf`
- Vendors added: Reveleer 837I, Reveleer 834, Cigna 834, Avesis 834, Scripius 834
- Each vendor has: 1 read input statement + 1 write output/failed statement
- SID naming: `AllowB2BiRead/WriteInput/Output{Vendor}{Type}` (e.g., `AllowB2BiReadInputReveleer837I`)
- ALL prod statements MUST have `condition { aws:SourceAccount }` blocks — added to all 10 new statements
- Inserted before closing `}` of `data "aws_iam_policy_document" "qhs_xfer_prod_public_pdf"` block
- Existing 837P statements (lines 222–273) preserved unchanged
- Total `aws:SourceAccount` condition variable occurrences in file: 13 (2 existing 837P + 10 new + 1 elsewhere)
- Verified: `terraform fmt -check` passes (exit 0)
- Evidence files: `.sisyphus/evidence/task-7-*.txt`

## Task 9: Dev→QA S3 Replication Rules (834 vendors)

### Replication Rule Structure
- Existing rules (priorities 0-3): `delete_marker_replication { status = "Disabled" }`
- New 834 rules (priorities 4-11): used `status = "Enabled"` for delete marker replication per task spec
- Rule IDs follow kebab-case: `cigna-834-output`, `cigna-834-failed`, etc.

### IAM Policy Pattern
- `AllowSourceObjectReplication` statement: added `s3:GetObjectVersion` (was missing) + `s3:GetObjectVersionForReplication`
- `AllowDestinationBucketWrite` statement: added `s3:ObjectOwnerOverrideToBucketOwner` per task spec
- Both source (bucket ARN) and destination (literal ARN `arn:aws:s3:::qhs-xfer-qa`) must be updated in lockstep

### QA Evidence (Task 9)
- 834 vendor output/failed references in file: 32 (8 rules × 2 locations [replication config + IAM policy src] × 2 = expected 32)
- Existing 837P/837I rules preserved: 16 references unchanged
- avesis/inbound/834 references: 9 (bucket policy B2BI perms + replication + IAM)
- scripius/inbound/834 references: 9 (same)

## QA S3→SQS Notifications (Task 11)
- Added `aws_s3_bucket_notification.qhs_xfer_qa` with 6 queue configs in `environments/qa/shared/main.tf`
- Added `aws_sqs_queue_policy.data_pipelines_python` (coreapi policy already existed at line 908)
- `depends_on` on both queue policies is required — S3 must be authorized before notification creation
- QA vendor prefixes match prod exactly: `{vendor}/inbound/{type}/output/`
- Confirmations: 1 notification resource, 6 filter_prefix entries, 2 sqs:SendMessage policies
- Evidence: `.sisyphus/evidence/task-11-*.txt`

## Task 8: S3→SQS Event Notifications (Prod Shared)

**Date**: 2026-03-17

### What was added
- `aws_s3_bucket_notification.qhs_xfer_prod_notifications` — single resource with 6 queue blocks
- `data.aws_iam_policy_document.data_pipelines_python_sqs_policy` + `aws_sqs_queue_policy.data_pipelines_python` — SQS policy for data-pipelines-python queue to allow S3 sends
  - Note: `coreapi_job_runner` SQS policy already existed (lines ~806-831 pre-edit)

### Queue routing confirmed
| Vendor/Transaction | S3 Prefix | Queue |
|---|---|---|
| Reveleer 834 | `reveleer/inbound/834/output/` | `coreapi_job_runner` (QHSCOREAPIJOBRUNNER-PROD) |
| Cigna 834 | `cigna/inbound/834/output/` | `data_pipelines_python` |
| Avesis 834 | `avesis/inbound/834/output/` | `data_pipelines_python` |
| Scripius 834 | `scripius/inbound/834/output/` | `data_pipelines_python` |
| Reveleer 837P | `reveleer/inbound/837P/output/` | `data_pipelines_python` |
| Reveleer 837I | `reveleer/inbound/837I/output/` | `data_pipelines_python` |

### Key pattern validated
- ONE `aws_s3_bucket_notification` per bucket — confirmed only 1 exists in file
- `filter_prefix` on `/output/` only — no `/input/` or `/failed/`
- SQS policies use `ArnEquals` condition on `aws:SourceArn` = bucket ARN
- `terraform fmt -check` passes clean

### Evidence files
- `.sisyphus/evidence/task-8-notification-structure.txt`
- `.sisyphus/evidence/task-8-queue-routing.txt`
- `.sisyphus/evidence/task-8-sqs-policies.txt`

## Task 2: Prod b2bi-reveleer CFN→AWSCC Migration (2026-03-17)

### What was replaced
- Removed: `aws_cloudformation_stack`, `aws_s3_object` (CFN template upload), all CFN-specific vars
- Added: 3 `awscc_b2bi_transformer` + 3 `awscc_b2bi_capability` + 1 `awscc_b2bi_partnership` + `data.terraform_remote_state.b2bi_shared`

### Resource naming (prod differs from dev)
- Dev uses: `awscc_b2bi_transformer.inbound_837p` (short names)
- Prod uses: `awscc_b2bi_transformer.reveleer_837p_transformer` (full names per task spec)
- Capabilities kept: `awscc_b2bi_capability.inbound_837p/837i/834` (consistent with dev)

### Prod-specific values
- `aws_region = "us-east-1"` (NOT us-east-2)
- `s3_bucket_name = "qhs-xfer-prod"` (NOT qhs-xfer)
- `dynamodb_table = "terraform-locks-prod"`
- `terraform_state_bucket = "terraform-state-bucket-dev1925"` (same bucket for all envs)

### Remote state reference
- `data.terraform_remote_state.b2bi_shared` → `b2bi-shared/terraform.tfstate`
- State bucket region stays `us-east-2` (the S3 bucket is in us-east-2 regardless of prod region)

### JSONATA mappings
- Copied byte-identical: `cp` from dev/mappings → prod/mappings
- All 3 diffs clean: 837P (28387 bytes), 837I (40028 bytes), 834 (36616 bytes)

### Verification
- `terraform fmt -check` → PASS
- 3 transformer resource blocks, 3 lifecycle blocks, 0 CloudFormation references
- Evidence: `.sisyphus/evidence/task-2-*.txt`

## Task 12: Trading Partner ID Environment Variables (2026-03-17)

### What was added
- Added 4 new environment variables to `extra_environment` in 3 tfvars files:
  - `B2BI_REVELEER_834_TRADING_PARTNER_ID` = `"TBD-after-apply"`
  - `B2BI_CIGNA_834_TRADING_PARTNER_ID` = `"TBD-after-apply"`
  - `B2BI_AVESIS_834_TRADING_PARTNER_ID` = `"TBD-after-apply"`
  - `B2BI_SCRIPIUS_834_TRADING_PARTNER_ID` = `"TBD-after-apply"`

### Files modified
- `environments/dev/data-pipelines-python/dpp.tfvars` (lines 59-62)
- `environments/qa/data-pipelines-python/dpp.tfvars` (lines 119-122)
- `environments/prod/data-pipelines-python/dpp.tfvars` (lines 161-164)

### Pattern followed
- All existing environment variables preserved
- Appended new variables to end of `extra_environment` list
- Using `"TBD-after-apply"` placeholder per inherited wisdom — real IDs generated by AWS B2BI after `terraform apply`

### Verification
- All 4 trading partner IDs present in all 3 environments (grep confirmed)
- All values are `"TBD-after-apply"`
- Existing variables preserved (no modifications)

## F3 Cross-Reference QA Results (2026-03-17)

### Verdict: APPROVE with WARNING

### Component Comparison (5/5 match)
- b2bi-shared: PASS — identical, only env defaults differ
- b2bi-reveleer: PASS — 3 transformers, 3 capabilities, 1 partnership all present; lifecycle on all 3; prod uses full names (acceptable per spec)
- b2bi-cigna-834: PASS with WARNING — structure matches; lifecycle correctly added to prod (dev missing - pre-existing gap)
- b2bi-avesis-834: PASS — state region hardcoded us-east-2 in prod ✓; lifecycle ✓
- b2bi-scripius-834: PASS with WARNING — lifecycle ✓; same remote state region issue as cigna

### JSONATA Mappings (6/6 identical)
- All 6 mapping files produce zero diff output between dev and prod
- reveleer 837P/837I/834 + cigna/avesis/scripius 834 all confirmed identical

### Bucket Policies
- Dev: 10 total B2BI SIDs (Reveleer 837P + Cigna 834 + Avesis 834 + Scripius 834 + Reveleer 834)
- Prod: 12 total B2BI SIDs (6 vendors × 2 each: Reveleer 837P/837I/834 + Cigna/Avesis/Scripius 834)
- Prod aws:SourceAccount count: 13 (all 12 B2BI statements have condition blocks)

### S3 Notifications
- Prod: 1 resource (qhs_xfer_prod_notifications), 6 queue_arn blocks ✓
- QA:   1 resource (qhs_xfer_qa), 6 queue_arn blocks ✓
- Reveleer 834 → coreapi_job_runner queue confirmed ✓

### Trading Partner IDs
- Dev/QA/Prod: 4/4/4 ✓ (all "TBD-after-apply")

### Open Issue (does not block deploy)
- prod/b2bi-cigna-834/main.tf:25 and prod/b2bi-scripius-834/main.tf:25 use
  `region = var.aws_region` for remote state config — resolves to us-east-1 in prod
   but state bucket is in us-east-2. Remediate before first `terraform init` on these components.
   Pattern to follow: reveleer and avesis prod correctly hardcode `region = "us-east-2"`.

## Remote State Region Fix (2026-03-17)
- Fixed `environments/prod/b2bi-cigna-834/main.tf:25` and `environments/prod/b2bi-scripius-834/main.tf:25`
- Changed `region = var.aws_region` to hardcoded `region = "us-east-2"`
- State bucket `terraform-state-bucket-dev1925` is in us-east-2 regardless of prod workload region
- Pattern matches existing b2bi-reveleer and b2bi-avesis-834 prod components
- Verified: `terraform fmt -check` passes on both components

## F4 Scope Fidelity Findings (2026-03-17)
- Reject conditions found can be non-functional docs/artifact drift, not just Terraform resource drift.
- CloudFormation text left in `prod/b2bi-reveleer/README.md` is scope-inconsistent with completed AWSCC rewrite and should be treated as a fidelity violation.
- Unaccounted artifact detection must include generated lockfiles; if not listed in expected deliverables, they should be flagged explicitly.
- For MUST-NOT checks, diff-scoped validation (`git diff` for added resources) avoids false positives from pre-existing baseline resources.
