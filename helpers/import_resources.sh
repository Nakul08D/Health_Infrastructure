#!/bin/bash

# Import script for existing AWS infrastructure into Terraform
# Run this after authenticating with AWS

set -e

REGION="us-east-2"
ACCOUNT_ID="529088256236"

echo "=================================="
echo "Discovering existing AWS resources"
echo "=================================="

# 1. ECR Repository
echo -e "\n1. Checking ECR Repository: coreapi"
ECR_REPO=$(aws ecr describe-repositories --repository-names coreapi --region $REGION 2>/dev/null || echo "NOT_FOUND")
if [ "$ECR_REPO" != "NOT_FOUND" ]; then
    echo "   ✓ Found ECR repository: coreapi"
    echo "   Import command: terraform import aws_ecr_repository.main coreapi"
else
    echo "   ✗ ECR repository not found"
fi

# 2. ECR Lifecycle Policy
echo -e "\n2. Checking ECR Lifecycle Policy"
ECR_POLICY=$(aws ecr get-lifecycle-policy --repository-name coreapi --region $REGION 2>/dev/null || echo "NOT_FOUND")
if [ "$ECR_POLICY" != "NOT_FOUND" ]; then
    echo "   ✓ Found ECR lifecycle policy"
    echo "   Import command: terraform import aws_ecr_lifecycle_policy.main coreapi"
else
    echo "   ✗ ECR lifecycle policy not found"
fi

# 3. CloudWatch Log Group
echo -e "\n3. Checking CloudWatch Log Group: /ecs/coreapi-dev"
LOG_GROUP=$(aws logs describe-log-groups --log-group-name-prefix "/ecs/coreapi-dev" --region $REGION 2>/dev/null || echo "NOT_FOUND")
if [ "$LOG_GROUP" != "NOT_FOUND" ]; then
    echo "   ✓ Found log group: /ecs/coreapi-dev"
    echo "   Import command: terraform import aws_cloudwatch_log_group.main /ecs/coreapi-dev"
else
    echo "   ✗ Log group not found"
fi

# 4. IAM Role - ECS Task Execution Role
echo -e "\n4. Checking IAM Role: ecsTaskExecutionRole"
EXEC_ROLE=$(aws iam get-role --role-name ecsTaskExecutionRole --region $REGION 2>/dev/null || echo "NOT_FOUND")
if [ "$EXEC_ROLE" != "NOT_FOUND" ]; then
    echo "   ✓ Found IAM role: ecsTaskExecutionRole"
    echo "   Import command: terraform import aws_iam_role.ecs_task_execution_role ecsTaskExecutionRole"
else
    echo "   ✗ IAM role not found"
fi

# 5. IAM Role Policy Attachment - ECS Task Execution
echo -e "\n5. Checking IAM Role Policy Attachment for Task Execution"
EXEC_POLICY_ATTACH=$(aws iam list-attached-role-policies --role-name ecsTaskExecutionRole --region $REGION 2>/dev/null || echo "NOT_FOUND")
if [ "$EXEC_POLICY_ATTACH" != "NOT_FOUND" ]; then
    echo "   ✓ Found policy attachments"
    echo "   Import command: terraform import aws_iam_role_policy_attachment.ecs_task_execution_role_policy ecsTaskExecutionRole/arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
else
    echo "   ✗ Policy attachments not found"
fi

# 6. IAM Role Policy - Secrets Manager (inline)
echo -e "\n6. Checking IAM Role Policy: dev-ecs-secrets-policy"
SECRETS_POLICY=$(aws iam get-role-policy --role-name dev-ecsTaskExecutionRole --policy-name dev-ecs-secrets-policy --region $REGION 2>/dev/null || echo "NOT_FOUND")
if [ "$SECRETS_POLICY" != "NOT_FOUND" ]; then
    echo "   ✓ Found inline policy: dev-ecs-secrets-policy"
    echo "   Import command: terraform import aws_iam_role_policy.ecs_task_execution_secrets_policy dev-ecsTaskExecutionRole:dev-ecs-secrets-policy"
else
    echo "   ✗ Inline policy not found"
fi

# 7. IAM Role - ECS Task Role
echo -e "\n7. Checking IAM Role: dev-ecsTaskRole"
TASK_ROLE=$(aws iam get-role --role-name dev-ecsTaskRole --region $REGION 2>/dev/null || echo "NOT_FOUND")
if [ "$TASK_ROLE" != "NOT_FOUND" ]; then
    echo "   ✓ Found IAM role: dev-ecsTaskRole"
    echo "   Import command: terraform import aws_iam_role.ecs_task_role dev-ecsTaskRole"
else
    echo "   ✗ IAM role not found"
fi

# 8. IAM Role Policy - Task Policy (inline)
echo -e "\n8. Checking IAM Role Policy: dev-ecs-task-policy"
TASK_POLICY=$(aws iam get-role-policy --role-name dev-ecsTaskRole --policy-name dev-ecs-task-policy --region $REGION 2>/dev/null || echo "NOT_FOUND")
if [ "$TASK_POLICY" != "NOT_FOUND" ]; then
    echo "   ✓ Found inline policy: dev-ecs-task-policy"
    echo "   Import command: terraform import aws_iam_role_policy.ecs_task_role_policy dev-ecsTaskRole:dev-ecs-task-policy"
else
    echo "   ✗ Inline policy not found"
fi

# 9. ECS Cluster
echo -e "\n9. Checking ECS Cluster: CoreApi-Dev"
CLUSTER=$(aws ecs describe-clusters --clusters CoreApi-Dev --region $REGION 2>/dev/null || echo "NOT_FOUND")
if [ "$CLUSTER" != "NOT_FOUND" ]; then
    CLUSTER_ARN=$(echo $CLUSTER | jq -r '.clusters[0].clusterArn')
    echo "   ✓ Found ECS cluster: CoreApi-Dev"
    echo "   Import command: terraform import aws_ecs_cluster.main $CLUSTER_ARN"
else
    echo "   ✗ ECS cluster not found"
fi

# 10. ECS Task Definition
echo -e "\n10. Checking ECS Task Definition: coreapi-dev"
TASK_DEF=$(aws ecs describe-task-definition --task-definition coreapi-dev --region $REGION 2>/dev/null || echo "NOT_FOUND")
if [ "$TASK_DEF" != "NOT_FOUND" ]; then
    TASK_DEF_ARN=$(echo $TASK_DEF | jq -r '.taskDefinition.taskDefinitionArn')
    echo "   ✓ Found task definition: $TASK_DEF_ARN"
    echo "   Import command: terraform import aws_ecs_task_definition.main $TASK_DEF_ARN"
else
    echo "   ✗ Task definition not found"
fi

# 11. ECS Service
echo -e "\n11. Checking ECS Service: coreapi-dev-service"
SERVICE=$(aws ecs describe-services --cluster CoreApi-Dev --services coreapi-dev-service --region $REGION 2>/dev/null || echo "NOT_FOUND")
if [ "$SERVICE" != "NOT_FOUND" ]; then
    SERVICE_ARN=$(echo $SERVICE | jq -r '.services[0].serviceArn')
    echo "   ✓ Found ECS service: coreapi-dev-service"
    echo "   Import command: terraform import aws_ecs_service.main CoreApi-Dev/coreapi-dev-service"
else
    echo "   ✗ ECS service not found"
fi

echo -e "\n=================================="
echo "Resource discovery complete!"
echo "=================================="
echo -e "\nTo import all resources, run the import commands listed above."
echo "Or use the import_all.sh script that will be generated."

# Generate import script
cat > import_all.sh << 'EOF'
#!/bin/bash
set -e
cd /home/hllywluis/Clones/infrastructure/environments/dev/coreapi

echo "Starting import of AWS resources into Terraform..."

# Import ECR Repository
echo "Importing ECR repository..."
terraform import -var-file=coreapi.tfvars aws_ecr_repository.main coreapi || true

# Import ECR Lifecycle Policy
echo "Importing ECR lifecycle policy..."
terraform import -var-file=coreapi.tfvars aws_ecr_lifecycle_policy.main coreapi || true

# Import CloudWatch Log Group
echo "Importing CloudWatch log group..."
terraform import -var-file=coreapi.tfvars aws_cloudwatch_log_group.main /ecs/coreapi-dev || true

# Import IAM Role - Task Execution
echo "Importing IAM task execution role..."
terraform import -var-file=coreapi.tfvars aws_iam_role.ecs_task_execution_role dev-ecsTaskExecutionRole || true

# Import IAM Role Policy Attachment
echo "Importing IAM role policy attachment..."
terraform import -var-file=coreapi.tfvars aws_iam_role_policy_attachment.ecs_task_execution_role_policy dev-ecsTaskExecutionRole/arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy || true

# Import IAM Role Policy - Secrets
echo "Importing IAM secrets policy..."
terraform import -var-file=coreapi.tfvars aws_iam_role_policy.ecs_task_execution_secrets_policy dev-ecsTaskExecutionRole:dev-ecs-secrets-policy || true

# Import IAM Role - Task Role
echo "Importing IAM task role..."
terraform import -var-file=coreapi.tfvars aws_iam_role.ecs_task_role dev-ecsTaskRole || true

# Import IAM Role Policy - Task Policy
echo "Importing IAM task policy..."
terraform import -var-file=coreapi.tfvars aws_iam_role_policy.ecs_task_role_policy dev-ecsTaskRole:dev-ecs-task-policy || true

# Import ECS Cluster
echo "Importing ECS cluster..."
CLUSTER_ARN=$(aws ecs describe-clusters --clusters CoreApi-Dev --region us-east-2 --query 'clusters[0].clusterArn' --output text)
terraform import -var-file=coreapi.tfvars aws_ecs_cluster.main "$CLUSTER_ARN" || true

# Import ECS Task Definition
echo "Importing ECS task definition..."
TASK_DEF_ARN=$(aws ecs describe-task-definition --task-definition coreapi-dev --region us-east-2 --query 'taskDefinition.taskDefinitionArn' --output text)
terraform import -var-file=coreapi.tfvars aws_ecs_task_definition.main "$TASK_DEF_ARN" || true

# Import ECS Service
echo "Importing ECS service..."
terraform import -var-file=coreapi.tfvars aws_ecs_service.main CoreApi-Dev/coreapi-dev-service || true

echo "Import complete! Run 'terraform plan' to verify."
EOF

chmod +x import_all.sh
echo -e "\n✓ Generated import_all.sh script"
