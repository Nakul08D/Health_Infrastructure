# SigNoz Outputs
# Output values for SigNoz resources

output "signoz_instance_id" {
  description = "ID of the SigNoz EC2 instance"
  value       = aws_instance.signoz_qa.id
}

output "signoz_instance_public_ip" {
  description = "Public IP address of the SigNoz EC2 instance"
  value       = aws_instance.signoz_qa.public_ip
}

output "signoz_instance_private_ip" {
  description = "Private IP address of the SigNoz EC2 instance"
  value       = aws_instance.signoz_qa.private_ip
}

output "signoz_alb_dns_name" {
  description = "DNS name of the SigNoz Application Load Balancer"
  value       = aws_lb.signoz_alb_qa.dns_name
}

output "signoz_alb_zone_id" {
  description = "Zone ID of the SigNoz Application Load Balancer"
  value       = aws_lb.signoz_alb_qa.zone_id
}

output "signoz_url" {
  description = "URL to access SigNoz (via ALB)"
  value       = "http://${aws_lb.signoz_alb_qa.dns_name}"
}

output "signoz_security_group_id" {
  description = "ID of the SigNoz security group"
  value       = aws_security_group.signoz_sg_qa.id
}
