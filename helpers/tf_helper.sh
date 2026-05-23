#!/bin/bash
# Helper script to run Terraform commands with proper credentials and variables

# Export AWS credentials
eval $(aws configure export-credentials --format env)

# Set environment variables for backward compatibility
export TF_VAR_aws_region="us-east-2"
export TF_VAR_environment="dev"
export TF_VAR_aws_account_id="529088256236"
export TF_VAR_ecr_repository_name="coreapi"
export TF_VAR_ecs_cluster_name="coreapi-Updated-dev"
export TF_VAR_ecs_service_name="Updated-coreapi-dev-service"
export TF_VAR_ecs_task_family="coreapi-dev"
export TF_VAR_container_port="3000"
export TF_VAR_log_retention_days="7"
export TF_VAR_docker_image_tag="latest"

# Run terraform with the provided arguments
terraform "$@" -var-file=coreapi.tfvars -compact-warnings
