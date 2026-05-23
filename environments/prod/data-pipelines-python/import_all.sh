#!/bin/bash
set -e

# Import existing AWS resources for data-pipelines-python (prod)
# Requires AWS CLI + jq installed and matching names in tfvars file.

TFVARS_FILE="data-pipelines-python.tfvars"
REGION=$(grep '^aws_region' "$TFVARS_FILE" | awk -F '"' '{print $2}')
CLUSTER_NAME=$(grep '^ecs_cluster_name' "$TFVARS_FILE" | awk -F '"' '{print $2}')
SERVICE_NAME=$(grep '^ecs_service_name' "$TFVARS_FILE" | awk -F '"' '{print $2}')
TASK_FAMILY=$(grep '^ecs_task_family' "$TFVARS_FILE" | awk -F '"' '{print $2}')
ECR_REPO=$(grep '^ecr_repository_name' "$TFVARS_FILE" | awk -F '"' '{print $2}')
EXEC_ROLE=$(grep '^task_execution_role_name' "$TFVARS_FILE" | awk -F '"' '{print $2}')
TASK_ROLE=$(grep '^task_role_name' "$TFVARS_FILE" | awk -F '"' '{print $2}')
ALB_NAME=$(grep '^alb_name' "$TFVARS_FILE" | awk -F '"' '{print $2}')
TG_NAME=$(grep '^target_group_name' "$TFVARS_FILE" | awk -F '"' '{print $2}')
LOG_GROUP="/ecs/${TASK_FAMILY}"

if [ ! -f "$TFVARS_FILE" ]; then
  echo "Missing $TFVARS_FILE. Create it from the example first." >&2
  exit 1
fi

echo "Using region: $REGION"

# Verify credentials
aws sts get-caller-identity >/dev/null || { echo "AWS credentials not loaded"; exit 1; }

echo "--- Importing ECR Repository ---"
../../../terraform.sh import -var-file="$TFVARS_FILE" aws_ecr_repository.main "$ECR_REPO" || true

echo "--- Importing CloudWatch Log Group ---"
../../../terraform.sh import -var-file="$TFVARS_FILE" aws_cloudwatch_log_group.main "$LOG_GROUP" || true

echo "--- Importing IAM Roles (Execution & Task) ---"
../../../terraform.sh import -var-file="$TFVARS_FILE" aws_iam_role.ecs_task_execution_role "$EXEC_ROLE" || true
../../../terraform.sh import -var-file="$TFVARS_FILE" aws_iam_role.ecs_task_role "$TASK_ROLE" || true

echo "--- Importing ECS Cluster ---"
CLUSTER_ARN=$(aws ecs describe-clusters --clusters "$CLUSTER_NAME" --region "$REGION" --query 'clusters[0].clusterArn' --output text 2>/dev/null || echo "")
[ -n "$CLUSTER_ARN" ] && ../../../terraform.sh import -var-file="$TFVARS_FILE" aws_ecs_cluster.main "$CLUSTER_ARN" || echo "Cluster not found: $CLUSTER_NAME"

echo "--- Importing Task Definition ---"
TASK_DEF_ARN=$(aws ecs describe-task-definition --task-definition "$TASK_FAMILY" --region "$REGION" --query 'taskDefinition.taskDefinitionArn' --output text 2>/dev/null || echo "")
[ -n "$TASK_DEF_ARN" ] && ../../../terraform.sh import -var-file="$TFVARS_FILE" aws_ecs_task_definition.main "$TASK_DEF_ARN" || echo "Task definition not found: $TASK_FAMILY"

echo "--- Importing ECS Service ---"
../../../terraform.sh import -var-file="$TFVARS_FILE" aws_ecs_service.main "$CLUSTER_NAME/$SERVICE_NAME" || true

echo "--- Importing ALB & Target Group ---"
# Discover ALB ARN by name
ALB_ARN=$(aws elbv2 describe-load-balancers --names "$ALB_NAME" --region "$REGION" --query 'LoadBalancers[0].LoadBalancerArn' --output text 2>/dev/null || echo "")
[ -n "$ALB_ARN" ] && ../../../terraform.sh import -var-file="$TFVARS_FILE" aws_lb.main "$ALB_ARN" || echo "ALB not found: $ALB_NAME"

TG_ARN=$(aws elbv2 describe-target-groups --names "$TG_NAME" --region "$REGION" --query 'TargetGroups[0].TargetGroupArn' --output text 2>/dev/null || echo "")
[ -n "$TG_ARN" ] && ../../../terraform.sh import -var-file="$TFVARS_FILE" aws_lb_target_group.main "$TG_ARN" || echo "Target group not found: $TG_NAME"

# Listener (HTTP 80 only – app does not use HTTPS)
if [ -n "$ALB_ARN" ]; then
  LISTENER_HTTP=$(aws elbv2 describe-listeners --load-balancer-arn "$ALB_ARN" --region "$REGION" --query 'Listeners[?Port==`80`].ListenerArn' --output text 2>/dev/null || echo "")
  [ -n "$LISTENER_HTTP" ] && ../../../terraform.sh import -var-file="$TFVARS_FILE" aws_lb_listener.http "$LISTENER_HTTP" || echo "HTTP listener not found"
fi

echo "--- Importing ALB Security Group ---"
# Security group discovered via load balancer details
if [ -n "$ALB_ARN" ]; then
  SG_ID=$(aws elbv2 describe-load-balancers --load-balancer-arns "$ALB_ARN" --region "$REGION" --query 'LoadBalancers[0].SecurityGroups[0]' --output text 2>/dev/null || echo "")
  [ -n "$SG_ID" ] && ../../../terraform.sh import -var-file="$TFVARS_FILE" aws_security_group.alb "$SG_ID" || echo "Security group not found attached to ALB"
fi

echo "--- Import Completed ---"
echo "Run: ../../../terraform.sh plan -var-file=$TFVARS_FILE"
