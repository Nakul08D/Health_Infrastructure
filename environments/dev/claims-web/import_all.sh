#!/bin/bash

# Import script for existing Claims Web AWS resources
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
TFVARS_FILE="claims-web.tfvars"

# Parse command line arguments
if [ $# -gt 0 ]; then
    TFVARS_FILE="$1"
fi

echo -e "${GREEN}=== Claims Web Infrastructure Import Script ===${NC}"
echo ""
echo -e "${YELLOW}Using tfvars file: ${TFVARS_FILE}${NC}"

# Check if tfvars file exists
if [ ! -f "$TFVARS_FILE" ]; then
    echo -e "${RED}✗ Error: tfvars file '${TFVARS_FILE}' not found${NC}"
    echo -e "${YELLOW}Usage: $0 [tfvars-file]${NC}"
    echo -e "${YELLOW}Example: $0 claims-web.tfvars${NC}"
    exit 1
fi

# Variables - update these to match your AWS resources
AWS_REGION="us-east-2"
AWS_ACCOUNT_ID="529088256236"
CLUSTER_NAME="claims-web-dev"
SERVICE_NAME="claims-web-dev"
TASK_FAMILY="claims-web-dev"
ALB_NAME="claims-web-dev"
TARGET_GROUP_NAME="claims-web-dev-TG"
ECR_REPO_NAME="claims-web-dev"
LOG_GROUP_NAME="/ecs/claims-web-dev"
ALB_SG_NAME="claims-web-dev-alb"
VPC_ID="vpc-00c06bd76378f5310"

echo -e "${YELLOW}This script will import existing AWS resources for claims-web-dev${NC}"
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

# Get Target Group ARN
echo -e "\n${GREEN}Fetching Target Group ARN...${NC}"
TG_ARN=$(aws elbv2 describe-target-groups \
    --region "$AWS_REGION" \
    --names "$TARGET_GROUP_NAME" \
    --query 'TargetGroups[0].TargetGroupArn' \
    --output text 2>/dev/null || echo "")

if [ -z "$TG_ARN" ] || [ "$TG_ARN" = "None" ]; then
    echo -e "${RED}✗ Could not find Target Group: ${TARGET_GROUP_NAME}${NC}"
else
    echo -e "${GREEN}Found Target Group ARN: ${TG_ARN}${NC}"
fi

# Get ALB Security Group ID
echo -e "\n${GREEN}Fetching ALB Security Group ID...${NC}"
ALB_SG_ID=$(aws ec2 describe-security-groups \
    --region "$AWS_REGION" \
    --filters "Name=group-name,Values=${ALB_SG_NAME}" "Name=vpc-id,Values=${VPC_ID}" \
    --query 'SecurityGroups[0].GroupId' \
    --output text 2>/dev/null || echo "")

if [ -z "$ALB_SG_ID" ] || [ "$ALB_SG_ID" = "None" ]; then
    echo -e "${YELLOW}⚠ Could not find Security Group: ${ALB_SG_NAME}${NC}"
else
    echo -e "${GREEN}Found ALB Security Group ID: ${ALB_SG_ID}${NC}"
fi

# Get HTTP Listener ARN
if [ ! -z "$ALB_ARN" ] && [ "$ALB_ARN" != "None" ]; then
    echo -e "\n${GREEN}Fetching HTTP Listener ARN...${NC}"
    HTTP_LISTENER_ARN=$(aws elbv2 describe-listeners \
        --region "$AWS_REGION" \
        --load-balancer-arn "$ALB_ARN" \
        --query 'Listeners[?Port==`80`].ListenerArn' \
        --output text 2>/dev/null || echo "")

    if [ -z "$HTTP_LISTENER_ARN" ] || [ "$HTTP_LISTENER_ARN" = "None" ]; then
        echo -e "${YELLOW}⚠ Could not find HTTP Listener${NC}"
    else
        echo -e "${GREEN}Found HTTP Listener ARN: ${HTTP_LISTENER_ARN}${NC}"
    fi

    # Get HTTPS Listener ARN
    echo -e "\n${GREEN}Fetching HTTPS Listener ARN...${NC}"
    HTTPS_LISTENER_ARN=$(aws elbv2 describe-listeners \
        --region "$AWS_REGION" \
        --load-balancer-arn "$ALB_ARN" \
        --query 'Listeners[?Port==`443`].ListenerArn' \
        --output text 2>/dev/null || echo "")

    if [ -z "$HTTPS_LISTENER_ARN" ] || [ "$HTTPS_LISTENER_ARN" = "None" ]; then
        echo -e "${YELLOW}⚠ Could not find HTTPS Listener${NC}"
    else
        echo -e "${GREEN}Found HTTPS Listener ARN: ${HTTPS_LISTENER_ARN}${NC}"
    fi
fi

echo -e "\n${GREEN}=== Starting Import Process ===${NC}\n"

# Import ECR Repository
import_resource "aws_ecr_repository.main" "$ECR_REPO_NAME" "ECR Repository"

# Import CloudWatch Log Group
import_resource "aws_cloudwatch_log_group.main" "$LOG_GROUP_NAME" "CloudWatch Log Group"

# Import ECS Cluster
import_resource "aws_ecs_cluster.main" "$CLUSTER_NAME" "ECS Cluster"

# Import ALB Security Group
if [ ! -z "$ALB_SG_ID" ] && [ "$ALB_SG_ID" != "None" ]; then
    import_resource "aws_security_group.alb" "$ALB_SG_ID" "ALB Security Group"
fi

# Import ALB
if [ ! -z "$ALB_ARN" ] && [ "$ALB_ARN" != "None" ]; then
    import_resource "aws_lb.main" "$ALB_ARN" "Application Load Balancer"
fi

# Import Target Group
if [ ! -z "$TG_ARN" ] && [ "$TG_ARN" != "None" ]; then
    import_resource "aws_lb_target_group.main" "$TG_ARN" "Target Group"
fi

# Import HTTP Listener
if [ ! -z "$HTTP_LISTENER_ARN" ] && [ "$HTTP_LISTENER_ARN" != "None" ]; then
    import_resource "aws_lb_listener.http" "$HTTP_LISTENER_ARN" "HTTP Listener"
fi

# Import HTTPS Listener
if [ ! -z "$HTTPS_LISTENER_ARN" ] && [ "$HTTPS_LISTENER_ARN" != "None" ]; then
    import_resource "aws_lb_listener.https" "$HTTPS_LISTENER_ARN" "HTTPS Listener"
fi

# Import ECS Task Definition (latest revision)
echo -e "\n${GREEN}Fetching latest task definition revision...${NC}"
LATEST_TASK_DEF=$(aws ecs describe-task-definition \
    --region "$AWS_REGION" \
    --task-definition "$TASK_FAMILY" \
    --query 'taskDefinition.taskDefinitionArn' \
    --output text 2>/dev/null || echo "")

if [ -z "$LATEST_TASK_DEF" ] || [ "$LATEST_TASK_DEF" = "None" ]; then
    echo -e "${YELLOW}⚠ Could not find task definition: ${TASK_FAMILY}${NC}"
else
    echo -e "${GREEN}Found Task Definition: ${LATEST_TASK_DEF}${NC}"
    import_resource "aws_ecs_task_definition.main" "$LATEST_TASK_DEF" "ECS Task Definition"
fi

# Import ECS Service
import_resource "aws_ecs_service.main" "${CLUSTER_NAME}/${SERVICE_NAME}" "ECS Service"

echo -e "\n${GREEN}=== Import Complete ===${NC}"
echo -e "${YELLOW}Note: Some resources may not have been imported if they don't exist yet.${NC}"
echo -e "${YELLOW}Review the output above and run 'terraform plan' to see the differences.${NC}"
echo ""
echo -e "${GREEN}Next steps:${NC}"
echo -e "1. Run: ${TERRAFORM_WRAPPER} plan -var-file=${TFVARS_FILE}"
echo -e "2. Review the plan carefully"
echo -e "3. Run: ${TERRAFORM_WRAPPER} apply -var-file=${TFVARS_FILE}"
echo ""
