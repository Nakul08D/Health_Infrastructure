output "profile_id" {
  description = "B2B DI Profile ID - shared across all B2BI pipelines"
  value       = awscc_b2bi_profile.main.profile_id
}

output "profile_arn" {
  description = "B2B DI Profile ARN"
  value       = awscc_b2bi_profile.main.profile_arn
}

output "profile_name" {
  description = "B2B DI Profile name"
  value       = awscc_b2bi_profile.main.name
}
