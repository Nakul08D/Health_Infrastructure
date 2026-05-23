output "transformer_id" {
  description = "Transformer ID for 834 inbound validation"
  value       = awscc_b2bi_transformer.inbound_834.transformer_id
}

output "transformer_arn" {
  description = "Transformer ARN for 834 inbound validation"
  value       = awscc_b2bi_transformer.inbound_834.transformer_arn
}

output "capability_id" {
  description = "Capability ID for 834 inbound processing"
  value       = awscc_b2bi_capability.inbound_834.capability_id
}

output "capability_arn" {
  description = "Capability ARN for 834 inbound processing"
  value       = awscc_b2bi_capability.inbound_834.capability_arn
}

output "partnership_id" {
  description = "Partnership ID for Avesis 834"
  value       = awscc_b2bi_partnership.avesis_834.partnership_id
}

output "trading_partner_id" {
  description = "Trading Partner ID assigned by AWS B2B DI"
  value       = awscc_b2bi_partnership.avesis_834.trading_partner_id
}

output "profile_id" {
  description = "Shared B2BI Profile ID (from b2bi-shared)"
  value       = data.terraform_remote_state.b2bi_shared.outputs.profile_id
}

output "s3_input_path" {
  description = "S3 path for uploading inbound 834 enrollment files"
  value       = "s3://${var.s3_bucket_name}/${var.s3_input_key}"
}

output "s3_output_path" {
  description = "S3 path for validated 834 enrollment output"
  value       = "s3://${var.s3_bucket_name}/${var.s3_output_key}"
}
