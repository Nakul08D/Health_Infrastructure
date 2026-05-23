############################################
# EventBridge Scheduled Rules (prod)
# Directly targets SQS queue to trigger jobs.
#
# Pattern:
#   EventBridge Scheduler -> SQS (sqs:SendMessage)
#   Message: { "job_type": "<job_type>" }
#
# All times are UTC. Environment: production
############################################

locals {
  scheduler_role_arn_prod = aws_iam_role.eventbridge_scheduler_prod.arn

  eb_tags_prod = merge(local.common_resource_tags, {
    Component = "eventbridge-scheduler"
  })
}

############################################
# SQS Queue (data source)
############################################

data "aws_sqs_queue" "data_pipelines_python_prod" {
  name = "data-pipelines-python-queue-prod"
}

############################################
# IAM Role for EventBridge Scheduler
############################################

resource "aws_iam_role" "eventbridge_scheduler_prod" {
  name = "data-pipelines-python-eventbridge-scheduler-prod"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "scheduler.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = local.eb_tags_prod
}

resource "aws_iam_role_policy" "eventbridge_scheduler_sqs_prod" {
  name = "data-pipelines-python-eventbridge-sqs-prod"
  role = aws_iam_role.eventbridge_scheduler_prod.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["sqs:SendMessage"]
        Resource = data.aws_sqs_queue.data_pipelines_python_prod.arn
      }
    ]
  })
}

############################################
# EventBridge Scheduler Schedule Group
############################################

resource "aws_scheduler_schedule_group" "data_pipelines_prod" {
  name = "data-pipelines-python-prod"
  tags = local.eb_tags_prod
}

############################################
# Schedule definitions (prod)
############################################

locals {
  schedules_prod = {
    # ──────────────────────────────────────────────────
    # SFTP / Ingestion Jobs
    # ──────────────────────────────────────────────────

    sftp_ingestion = {
      description = "Daily SFTP ingestion (prod: 07:01 UTC)"
      cron        = "cron(1 7 * * ? *)"
      job_type    = "sftp_vendor_ingestion"
      parameters  = { vendor_name = "vba" }
      enabled     = true
    }

    connecture_hourly_ingestion = {
      description = "Connecture hourly ingestion (every hour at :00)"
      cron        = "cron(0 * * * ? *)"
      job_type    = "connecture_hourly_ingestion"
      enabled     = true
    }

    cas_daily_ingestion = {
      description = "CAS daily SFTP ingestion (prod: 10:00 UTC)"
      cron        = "cron(0 10 * * ? *)"
      job_type    = "cas_daily_ingestion"
      enabled     = true
    }

    reveleer820_ingestion = {
      description = "Reveleer 820 ingestion (days 22-30 at 08:35 UTC)"
      cron        = "cron(35 8 22-30 * ? *)"
      job_type    = "reveleer820_ingestion"
      enabled     = true
    }

    reveleerlishist_ingestion = {
      description = "Reveleer LISHIST ingestion (monthly day 10 at 08:30 UTC)"
      cron        = "cron(30 8 10 * ? *)"
      job_type    = "reveleerlishist_ingestion"
      enabled     = true
    }

    cms_enrollment_ingestion = {
      description = "CMS enrollment daily ingestion (prod: 09:00 UTC)"
      cron        = "cron(0 9 * * ? *)"
      job_type    = "cms_enrollment_ingestion"
      enabled     = true
    }

    reveleermcmd_ingestion = {
      description = "Reveleer MCMD ingestion (monthly day 1 at 08:40 UTC)"
      cron        = "cron(40 8 1 * ? *)"
      job_type    = "reveleermcmd_ingestion"
      enabled     = true
    }

    medwatch_sftp_s3_1 = {
      description = "MedWatch SFTP->S3 transfer (prod: 00:00 UTC)"
      cron        = "cron(0 0 * * ? *)"
      job_type    = "medwatch_sftp_s3"
      enabled     = true
    }

    medwatch_sftp_s3_2 = {
      description = "MedWatch SFTP->S3 transfer (prod: 08:00 UTC)"
      cron        = "cron(0 8 * * ? *)"
      job_type    = "medwatch_sftp_s3"
      enabled     = true
    }

    medwatch_sftp_s3_3 = {
      description = "MedWatch SFTP->S3 transfer (prod: 16:00 UTC)"
      cron        = "cron(0 16 * * ? *)"
      job_type    = "medwatch_sftp_s3"
      enabled     = true
    }

    # ──────────────────────────────────────────────────
    # Export Jobs
    # ──────────────────────────────────────────────────

    mea_reveleer_export = {
      description = "MEA Reveleer export (prod: 08:00 UTC)"
      cron        = "cron(0 8 * * ? *)"
      job_type    = "mea_reveleer_export"
      enabled     = true
    }

    avesis_edi_export = {
      description = "Avesis EDI 834 export (Mondays at 09:00 UTC)"
      cron        = "cron(0 9 ? * MON *)"
      job_type    = "avesis_edi_export"
      enabled     = true
    }

    scripius_edi_export = {
      description = "Scripius EDI 834 export (Mon-Fri at 01:00 UTC) - PROD only"
      cron        = "cron(0 1 ? * MON-FRI *)"
      job_type    = "scripius_edi_export"
      enabled     = true
    }

    medxoom_export = {
      description = "Medxoom claims export (prod: 23:00 UTC)"
      cron        = "cron(0 23 * * ? *)"
      job_type    = "medxoom_export"
      enabled     = true
    }

    provider_demographic_export = {
      description = "Zelis/Connecture provider demographic export (monthly day 8 at 02:00 UTC)"
      cron        = "cron(0 2 8 * ? *)"
      job_type    = "provider_demographic_export"
      enabled     = true
    }

    sunfire_export = {
      description = "Sunfire provider export (2nd Friday of month at 09:00 UTC)"
      # Use FRI#2 for 2nd Friday of month (can't use day-of-month range with day-of-week)
      cron     = "cron(0 9 ? * FRI#2 *)"
      job_type = "sunfire_export"
      enabled  = true
    }

    # ──────────────────────────────────────────────────
    # Eligibility Jobs
    # ──────────────────────────────────────────────────

    papa_eligibility_export = {
      description = "Papa eligibility export (Mondays at 02:00 UTC)"
      cron        = "cron(0 2 ? * MON *)"
      job_type    = "papa_eligibility_export"
      enabled     = true
    }

    cervey_eligibility_export = {
      description = "Cervey eligibility export (Mondays at 23:00 UTC)"
      cron        = "cron(0 23 ? * MON *)"
      job_type    = "cervey_eligibility_export"
      enabled     = true
    }

    medwatch_eligibility_export = {
      description = "MedWatch eligibility export (prod: 10:00 UTC)"
      cron        = "cron(0 10 * * ? *)"
      job_type    = "medwatch_eligibility_export"
      enabled     = true
    }

    nations_benefit_eligibility_export = {
      description = "Nations Benefit eligibility export (Mondays at 12:30 UTC) - PROD only"
      cron        = "cron(30 12 ? * MON *)"
      job_type    = "nations_benefit_eligibility_export"
      enabled     = true
    }

    amps_eligibility_export = {
      description = "AMPS eligibility export (prod: 12:30 UTC)"
      cron        = "cron(30 12 * * ? *)"
      job_type    = "amps_eligibility_export"
      enabled     = true
    }

    akos_eligibility_export = {
      description = "AKOS eligibility export (Mondays at 23:00 UTC)"
      cron        = "cron(0 23 ? * MON *)"
      job_type    = "akos_eligibility_export"
      enabled     = true
    }

    sds_eligibility_export = {
      description = "SDS eligibility export (Mondays at 07:30 UTC)"
      cron        = "cron(30 7 ? * MON *)"
      job_type    = "sds_eligibility_export"
      enabled     = true
    }

    capitalrx_eligibility_export = {
      description = "CapitalRX eligibility export (prod: 10:00 UTC)"
      cron        = "cron(0 10 * * ? *)"
      job_type    = "capitalrx_eligibility_export"
      enabled     = true
    }

    medxoom_eligibility_export = {
      description = "Medxoom eligibility export (prod: 09:00 UTC)"
      cron        = "cron(0 9 * * ? *)"
      job_type    = "medxoom_eligibility_export"
      enabled     = true
    }

    cas_to_cervey_eligibility_export = {
      description = "CAS-to-Cervey eligibility export (prod: 13:00 UTC)"
      cron        = "cron(0 13 * * ? *)"
      job_type    = "cas_to_cervey_eligibility_export"
      enabled     = true
    }

    # ──────────────────────────────────────────────────
    # Claims / Accumulator / PDF Jobs
    # ──────────────────────────────────────────────────

    cigna_claims_export = {
      description = "Cigna claims export (monthly day 1 at 11:00 UTC)"
      cron        = "cron(0 11 1 * ? *)"
      job_type    = "cigna_claims_export"
      enabled     = true
    }

    diagnosis_procedure_claim_export = {
      description = "Diagnosis/procedure claim export (Mondays at 06:00 UTC)"
      cron        = "cron(0 6 ? * MON *)"
      job_type    = "diagnosis_procedure_claim_export"
      enabled     = true
    }

    cervey_accumulator_export = {
      description = "Cervey accumulator export (prod: 10:30 UTC)"
      cron        = "cron(30 10 * * ? *)"
      job_type    = "cervey_accumulator_export"
      enabled     = true
    }

    medxoom_accumulator_export = {
      description = "Medxoom accumulator export (prod: 07:00 UTC)"
      cron        = "cron(0 7 * * ? *)"
      job_type    = "medxoom_accumulator_export"
      enabled     = true
    }

    nomi_idcard_export = {
      description = "Nomi ID card export (prod: 07:00 UTC)"
      cron        = "cron(0 7 * * ? *)"
      job_type    = "nomi_idcard_export"
      enabled     = true
    }

    cms_directory_pdf_daily_generation = {
      description = "CMS directory PDF generation - DISABLED in prod (dev/qa only)"
      cron        = "cron(15 0 * * ? *)"
      job_type    = "cms_directory_pdf_daily_generation"
      enabled     = false
    }
  }

  enabled_schedules_prod = {
    for k, v in local.schedules_prod : k => v if v.enabled
  }
}

############################################
# EventBridge Scheduler Schedules
############################################

resource "aws_scheduler_schedule" "jobs_prod" {
  for_each = local.enabled_schedules_prod

  name        = "data-pipelines-python-prod-${replace(each.key, "_", "-")}"
  description = each.value.description
  group_name  = aws_scheduler_schedule_group.data_pipelines_prod.name

  schedule_expression          = each.value.cron
  schedule_expression_timezone = "UTC"

  flexible_time_window {
    mode = "OFF"
  }

  state = "ENABLED"

  target {
    arn      = data.aws_sqs_queue.data_pipelines_python_prod.arn
    role_arn = aws_iam_role.eventbridge_scheduler_prod.arn
    input = jsonencode({
      job_type = each.value.job_type
    })

    retry_policy {
      maximum_retry_attempts       = 3
      maximum_event_age_in_seconds = 3600
    }
  }
}

############################################
# Outputs
############################################

output "eventbridge_schedule_group_arn_prod" {
  description = "ARN of the EventBridge Scheduler schedule group (prod)"
  value       = aws_scheduler_schedule_group.data_pipelines_prod.arn
}

output "eventbridge_scheduler_role_arn_prod" {
  description = "ARN of the IAM role used by EventBridge Scheduler (prod)"
  value       = aws_iam_role.eventbridge_scheduler_prod.arn
}

output "eventbridge_sqs_queue_arn_prod" {
  description = "ARN of the SQS queue targeted by EventBridge Scheduler (prod)"
  value       = data.aws_sqs_queue.data_pipelines_python_prod.arn
}
