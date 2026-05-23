# SigNoz - Development Environment

## Overview

This Terraform configuration manages the SigNoz observability platform infrastructure in the development environment.

## Resources

- EC2 Instance for SigNoz deployment
- Security Group for SigNoz access
- Application Load Balancer for traffic distribution
- Target Group for load balancer routing
- EBS Volume for additional storage

## Usage

```bash
terraform init
terraform plan -var-file="signoz.tfvars"
terraform apply -var-file="signoz.tfvars"
```

## Variables

See `signoz.tfvars.example` for available variables.

## Terraform Technical Reference

### Providers

| Name | Version |
| ---- | ------- |
| aws  | ~> 6.0  |

### Resources

| Name                                                                                                                                                | Type     |
| --------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| [aws_ebs_volume.signoz_dev_volume](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ebs_volume)                          | resource |
| [aws_instance.signoz_dev](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/instance)                                     | resource |
| [aws_lb.signoz_alb_dev](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb)                                             | resource |
| [aws_lb_listener.signoz_http](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener)                              | resource |
| [aws_lb_listener.signoz_https](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener)                             | resource |
| [aws_lb_target_group.signoz_tg](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_target_group)                        | resource |
| [aws_security_group.signoz_sg_dev](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group)                      | resource |
| [aws_volume_attachment.signoz_dev_volume_attachment](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/volume_attachment) | resource |

### Inputs

| Name        | Description                                            | Type     | Default       | Required |
| ----------- | ------------------------------------------------------ | -------- | ------------- | :------: |
| aws_region  | AWS region to use                                      | `string` | `"us-east-2"` |    no    |
| environment | Deployment environment name (e.g., dev, staging, prod) | `string` | `"dev"`       |    no    |
