#!/bin/bash
set -e

# Import script for coreapi-prod infrastructure
# This script imports existing AWS resources created by CloudFormation into Terraform state

TFVARS_FILE="coreapi.tfvars"
REGION="us-east-1"

echo "=========================================="
echo "CoreAPI Production Import Script"
echo "=========================================="
echo ""

if [ ! -f "$TFVARS_FILE" ]; then
  echo "ERROR: $TFVARS_FILE not found. Please create it from coreapi.tfvars.example"
  echo "Make sure to set db_password in the tfvars file or via environment variable"
  exit 1
fi

# Verify AWS credentials
echo "Verifying AWS credentials..."
if ! aws sts get-caller-identity --region "$REGION" >/dev/null 2>&1; then
  echo "ERROR: AWS credentials not configured. Run: source ../../../helpers/load-aws-creds.sh"
  exit 1
fi

echo "✓ AWS credentials verified"
echo ""

# Initialize Terraform
echo "Initializing Terraform..."
../../../terraform.sh init -backend-config=backend.tfvars
echo ""

echo "Starting import process..."
echo ""

# Import ECR Repository
echo "--- Importing ECR Repository ---"
../../../terraform.sh import -var-file="$TFVARS_FILE" \
  aws_ecr_repository.main \
  coreapi-updated-prod || echo "  (already imported or failed)"

# Import CloudWatch Log Group
echo "--- Importing CloudWatch Log Group ---"
../../../terraform.sh import -var-file="$TFVARS_FILE" \
  aws_cloudwatch_log_group.main \
  /ecs/coreapiupdatedprod || echo "  (already imported or failed)"

# Import RDS Instance
echo "--- Importing RDS Database Instance ---"
../../../terraform.sh import -var-file="$TFVARS_FILE" \
  aws_db_instance.main \
  coreapidb-prod || echo "  (already imported or failed)"

# Import Security Groups
echo "--- Importing Security Groups ---"

# ALB Security Group
SG_ALB="sg-0cd510cb63076f39c"
../../../terraform.sh import -var-file="$TFVARS_FILE" \
  aws_security_group.alb \
  "$SG_ALB" || echo "  (already imported or failed)"

# ECS Tasks Security Group (will be created new or you need to find the existing one)
echo "  Note: ECS tasks security group will be created new if not found"

# RDS Security Group
SG_RDS="sg-0ec25870a41a94e86"
../../../terraform.sh import -var-file="$TFVARS_FILE" \
  aws_security_group.rds \
  "$SG_RDS" || echo "  (already imported or failed)"

# Import Application Load Balancer
echo "--- Importing Application Load Balancer ---"
ALB_ARN="arn:aws:elasticloadbalancing:us-east-1:529088256236:loadbalancer/app/coreapi-alembic-prod/df6f162ab2825614"
../../../terraform.sh import -var-file="$TFVARS_FILE" \
  aws_lb.main \
  "$ALB_ARN" || echo "  (already imported or failed)"

# Import Target Group
echo "--- Importing Target Group ---"
TG_ARN="arn:aws:elasticloadbalancing:us-east-1:529088256236:targetgroup/coreapi-updated-alembic-prod/2e552400a4bd9cd7"
../../../terraform.sh import -var-file="$TFVARS_FILE" \
  aws_lb_target_group.main \
  "$TG_ARN" || echo "  (already imported or failed)"

# Import HTTP Listener
echo "--- Importing HTTP Listener ---"
LISTENER_HTTP_ARN="arn:aws:elasticloadbalancing:us-east-1:529088256236:listener/app/coreapi-alembic-prod/df6f162ab2825614/df9cefdce2bb2de4"
../../../terraform.sh import -var-file="$TFVARS_FILE" \
  aws_lb_listener.http \
  "$LISTENER_HTTP_ARN" || echo "  (already imported or failed)"

# Import HTTPS Listener
echo "--- Importing HTTPS Listener ---"
LISTENER_HTTPS_ARN="arn:aws:elasticloadbalancing:us-east-1:529088256236:listener/app/coreapi-alembic-prod/df6f162ab2825614/8b62a9c9fb59d8ed"
../../../terraform.sh import -var-file="$TFVARS_FILE" \
  aws_lb_listener.https \
  "$LISTENER_HTTPS_ARN" || echo "  (already imported or failed)"

# Import ECS Cluster
echo "--- Importing ECS Cluster ---"
CLUSTER_ARN="arn:aws:ecs:us-east-1:529088256236:cluster/coreapi-alembic-prod"
../../../terraform.sh import -var-file="$TFVARS_FILE" \
  aws_ecs_cluster.main \
  "$CLUSTER_ARN" || echo "  (already imported or failed)"

# Import ECS Task Definition
echo "--- Importing ECS Task Definition ---"
TASK_DEF_ARN="arn:aws:ecs:us-east-1:529088256236:task-definition/coreapiupdatedprod:5"
../../../terraform.sh import -var-file="$TFVARS_FILE" \
  aws_ecs_task_definition.main \
  "$TASK_DEF_ARN" || echo "  (already imported or failed)"

# Import ECS Service
echo "--- Importing ECS Service ---"
../../../terraform.sh import -var-file="$TFVARS_FILE" \
  aws_ecs_service.main \
  "coreapi-alembic-prod/coreapi-alembic-prod" || echo "  (already imported or failed)"

echo ""
echo "=========================================="
echo "Import process complete!"
echo "=========================================="
echo ""
echo "Next steps:"
echo "1. Review the state: terraform state list"
echo "2. Run terraform plan to see what changes are needed"
echo "3. Adjust main.tf to match existing configuration if needed"
echo ""
echo "Note: The task definition and service will show changes due to:"
echo "  - Container definitions (environment variables, etc.)"
echo "  - Task definition revisions"
echo "  - Service configurations"
echo ""
echo "Run: ../../../terraform.sh plan -var-file=$TFVARS_FILE"
echo ""
