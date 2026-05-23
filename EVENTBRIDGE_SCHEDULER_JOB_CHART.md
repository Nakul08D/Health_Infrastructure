# EventBridge Scheduler Job Chart

Generated: 2026-03-18

This report covers the EventBridge Scheduler jobs defined in the `data-pipelines-python` Terraform components for `dev`, `qa`, and `prod`.

Source of truth used for this chart:

- Terraform scheduler definitions in `environments/*/data-pipelines-python/eventbridge.tf`
- Live AWS reconciliation from `terraform plan -no-color -var-file=dpp.tfvars` run on 2026-03-18 in each environment

Scope notes:

- This report covers `aws_scheduler_schedule` resources only.
- It does not include separate EventBridge or CloudWatch rules outside the scheduler components, such as the nightly rule in `shared`.
- This repository does not encode explicit job-to-job sequencing. The only dependencies that can be verified here are the runtime infrastructure dependencies shared by every schedule in an environment: schedule group -> scheduler IAM role -> SQS queue -> `data-pipelines-python` worker.
- The plans also include ECS task definition drift unrelated to the scheduler. That drift is excluded from the job status counts below.

## Environment Summary

| Environment | Region    | Enabled Schedules In Terraform | Scheduler Drift Found By Plan                                              |
| ----------- | --------- | -----------------------------: | -------------------------------------------------------------------------- |
| dev         | us-east-2 |                             29 | 6 missing in AWS and would be recreated; 2 present but drifted; 21 aligned |
| qa          | us-west-1 |                             29 | 6 missing in AWS and would be recreated; 2 present but drifted; 21 aligned |
| prod        | us-east-1 |                             31 | 1 missing in AWS and would be recreated; 2 present but drifted; 28 aligned |

## Dependency Chart

```mermaid
flowchart LR
  subgraph Dev[dev / us-east-2]
    D1[data-pipelines-python-dev\nschedule group]
    D2[data-pipelines-python-eventbridge-scheduler-dev\nIAM role]
    D3[QHSJobRunner\nSQS target]
    D4[data-pipelines-python dev worker]
    D1 --> D2 --> D3 --> D4
  end

  subgraph QA[qa / us-west-1]
    Q1[data-pipelines-python-qa\nschedule group]
    Q2[data-pipelines-python-eventbridge-scheduler-qa\nIAM role]
    Q3[data-pipelines-python-queue-qa\nSQS target]
    Q4[data-pipelines-python qa worker]
    Q1 --> Q2 --> Q3 --> Q4
  end

  subgraph Prod[prod / us-east-1]
    P1[data-pipelines-python-prod\nschedule group]
    P2[data-pipelines-python-eventbridge-scheduler-prod\nIAM role]
    P3[data-pipelines-python-queue-prod\nSQS target]
    P4[data-pipelines-python prod worker]
    P1 --> P2 --> P3 --> P4
  end
```

Status legend:

- `Present`: schedule refreshed from AWS and has no scheduler drift in plan output
- `Present, drifted`: schedule exists in AWS but plan would update it
- `Missing in AWS; plan recreates`: schedule is defined in Terraform but absent in AWS, so plan would create it

## Dev

Verified dependency chain for every row in this section:

`data-pipelines-python-dev` schedule group -> `data-pipelines-python-eventbridge-scheduler-dev` IAM role -> `QHSJobRunner` SQS queue -> `data-pipelines-python` dev worker

Plan highlights:

- Missing in AWS and would be recreated: `cas_to_cervey_eligibility_export`, `cervey_accumulator_export`, `cervey_eligibility_export`, `medxoom_accumulator_export`, `medxoom_eligibility_export`, `medxoom_export`
- Present but drifted: `provider_demographic_export` (`job_type` is still `provider_export` in AWS), `sftp_ingestion` (`job_type` is still `sftp_vendor_ingestion` in AWS)
- Defined in code but intentionally not scheduled in dev: `scripius_edi_export`, `cigna_834_edi_export`, `nations_benefit_eligibility_export`

| Schedule Key                         | Message `job_type`                   | Frequency                                              | AWS Status                     |
| ------------------------------------ | ------------------------------------ | ------------------------------------------------------ | ------------------------------ |
| `sftp_ingestion`                     | `sftp_ingestion`                     | Daily 08:01 UTC (`cron(1 8 * * ? *)`)                  | Present, drifted               |
| `connecture_hourly_ingestion`        | `connecture_hourly_ingestion`        | Hourly at minute 00 (`cron(0 * * * ? *)`)              | Present                        |
| `cas_daily_ingestion`                | `cas_daily_ingestion`                | Daily 10:00 UTC (`cron(0 10 * * ? *)`)                 | Present                        |
| `reveleer820_ingestion`              | `reveleer820_ingestion`              | Days 22-30 at 08:35 UTC (`cron(35 8 22-30 * ? *)`)     | Present                        |
| `reveleerlishist_ingestion`          | `reveleerlishist_ingestion`          | Monthly on day 10 at 08:30 UTC (`cron(30 8 10 * ? *)`) | Present                        |
| `cms_enrollment_ingestion`           | `cms_enrollment_ingestion`           | Daily 09:00 UTC (`cron(0 9 * * ? *)`)                  | Present                        |
| `medwatch_sftp_s3_1`                 | `medwatch_sftp_s3`                   | Daily 01:00 UTC (`cron(0 1 * * ? *)`)                  | Present                        |
| `medwatch_sftp_s3_2`                 | `medwatch_sftp_s3`                   | Daily 09:00 UTC (`cron(0 9 * * ? *)`)                  | Present                        |
| `medwatch_sftp_s3_3`                 | `medwatch_sftp_s3`                   | Daily 17:00 UTC (`cron(0 17 * * ? *)`)                 | Present                        |
| `mea_reveleer_export`                | `mea_reveleer_export`                | Hourly at minute 00 (`cron(0 * * * ? *)`)              | Present                        |
| `avesis_edi_export`                  | `avesis_edi_export`                  | Mondays 10:00 UTC (`cron(0 10 ? * MON *)`)             | Present                        |
| `medxoom_export`                     | `medxoom_export`                     | Daily 23:00 UTC (`cron(0 23 * * ? *)`)                 | Missing in AWS; plan recreates |
| `provider_demographic_export`        | `provider_demographic_export`        | Monthly on day 8 at 02:00 UTC (`cron(0 2 8 * ? *)`)    | Present, drifted               |
| `sunfire_export`                     | `sunfire_export`                     | Second Friday 10:00 UTC (`cron(0 10 ? * FRI#2 *)`)     | Present                        |
| `papa_eligibility_export`            | `papa_eligibility_export`            | Mondays 02:00 UTC (`cron(0 2 ? * MON *)`)              | Present                        |
| `cervey_eligibility_export`          | `cervey_eligibility_export`          | Mondays 23:00 UTC (`cron(0 23 ? * MON *)`)             | Missing in AWS; plan recreates |
| `medwatch_eligibility_export`        | `medwatch_eligibility_export`        | Daily 11:30 UTC (`cron(30 11 * * ? *)`)                | Present                        |
| `amps_eligibility_export`            | `amps_eligibility_export`            | Daily 12:30 UTC (`cron(30 12 * * ? *)`)                | Present                        |
| `akos_eligibility_export`            | `akos_eligibility_export`            | Mondays 23:00 UTC (`cron(0 23 ? * MON *)`)             | Present                        |
| `sds_eligibility_export`             | `sds_eligibility_export`             | Mondays 08:00 UTC (`cron(0 8 ? * MON *)`)              | Present                        |
| `capitalrx_eligibility_export`       | `capitalrx_eligibility_export`       | Daily 11:30 UTC (`cron(30 11 * * ? *)`)                | Present                        |
| `medxoom_eligibility_export`         | `medxoom_eligibility_export`         | Daily 09:00 UTC (`cron(0 9 * * ? *)`)                  | Missing in AWS; plan recreates |
| `cas_to_cervey_eligibility_export`   | `cas_to_cervey_eligibility_export`   | Daily 13:00 UTC (`cron(0 13 * * ? *)`)                 | Missing in AWS; plan recreates |
| `cigna_claims_export`                | `cigna_claims_export`                | Monthly on day 1 at 12:00 UTC (`cron(0 12 1 * ? *)`)   | Present                        |
| `diagnosis_procedure_claim_export`   | `diagnosis_procedure_claim_export`   | Mondays 06:00 UTC (`cron(0 6 ? * MON *)`)              | Present                        |
| `cervey_accumulator_export`          | `cervey_accumulator_export`          | Daily 10:30 UTC (`cron(30 10 * * ? *)`)                | Missing in AWS; plan recreates |
| `medxoom_accumulator_export`         | `medxoom_accumulator_export`         | Daily 07:00 UTC (`cron(0 7 * * ? *)`)                  | Missing in AWS; plan recreates |
| `nomi_idcard_export`                 | `nomi_idcard_export`                 | Daily 07:00 UTC (`cron(0 7 * * ? *)`)                  | Present                        |
| `cms_directory_pdf_daily_generation` | `cms_directory_pdf_daily_generation` | Daily 00:15 UTC (`cron(15 0 * * ? *)`)                 | Present                        |

## QA

Verified dependency chain for every row in this section:

`data-pipelines-python-qa` schedule group -> `data-pipelines-python-eventbridge-scheduler-qa` IAM role -> `data-pipelines-python-queue-qa` SQS queue -> `data-pipelines-python` QA worker

Plan highlights:

- Missing in AWS and would be recreated: `cas_to_cervey_eligibility_export`, `cervey_accumulator_export`, `cervey_eligibility_export`, `medxoom_accumulator_export`, `medxoom_eligibility_export`, `medxoom_export`
- Present but drifted: `provider_demographic_export` (`job_type` is still `provider_export` in AWS), `sftp_ingestion` (`job_type` is still `sftp_vendor_ingestion` in AWS)
- Defined in code but intentionally not scheduled in QA: `scripius_edi_export`, `cigna_834_edi_export`, `nations_benefit_eligibility_export`

| Schedule Key                         | Message `job_type`                   | Frequency                                              | AWS Status                     |
| ------------------------------------ | ------------------------------------ | ------------------------------------------------------ | ------------------------------ |
| `sftp_ingestion`                     | `sftp_ingestion`                     | Daily 07:31 UTC (`cron(31 7 * * ? *)`)                 | Present, drifted               |
| `connecture_hourly_ingestion`        | `connecture_hourly_ingestion`        | Hourly at minute 00 (`cron(0 * * * ? *)`)              | Present                        |
| `cas_daily_ingestion`                | `cas_daily_ingestion`                | Daily 10:00 UTC (`cron(0 10 * * ? *)`)                 | Present                        |
| `reveleer820_ingestion`              | `reveleer820_ingestion`              | Days 22-30 at 08:35 UTC (`cron(35 8 22-30 * ? *)`)     | Present                        |
| `reveleerlishist_ingestion`          | `reveleerlishist_ingestion`          | Monthly on day 10 at 08:30 UTC (`cron(30 8 10 * ? *)`) | Present                        |
| `cms_enrollment_ingestion`           | `cms_enrollment_ingestion`           | Daily 09:00 UTC (`cron(0 9 * * ? *)`)                  | Present                        |
| `medwatch_sftp_s3_1`                 | `medwatch_sftp_s3`                   | Daily 00:30 UTC (`cron(30 0 * * ? *)`)                 | Present                        |
| `medwatch_sftp_s3_2`                 | `medwatch_sftp_s3`                   | Daily 08:30 UTC (`cron(30 8 * * ? *)`)                 | Present                        |
| `medwatch_sftp_s3_3`                 | `medwatch_sftp_s3`                   | Daily 16:30 UTC (`cron(30 16 * * ? *)`)                | Present                        |
| `mea_reveleer_export`                | `mea_reveleer_export`                | Daily 08:30 UTC (`cron(30 8 * * ? *)`)                 | Present                        |
| `avesis_edi_export`                  | `avesis_edi_export`                  | Mondays 09:30 UTC (`cron(30 9 ? * MON *)`)             | Present                        |
| `medxoom_export`                     | `medxoom_export`                     | Daily 23:00 UTC (`cron(0 23 * * ? *)`)                 | Missing in AWS; plan recreates |
| `provider_demographic_export`        | `provider_demographic_export`        | Monthly on day 8 at 02:00 UTC (`cron(0 2 8 * ? *)`)    | Present, drifted               |
| `sunfire_export`                     | `sunfire_export`                     | Second Friday 09:30 UTC (`cron(30 9 ? * FRI#2 *)`)     | Present                        |
| `papa_eligibility_export`            | `papa_eligibility_export`            | Mondays 02:00 UTC (`cron(0 2 ? * MON *)`)              | Present                        |
| `cervey_eligibility_export`          | `cervey_eligibility_export`          | Mondays 23:00 UTC (`cron(0 23 ? * MON *)`)             | Missing in AWS; plan recreates |
| `medwatch_eligibility_export`        | `medwatch_eligibility_export`        | Daily 10:45 UTC (`cron(45 10 * * ? *)`)                | Present                        |
| `amps_eligibility_export`            | `amps_eligibility_export`            | Daily 12:30 UTC (`cron(30 12 * * ? *)`)                | Present                        |
| `akos_eligibility_export`            | `akos_eligibility_export`            | Mondays 23:00 UTC (`cron(0 23 ? * MON *)`)             | Present                        |
| `sds_eligibility_export`             | `sds_eligibility_export`             | Mondays 07:45 UTC (`cron(45 7 ? * MON *)`)             | Present                        |
| `capitalrx_eligibility_export`       | `capitalrx_eligibility_export`       | Daily 10:45 UTC (`cron(45 10 * * ? *)`)                | Present                        |
| `medxoom_eligibility_export`         | `medxoom_eligibility_export`         | Daily 09:00 UTC (`cron(0 9 * * ? *)`)                  | Missing in AWS; plan recreates |
| `cas_to_cervey_eligibility_export`   | `cas_to_cervey_eligibility_export`   | Daily 13:00 UTC (`cron(0 13 * * ? *)`)                 | Missing in AWS; plan recreates |
| `cigna_claims_export`                | `cigna_claims_export`                | Monthly on day 1 at 11:30 UTC (`cron(30 11 1 * ? *)`)  | Present                        |
| `diagnosis_procedure_claim_export`   | `diagnosis_procedure_claim_export`   | Mondays 06:00 UTC (`cron(0 6 ? * MON *)`)              | Present                        |
| `cervey_accumulator_export`          | `cervey_accumulator_export`          | Daily 10:30 UTC (`cron(30 10 * * ? *)`)                | Missing in AWS; plan recreates |
| `medxoom_accumulator_export`         | `medxoom_accumulator_export`         | Daily 07:00 UTC (`cron(0 7 * * ? *)`)                  | Missing in AWS; plan recreates |
| `nomi_idcard_export`                 | `nomi_idcard_export`                 | Daily 07:00 UTC (`cron(0 7 * * ? *)`)                  | Present                        |
| `cms_directory_pdf_daily_generation` | `cms_directory_pdf_daily_generation` | Daily 00:15 UTC (`cron(15 0 * * ? *)`)                 | Present                        |

## Prod

Verified dependency chain for every row in this section:

`data-pipelines-python-prod` schedule group -> `data-pipelines-python-eventbridge-scheduler-prod` IAM role -> `data-pipelines-python-queue-prod` SQS queue -> `data-pipelines-python` prod worker

Plan highlights:

- Missing in AWS and would be recreated: `cigna_834_edi_export`
- Present but drifted: `provider_demographic_export` (`job_type` is still `provider_export` in AWS), `sftp_ingestion` (AWS still has the older VBA-specific description and `sftp_vendor_ingestion` payload)
- Defined in code but intentionally not scheduled in prod: `cms_directory_pdf_daily_generation`

| Schedule Key                         | Message `job_type`                   | Frequency                                              | AWS Status                     |
| ------------------------------------ | ------------------------------------ | ------------------------------------------------------ | ------------------------------ |
| `sftp_ingestion`                     | `sftp_ingestion`                     | Daily 07:01 UTC (`cron(1 7 * * ? *)`)                  | Present, drifted               |
| `connecture_hourly_ingestion`        | `connecture_hourly_ingestion`        | Hourly at minute 00 (`cron(0 * * * ? *)`)              | Present                        |
| `cas_daily_ingestion`                | `cas_daily_ingestion`                | Daily 10:00 UTC (`cron(0 10 * * ? *)`)                 | Present                        |
| `reveleer820_ingestion`              | `reveleer820_ingestion`              | Days 22-30 at 08:35 UTC (`cron(35 8 22-30 * ? *)`)     | Present                        |
| `reveleerlishist_ingestion`          | `reveleerlishist_ingestion`          | Monthly on day 10 at 08:30 UTC (`cron(30 8 10 * ? *)`) | Present                        |
| `cms_enrollment_ingestion`           | `cms_enrollment_ingestion`           | Daily 09:00 UTC (`cron(0 9 * * ? *)`)                  | Present                        |
| `medwatch_sftp_s3_1`                 | `medwatch_sftp_s3`                   | Daily 00:00 UTC (`cron(0 0 * * ? *)`)                  | Present                        |
| `medwatch_sftp_s3_2`                 | `medwatch_sftp_s3`                   | Daily 08:00 UTC (`cron(0 8 * * ? *)`)                  | Present                        |
| `medwatch_sftp_s3_3`                 | `medwatch_sftp_s3`                   | Daily 16:00 UTC (`cron(0 16 * * ? *)`)                 | Present                        |
| `mea_reveleer_export`                | `mea_reveleer_export`                | Daily 08:00 UTC (`cron(0 8 * * ? *)`)                  | Present                        |
| `avesis_edi_export`                  | `avesis_edi_export`                  | Mondays 09:00 UTC (`cron(0 9 ? * MON *)`)              | Present                        |
| `scripius_edi_export`                | `scripius_edi_export`                | Weekdays 01:00 UTC (`cron(0 1 ? * MON-FRI *)`)         | Present                        |
| `cigna_834_edi_export`               | `cigna_834_edi_export`               | Daily 12:30 UTC (`cron(30 12 * * ? *)`)                | Missing in AWS; plan recreates |
| `medxoom_export`                     | `medxoom_export`                     | Daily 23:00 UTC (`cron(0 23 * * ? *)`)                 | Present                        |
| `provider_demographic_export`        | `provider_demographic_export`        | Monthly on day 8 at 02:00 UTC (`cron(0 2 8 * ? *)`)    | Present, drifted               |
| `sunfire_export`                     | `sunfire_export`                     | Second Friday 09:00 UTC (`cron(0 9 ? * FRI#2 *)`)      | Present                        |
| `papa_eligibility_export`            | `papa_eligibility_export`            | Mondays 02:00 UTC (`cron(0 2 ? * MON *)`)              | Present                        |
| `cervey_eligibility_export`          | `cervey_eligibility_export`          | Mondays 23:00 UTC (`cron(0 23 ? * MON *)`)             | Present                        |
| `medwatch_eligibility_export`        | `medwatch_eligibility_export`        | Daily 10:00 UTC (`cron(0 10 * * ? *)`)                 | Present                        |
| `nations_benefit_eligibility_export` | `nations_benefit_eligibility_export` | Mondays 12:30 UTC (`cron(30 12 ? * MON *)`)            | Present                        |
| `amps_eligibility_export`            | `amps_eligibility_export`            | Daily 12:30 UTC (`cron(30 12 * * ? *)`)                | Present                        |
| `akos_eligibility_export`            | `akos_eligibility_export`            | Mondays 23:00 UTC (`cron(0 23 ? * MON *)`)             | Present                        |
| `sds_eligibility_export`             | `sds_eligibility_export`             | Mondays 07:30 UTC (`cron(30 7 ? * MON *)`)             | Present                        |
| `capitalrx_eligibility_export`       | `capitalrx_eligibility_export`       | Daily 10:00 UTC (`cron(0 10 * * ? *)`)                 | Present                        |
| `medxoom_eligibility_export`         | `medxoom_eligibility_export`         | Daily 09:00 UTC (`cron(0 9 * * ? *)`)                  | Present                        |
| `cas_to_cervey_eligibility_export`   | `cas_to_cervey_eligibility_export`   | Daily 13:00 UTC (`cron(0 13 * * ? *)`)                 | Present                        |
| `cigna_claims_export`                | `cigna_claims_export`                | Monthly on day 1 at 11:00 UTC (`cron(0 11 1 * ? *)`)   | Present                        |
| `diagnosis_procedure_claim_export`   | `diagnosis_procedure_claim_export`   | Mondays 06:00 UTC (`cron(0 6 ? * MON *)`)              | Present                        |
| `cervey_accumulator_export`          | `cervey_accumulator_export`          | Daily 10:30 UTC (`cron(30 10 * * ? *)`)                | Present                        |
| `medxoom_accumulator_export`         | `medxoom_accumulator_export`         | Daily 07:00 UTC (`cron(0 7 * * ? *)`)                  | Present                        |
| `nomi_idcard_export`                 | `nomi_idcard_export`                 | Daily 07:00 UTC (`cron(0 7 * * ? *)`)                  | Present                        |
