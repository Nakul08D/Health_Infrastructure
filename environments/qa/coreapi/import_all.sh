#!/bin/bash
set -e

# Import existing AWS resources for coreapi (qa)
# Uses names from the tfvars file to avoid dev-era defaults.
# Requires AWS CLI + jq installed and matching names in tfvars file.

TFVARS_FILE="coreapi.tfvars"
REGION=$(grep '^aws_region' "$TFVARS_FILE" | awk -F '"' '{print $2}')
CLUSTER_NAME=$(grep '^ecs_cluster_name' "$TFVARS_FILE" | awk -F '"' '{print $2}')
SERVICE_NAME=$(grep '^ecs_service_name' "$TFVARS_FILE" | awk -F '"' '{print $2}')
TASK_FAMILY=$(grep '^ecs_task_family' "$TFVARS_FILE" | awk -F '"' '{print $2}')
ECR_REPO=$(grep '^ecr_repository_name' "$TFVARS_FILE" | awk -F '"' '{print $2}')
ALB_NAME=$(grep '^alb_name' "$TFVARS_FILE" | awk -F '"' '{print $2}')
TG_NAME=$(grep '^target_group_name' "$TFVARS_FILE" | awk -F '"' '{print $2}')
LOG_GROUP=$(grep '^log_group_name' "$TFVARS_FILE" | awk -F '"' '{print $2}')

if [ ! -f "$TFVARS_FILE" ]; then
  echo "Missing $TFVARS_FILE. Create it from the example first." >&2
  exit 1
fi

echo "Using region: $REGION"

# Verify credentials
aws sts get-caller-identity >/dev/null || { echo "AWS credentials not loaded"; exit 1; }

echo ""
echo "=========================================="
echo "Importing CoreAPI QA Resources"
echo "=========================================="
echo ""

echo "--- Importing ECR Repository ---"
../../../terraform.sh import -var-file="$TFVARS_FILE" aws_ecr_repository.main "$ECR_REPO" || true

echo ""
echo "--- Importing CloudWatch Log Group ---"
../../../terraform.sh import -var-file="$TFVARS_FILE" aws_cloudwatch_log_group.main "$LOG_GROUP" || true

echo ""
echo "--- Importing ECS Cluster ---"
CLUSTER_ARN=$(aws ecs describe-clusters --clusters "$CLUSTER_NAME" --region "$REGION" --query 'clusters[0].clusterArn' --output text 2>/dev/null || echo "")
if [ -n "$CLUSTER_ARN" ]; then
  echo "Found cluster: $CLUSTER_ARN"
  ../../../terraform.sh import -var-file="$TFVARS_FILE" aws_ecs_cluster.main "$CLUSTER_ARN" || true
else
  echo "Cluster not found: $CLUSTER_NAME"
fi

echo ""
echo "--- Importing Task Definition ---"
TASK_DEF_ARN=$(aws ecs describe-task-definition --task-definition "$TASK_FAMILY" --region "$REGION" --query 'taskDefinition.taskDefinitionArn' --output text 2>/dev/null || echo "")
if [ -n "$TASK_DEF_ARN" ]; then
  echo "Found task definition: $TASK_DEF_ARN"
  ../../../terraform.sh import -var-file="$TFVARS_FILE" aws_ecs_task_definition.main "$TASK_DEF_ARN" || true
else
  echo "Task definition not found: $TASK_FAMILY"
fi

echo ""
echo "--- Importing ECS Service ---"
../../../terraform.sh import -var-file="$TFVARS_FILE" aws_ecs_service.main "$CLUSTER_NAME/$SERVICE_NAME" || true

echo ""
echo "--- Importing ALB & Target Group ---"
# Discover ALB ARN by name
ALB_ARN=$(aws elbv2 describe-load-balancers --names "$ALB_NAME" --region "$REGION" --query 'LoadBalancers[0].LoadBalancerArn' --output text 2>/dev/null || echo "")
if [ -n "$ALB_ARN" ]; then
  echo "Found ALB: $ALB_ARN"
  ../../../terraform.sh import -var-file="$TFVARS_FILE" aws_lb.main "$ALB_ARN" || true
else
  echo "ALB not found: $ALB_NAME"
fi

TG_ARN=$(aws elbv2 describe-target-groups --names "$TG_NAME" --region "$REGION" --query 'TargetGroups[0].TargetGroupArn' --output text 2>/dev/null || echo "")
if [ -n "$TG_ARN" ]; then
  echo "Found target group: $TG_ARN"
  ../../../terraform.sh import -var-file="$TFVARS_FILE" aws_lb_target_group.main "$TG_ARN" || true
else
  echo "Target group not found: $TG_NAME"
fi

# Listener (HTTP and HTTPS)
if [ -n "$ALB_ARN" ]; then
  echo ""
  echo "--- Importing ALB Listeners ---"
  LISTENER_HTTP=$(aws elbv2 describe-listeners --load-balancer-arn "$ALB_ARN" --region "$REGION" --query 'Listeners[?Port==`80`].ListenerArn' --output text 2>/dev/null || echo "")
  if [ -n "$LISTENER_HTTP" ]; then
    echo "Found HTTP listener: $LISTENER_HTTP"
    ../../../terraform.sh import -var-file="$TFVARS_FILE" aws_lb_listener.http "$LISTENER_HTTP" || true
  else
    echo "HTTP listener not found"
  fi

  LISTENER_HTTPS=$(aws elbv2 describe-listeners --load-balancer-arn "$ALB_ARN" --region "$REGION" --query 'Listeners[?Port==`443`].ListenerArn' --output text 2>/dev/null || echo "")
  if [ -n "$LISTENER_HTTPS" ]; then
    echo "Found HTTPS listener: $LISTENER_HTTPS"
    ../../../terraform.sh import -var-file="$TFVARS_FILE" aws_lb_listener.https "$LISTENER_HTTPS" || true
  else
    echo "HTTPS listener not found"
  fi
fi

echo ""
echo "--- Importing ALB Security Group ---"
# Security group discovered via load balancer details
if [ -n "$ALB_ARN" ]; then
  SG_ID=$(aws elbv2 describe-load-balancers --load-balancer-arns "$ALB_ARN" --region "$REGION" --query 'LoadBalancers[0].SecurityGroups[0]' --output text 2>/dev/null || echo "")
  if [ -n "$SG_ID" ]; then
    echo "Found ALB security group: $SG_ID"
    ../../../terraform.sh import -var-file="$TFVARS_FILE" aws_security_group.alb "$SG_ID" || true
  else
    echo "Security group not found attached to ALB"
  fi
fi

echo ""
echo "=========================================="
echo "Import Completed"
echo "=========================================="
echo ""
echo "Next steps:"
echo "1. Review the imported state: ../../../terraform.sh state list"
echo "2. Run a plan to see if anything needs adjustment:"
echo "   ../../../terraform.sh plan -var-file=$TFVARS_FILE"
echo "3. Update variable values in coreapi.tfvars as needed"
echo "4. Apply changes when ready"
echo ""
