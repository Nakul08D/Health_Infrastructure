###################################
# 837P Outputs
###################################

output "transformer_837p_id" {
  description = "Transformer ID for 837P inbound validation"
  value       = awscc_b2bi_transformer.reveleer_837p_transformer.transformer_id
}

output "transformer_837p_arn" {
  description = "Transformer ARN for 837P inbound validation"
  value       = awscc_b2bi_transformer.reveleer_837p_transformer.transformer_arn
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
# 837I Outputs
###################################

output "transformer_837i_id" {
  description = "Transformer ID for 837I inbound validation"
  value       = awscc_b2bi_transformer.reveleer_837i_transformer.transformer_id
}

output "transformer_837i_arn" {
  description = "Transformer ARN for 837I inbound validation"
  value       = awscc_b2bi_transformer.reveleer_837i_transformer.transformer_arn
}

output "capability_837i_id" {
  description = "Capability ID for 837I inbound processing"
  value       = awscc_b2bi_capability.inbound_837i.capability_id
}

output "capability_837i_arn" {
  description = "Capability ARN for 837I inbound processing"
  value       = awscc_b2bi_capability.inbound_837i.capability_arn
}

###################################
# 834 Outputs
###################################

output "transformer_834_id" {
  description = "Transformer ID for 834 inbound enrollment validation"
  value       = awscc_b2bi_transformer.reveleer_834_transformer.transformer_id
}

output "transformer_834_arn" {
  description = "Transformer ARN for 834 inbound enrollment validation"
  value       = awscc_b2bi_transformer.reveleer_834_transformer.transformer_arn
}

output "capability_834_id" {
  description = "Capability ID for 834 inbound enrollment processing"
  value       = awscc_b2bi_capability.inbound_834.capability_id
}

output "capability_834_arn" {
  description = "Capability ARN for 834 inbound enrollment processing"
  value       = awscc_b2bi_capability.inbound_834.capability_arn
}

###################################
# Partnership Outputs
###################################

output "partnership_id" {
  description = "Partnership ID for Reveleer (shared across 837P + 837I + 834)"
  value       = awscc_b2bi_partnership.reveleer.partnership_id
}

output "trading_partner_id" {
  description = "Trading Partner ID assigned by AWS B2B DI"
  value       = awscc_b2bi_partnership.reveleer.trading_partner_id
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

output "s3_837i_input_path" {
  description = "S3 path for uploading inbound 837I institutional claims"
  value       = "s3://${var.s3_bucket_name}/${var.s3_837i_input_key}"
}

output "s3_837i_output_path" {
  description = "S3 path for validated 837I claims output"
  value       = "s3://${var.s3_bucket_name}/${var.s3_837i_output_key}"
}

output "s3_834_input_path" {
  description = "S3 path for uploading inbound 834 enrollment files"
  value       = "s3://${var.s3_bucket_name}/${var.s3_834_input_key}"
}

output "s3_834_output_path" {
  description = "S3 path for validated 834 enrollment output"
  value       = "s3://${var.s3_bucket_name}/${var.s3_834_output_key}"
}
