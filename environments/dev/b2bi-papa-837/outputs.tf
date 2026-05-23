###################################
# 837P Outputs
###################################

output "transformer_837p_id" {
  description = "Transformer ID for 837P inbound validation"
  value       = awscc_b2bi_transformer.inbound_837p.transformer_id
}

output "transformer_837p_arn" {
  description = "Transformer ARN for 837P inbound validation"
  value       = awscc_b2bi_transformer.inbound_837p.transformer_arn
}

output "capability_837p_id" {
  description = "Capability ID for 837P inbound processing"
  value       = awscc_b2bi_capability.inbound_837p.capability_id
}

output "capability_837p_arn" {
  description = "Capability ARN for 837P inbound processing"
  value       = awscc_b2bi_capability.inbound_837p.capability_arn
}

###################################
# Partnership Outputs
###################################

output "partnership_id" {
  description = "Partnership ID for PAPA"
  value       = awscc_b2bi_partnership.papa.partnership_id
}

output "trading_partner_id" {
  description = "Trading Partner ID assigned by AWS B2B DI"
  value       = awscc_b2bi_partnership.papa.trading_partner_id
}

output "profile_id" {
  description = "Shared B2BI Profile ID (from b2bi-shared)"
  value       = data.terraform_remote_state.b2bi_shared.outputs.profile_id
}

###################################
# S3 Path Outputs
###################################

output "s3_837p_input_path" {
  description = "S3 path for uploading inbound 837P professional claims"
  value       = "s3://${var.s3_bucket_name}/${var.s3_837p_input_key}"
}

output "s3_837p_output_path" {
  description = "S3 path for validated 837P claims output"
  value       = "s3://${var.s3_bucket_name}/${var.s3_837p_output_key}"
}
