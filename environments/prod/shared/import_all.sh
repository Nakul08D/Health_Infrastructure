#!/bin/bash
# Import script for existing prod shared infrastructure

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
TERRAFORM_WRAPPER="$PROJECT_ROOT/terraform.sh"

cd "$SCRIPT_DIR"

echo "=========================================="
echo "Importing Existing Prod Shared Resources"
echo "=========================================="
echo ""

# Import EIP data source (no import needed for data sources)
echo "Note: Data sources (aws_eip) don't need to be imported"
echo ""

# Import NAT Gateway
echo "Importing NAT Gateway..."
$TERRAFORM_WRAPPER import -var-file=shared.tfvars 'aws_nat_gateway.shared[0]' nat-022f24980c0f9dd47

# Import Private Subnets
echo "Importing Private Subnets..."
$TERRAFORM_WRAPPER import -var-file=shared.tfvars 'aws_subnet.private["us-east-1a"]' subnet-0db1fbf00c2f90b42
$TERRAFORM_WRAPPER import -var-file=shared.tfvars 'aws_subnet.private["us-east-1b"]' subnet-07fa97dcd4afcde07
$TERRAFORM_WRAPPER import -var-file=shared.tfvars 'aws_subnet.private["us-east-1c"]' subnet-08327b76a63f2bfeb
$TERRAFORM_WRAPPER import -var-file=shared.tfvars 'aws_subnet.private["us-east-1d"]' subnet-099d5acb65e11f1b9
$TERRAFORM_WRAPPER import -var-file=shared.tfvars 'aws_subnet.private["us-east-1e"]' subnet-0938b9f19d621119e
$TERRAFORM_WRAPPER import -var-file=shared.tfvars 'aws_subnet.private["us-east-1f"]' subnet-05128f143f6a35e7a

# Import Private Route Table
echo "Importing Private Route Table..."
$TERRAFORM_WRAPPER import -var-file=shared.tfvars 'aws_route_table.private[0]' rtb-01b3451dd943091ac

# Import Private Route (default route)
echo "Importing Private Route..."
$TERRAFORM_WRAPPER import -var-file=shared.tfvars 'aws_route.private_default[0]' rtb-01b3451dd943091ac_0.0.0.0/0

# Import Route Table Associations
echo "Importing Route Table Associations..."
$TERRAFORM_WRAPPER import -var-file=shared.tfvars 'aws_route_table_association.private_assoc["us-east-1a"]' subnet-0db1fbf00c2f90b42/rtb-01b3451dd943091ac
$TERRAFORM_WRAPPER import -var-file=shared.tfvars 'aws_route_table_association.private_assoc["us-east-1b"]' subnet-07fa97dcd4afcde07/rtb-01b3451dd943091ac
$TERRAFORM_WRAPPER import -var-file=shared.tfvars 'aws_route_table_association.private_assoc["us-east-1c"]' subnet-08327b76a63f2bfeb/rtb-01b3451dd943091ac
$TERRAFORM_WRAPPER import -var-file=shared.tfvars 'aws_route_table_association.private_assoc["us-east-1d"]' subnet-099d5acb65e11f1b9/rtb-01b3451dd943091ac
$TERRAFORM_WRAPPER import -var-file=shared.tfvars 'aws_route_table_association.private_assoc["us-east-1e"]' subnet-0938b9f19d621119e/rtb-01b3451dd943091ac
$TERRAFORM_WRAPPER import -var-file=shared.tfvars 'aws_route_table_association.private_assoc["us-east-1f"]' subnet-05128f143f6a35e7a/rtb-01b3451dd943091ac

# Import IAM Role (if it doesn't exist, this will fail - that's okay)
echo "Importing ECS Task Execution Role..."
$TERRAFORM_WRAPPER import -var-file=shared.tfvars aws_iam_role.ecs_task_execution_role ecsTaskExecutionRole-prod || echo "IAM Role doesn't exist yet, will be created"

# Import S3 Bucket: qhs-xfer-prod
echo ""
echo "Importing qhs-xfer-prod S3 Bucket..."
$TERRAFORM_WRAPPER import -var-file=shared.tfvars aws_s3_bucket.qhs_xfer_prod qhs-xfer-prod

echo "Importing qhs-xfer-prod Public Access Block..."
$TERRAFORM_WRAPPER import -var-file=shared.tfvars aws_s3_bucket_public_access_block.qhs_xfer_prod qhs-xfer-prod

echo "Importing qhs-xfer-prod Server-Side Encryption..."
$TERRAFORM_WRAPPER import -var-file=shared.tfvars aws_s3_bucket_server_side_encryption_configuration.qhs_xfer_prod qhs-xfer-prod

echo "Importing qhs-xfer-prod Bucket Policy..."
$TERRAFORM_WRAPPER import -var-file=shared.tfvars aws_s3_bucket_policy.qhs_xfer_prod_public_pdf qhs-xfer-prod

# Import Account-level public access block (only run once per account)
echo "Importing S3 Account Public Access Block..."
$TERRAFORM_WRAPPER import -var-file=shared.tfvars aws_s3_account_public_access_block.prod 529088256236 || echo "Account public access block may already be managed elsewhere"

echo ""
echo "=========================================="
echo "Import Complete!"
echo "=========================================="
echo ""
echo "Next steps:"
echo "1. Run: terraform plan -var-file=shared.tfvars"
echo "2. Review the changes"
echo "3. Run: terraform apply -var-file=shared.tfvars"
