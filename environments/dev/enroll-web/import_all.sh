#!/bin/bash

# Import script for existing Enroll Web AWS resources
# Run this script before terraform apply to import existing infrastructure

set -e

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Path to terraform wrapper
TERRAFORM_WRAPPER="../../../terraform.sh"

# Default tfvars file
TFVARS_FILE="enroll-web.tfvars"

# Parse command line arguments
if [ $# -gt 0 ]; then
    TFVARS_FILE="$1"
fi

echo -e "${GREEN}=== Enroll Web Infrastructure Import Script ===${NC}"
echo ""
echo -e "${YELLOW}Using tfvars file: ${TFVARS_FILE}${NC}"

# Check if tfvars file exists
if [ ! -f "$TFVARS_FILE" ]; then
    echo -e "${RED}✗ Error: tfvars file '${TFVARS_FILE}' not found${NC}"
    echo -e "${YELLOW}Usage: $0 [tfvars-file]${NC}"
    echo -e "${YELLOW}Example: $0 enroll-web.tfvars${NC}"
    exit 1
fi

# Variables - update these to match your AWS resources
AWS_REGION="us-east-2"
AWS_ACCOUNT_ID="529088256236"
CLUSTER_NAME="enroll-web-dev"
SERVICE_NAME_FRONTEND="enroll-web-dev"
SERVICE_NAME_API="enroll-web-dev-api"
TASK_FAMILY="enroll-web-dev"
ALB_NAME="enroll-web-dev"
TARGET_GROUP_NAME_FRONTEND="enroll-web-tg"
TARGET_GROUP_NAME_API="enroll-web-dev-api"
ECR_REPO_NAME="enroll-web-dev"
LOG_GROUP_NAME="/ecs/enroll-web-dev"
ALB_SG_NAME="enroll-web-alb"
VPC_ID="vpc-00c06bd76378f5310"

echo -e "${YELLOW}This script will import existing AWS resources for enroll-web-dev${NC}"
echo -e "${YELLOW}Make sure you have run 'terraform init' first${NC}"
echo ""
read -p "Press enter to continue or Ctrl+C to cancel..."

# Function to import a resource
import_resource() {
    local resource_address=$1
    local resource_id=$2
    local resource_name=$3

    echo -e "\n${GREEN}Importing ${resource_name}...${NC}"
    if $TERRAFORM_WRAPPER import -var-file="$TFVARS_FILE" "$resource_address" "$resource_id" 2>/dev/null; then
        echo -e "${GREEN}✓ Successfully imported ${resource_name}${NC}"
        return 0
    else
        echo -e "${YELLOW}⚠ ${resource_name} may not exist or is already imported${NC}"
        return 1
    fi
}

# Get ALB ARN
echo -e "\n${GREEN}Fetching ALB ARN...${NC}"
ALB_ARN=$(aws elbv2 describe-load-balancers \
    --region "$AWS_REGION" \
    --names "$ALB_NAME" \
    --query 'LoadBalancers[0].LoadBalancerArn' \
    --output text 2>/dev/null || echo "")

if [ -z "$ALB_ARN" ] || [ "$ALB_ARN" = "None" ]; then
    echo -e "${RED}✗ Could not find ALB: ${ALB_NAME}${NC}"
else
    echo -e "${GREEN}Found ALB ARN: ${ALB_ARN}${NC}"
fi

# Get Frontend Target Group ARN
echo -e "\n${GREEN}Fetching Frontend Target Group ARN...${NC}"
TG_FRONTEND_ARN=$(aws elbv2 describe-target-groups \
    --region "$AWS_REGION" \
    --names "$TARGET_GROUP_NAME_FRONTEND" \
    --query 'TargetGroups[0].TargetGroupArn' \
    --output text 2>/dev/null || echo "")

if [ -z "$TG_FRONTEND_ARN" ] || [ "$TG_FRONTEND_ARN" = "None" ]; then
    echo -e "${RED}✗ Could not find Frontend Target Group: ${TARGET_GROUP_NAME_FRONTEND}${NC}"
else
    echo -e "${GREEN}Found Frontend Target Group ARN: ${TG_FRONTEND_ARN}${NC}"
fi

# Get API Target Group ARN
echo -e "\n${GREEN}Fetching API Target Group ARN...${NC}"
TG_API_ARN=$(aws elbv2 describe-target-groups \
    --region "$AWS_REGION" \
    --names "$TARGET_GROUP_NAME_API" \
    --query 'TargetGroups[0].TargetGroupArn' \
    --output text 2>/dev/null || echo "")

if [ -z "$TG_API_ARN" ] || [ "$TG_API_ARN" = "None" ]; then
    echo -e "${RED}✗ Could not find API Target Group: ${TARGET_GROUP_NAME_API}${NC}"
else
    echo -e "${GREEN}Found API Target Group ARN: ${TG_API_ARN}${NC}"
fi

# Get ALB Security Group ID
echo -e "\n${GREEN}Fetching ALB Security Group ID...${NC}"
ALB_SG_ID=$(aws ec2 describe-security-groups \
    --region "$AWS_REGION" \
    --filters "Name=group-name,Values=${ALB_SG_NAME}" "Name=vpc-id,Values=${VPC_ID}" \
    --query 'SecurityGroups[0].GroupId' \
    --output text 2>/dev/null || echo "")

if [ -z "$ALB_SG_ID" ] || [ "$ALB_SG_ID" = "None" ]; then
    echo -e "${RED}✗ Could not find ALB Security Group: ${ALB_SG_NAME}${NC}"
else
    echo -e "${GREEN}Found ALB Security Group ID: ${ALB_SG_ID}${NC}"
fi

# Get ECS Cluster ARN
echo -e "\n${GREEN}Fetching ECS Cluster ARN...${NC}"
CLUSTER_ARN=$(aws ecs describe-clusters \
    --region "$AWS_REGION" \
    --clusters "$CLUSTER_NAME" \
    --query 'clusters[0].clusterArn' \
    --output text 2>/dev/null || echo "")

if [ -z "$CLUSTER_ARN" ] || [ "$CLUSTER_ARN" = "None" ]; then
    echo -e "${RED}✗ Could not find ECS Cluster: ${CLUSTER_NAME}${NC}"
else
    echo -e "${GREEN}Found ECS Cluster ARN: ${CLUSTER_ARN}${NC}"
fi

# Get Task Definition ARN
echo -e "\n${GREEN}Fetching Task Definition ARN...${NC}"
TASK_DEF_ARN=$(aws ecs describe-task-definition \
    --region "$AWS_REGION" \
    --task-definition "$TASK_FAMILY" \
    --query 'taskDefinition.taskDefinitionArn' \
    --output text 2>/dev/null || echo "")

if [ -z "$TASK_DEF_ARN" ] || [ "$TASK_DEF_ARN" = "None" ]; then
    echo -e "${RED}✗ Could not find Task Definition: ${TASK_FAMILY}${NC}"
else
    echo -e "${GREEN}Found Task Definition ARN: ${TASK_DEF_ARN}${NC}"
fi

# Get Listener ARNs
echo -e "\n${GREEN}Fetching ALB Listeners...${NC}"
if [ -n "$ALB_ARN" ] && [ "$ALB_ARN" != "None" ]; then
    LISTENER_HTTP=$(aws elbv2 describe-listeners \
        --region "$AWS_REGION" \
        --load-balancer-arn "$ALB_ARN" \
        --query 'Listeners[?Port==`80`].ListenerArn' \
        --output text 2>/dev/null || echo "")

    LISTENER_HTTP_API=$(aws elbv2 describe-listeners \
        --region "$AWS_REGION" \
        --load-balancer-arn "$ALB_ARN" \
        --query 'Listeners[?Port==`81`].ListenerArn' \
        --output text 2>/dev/null || echo "")

    LISTENER_HTTPS=$(aws elbv2 describe-listeners \
        --region "$AWS_REGION" \
        --load-balancer-arn "$ALB_ARN" \
        --query 'Listeners[?Port==`443`].ListenerArn' \
        --output text 2>/dev/null || echo "")

    [ -n "$LISTENER_HTTP" ] && echo -e "${GREEN}Found HTTP Listener (80): ${LISTENER_HTTP}${NC}"
    [ -n "$LISTENER_HTTP_API" ] && echo -e "${GREEN}Found HTTP Listener (81): ${LISTENER_HTTP_API}${NC}"
    [ -n "$LISTENER_HTTPS" ] && echo -e "${GREEN}Found HTTPS Listener (443): ${LISTENER_HTTPS}${NC}"
fi

echo -e "\n${GREEN}====== Starting Resource Import ======${NC}\n"

# Import resources in order
import_resource "aws_ecr_repository.main" "$ECR_REPO_NAME" "ECR Repository"
import_resource "aws_cloudwatch_log_group.main" "$LOG_GROUP_NAME" "CloudWatch Log Group"

if [ -n "$CLUSTER_ARN" ] && [ "$CLUSTER_ARN" != "None" ]; then
    import_resource "aws_ecs_cluster.main" "$CLUSTER_ARN" "ECS Cluster"
fi

if [ -n "$ALB_SG_ID" ] && [ "$ALB_SG_ID" != "None" ]; then
    import_resource "aws_security_group.alb" "$ALB_SG_ID" "ALB Security Group"
fi

if [ -n "$ALB_ARN" ] && [ "$ALB_ARN" != "None" ]; then
    import_resource "aws_lb.main" "$ALB_ARN" "Application Load Balancer"
fi

if [ -n "$TG_FRONTEND_ARN" ] && [ "$TG_FRONTEND_ARN" != "None" ]; then
    import_resource "aws_lb_target_group.frontend" "$TG_FRONTEND_ARN" "Frontend Target Group"
fi

if [ -n "$TG_API_ARN" ] && [ "$TG_API_ARN" != "None" ]; then
    import_resource "aws_lb_target_group.api" "$TG_API_ARN" "API Target Group"
fi

if [ -n "$LISTENER_HTTP" ] && [ "$LISTENER_HTTP" != "None" ]; then
    import_resource "aws_lb_listener.http" "$LISTENER_HTTP" "HTTP Listener (Port 80)"
fi

if [ -n "$LISTENER_HTTP_API" ] && [ "$LISTENER_HTTP_API" != "None" ]; then
    import_resource "aws_lb_listener.http_api" "$LISTENER_HTTP_API" "HTTP Listener (Port 81)"
fi

if [ -n "$LISTENER_HTTPS" ] && [ "$LISTENER_HTTPS" != "None" ]; then
    import_resource "aws_lb_listener.https" "$LISTENER_HTTPS" "HTTPS Listener (Port 443)"
fi

if [ -n "$TASK_DEF_ARN" ] && [ "$TASK_DEF_ARN" != "None" ]; then
    import_resource "aws_ecs_task_definition.main" "$TASK_DEF_ARN" "ECS Task Definition"
fi

if [ -n "$CLUSTER_ARN" ] && [ "$CLUSTER_ARN" != "None" ]; then
    import_resource "aws_ecs_service.frontend" "${CLUSTER_NAME}/${SERVICE_NAME_FRONTEND}" "Frontend ECS Service"
    import_resource "aws_ecs_service.api" "${CLUSTER_NAME}/${SERVICE_NAME_API}" "API ECS Service"
fi

echo -e "\n${GREEN}====== Import Complete ======${NC}"
echo -e "${YELLOW}Next steps:${NC}"
echo -e "  1. Run: ${GREEN}$TERRAFORM_WRAPPER plan -var-file=$TFVARS_FILE${NC}"
echo -e "  2. Review the plan output"
echo -e "  3. If everything looks good: ${GREEN}$TERRAFORM_WRAPPER apply -var-file=$TFVARS_FILE${NC}"
echo ""
