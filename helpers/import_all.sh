#!/bin/bash
set -e
cd /home/hllywluis/Clones/infrastructure/environments/dev/coreapi

# Export AWS credentials
eval $(aws configure export-credentials --format env)

# Set default values for all variables to prevent prompts during import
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

echo "Starting import of AWS resources into Terraform..."

# Function to safely import a resource - removes it first if already in state
safe_import() {
  local resource_address=$1
  local resource_id=$2
  local description=$3

  echo "$description"

  # Check if resource exists in state
  if terraform state show "$resource_address" &>/dev/null; then
    echo "  Resource already in state, removing first..."
    terraform state rm "$resource_address" || true
  fi

  # Import the resource
  terraform import -var-file=coreapi.tfvars "$resource_address" "$resource_id" || true
}

# Import ECR Repository
echo "Importing ECR repository..."
terraform import -var-file=coreapi.tfvars aws_ecr_repository.main coreapi || true

# Skip ECR Lifecycle Policy - doesn't exist
echo "Skipping ECR lifecycle policy (not found in AWS)..."

# Import CloudWatch Log Group
echo "Importing CloudWatch log group..."
terraform import -var-file=coreapi.tfvars aws_cloudwatch_log_group.main /ecs/coreapi-dev || true

# Import IAM Role - Task Execution
echo "Importing IAM task execution role..."
terraform import -var-file=coreapi.tfvars aws_iam_role.ecs_task_execution_role ecsTaskExecutionRole || true

# Import IAM Role Policy Attachment
echo "Importing IAM role policy attachment..."
terraform import -var-file=coreapi.tfvars aws_iam_role_policy_attachment.ecs_task_execution_role_policy ecsTaskExecutionRole/arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy || true

# Skip IAM Role - Task Role (doesn't exist)
echo "Skipping IAM task role (not found in AWS)..."

# Skip IAM Role Policy - Task Policy (doesn't exist)
echo "Skipping IAM task policy (not found in AWS)..."

# Import ECS Cluster
# Note: ECS cluster import uses the cluster name, not the ARN
safe_import "aws_ecs_cluster.main" "coreapi-Updated-dev" "Importing ECS cluster..."

# Import ECS Task Definition
TASK_DEF_ARN=$(aws ecs describe-task-definition --task-definition coreapi-dev --region us-east-2 --query 'taskDefinition.taskDefinitionArn' --output text)
safe_import "aws_ecs_task_definition.main" "$TASK_DEF_ARN" "Importing ECS task definition..."

# Import ECS Service
safe_import "aws_ecs_service.main" "coreapi-Updated-dev/Updated-coreapi-dev-service" "Importing ECS service..."

echo ""
echo "Import complete! Run 'terraform plan' to verify."
