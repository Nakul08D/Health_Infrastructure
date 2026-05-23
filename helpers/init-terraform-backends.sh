#!/usr/bin/env bash
set -euo pipefail

# Initializes Terraform backends for all dev components, verifying S3 bucket and DynamoDB table.
# Usage: ./helpers/init-terraform-backends.sh
# Optional env overrides: TF_BUCKET, TF_REGION, TF_DDB_TABLE

TF_BUCKET=${TF_BUCKET:-terraform-state-bucket-dev1925}
TF_REGION=${TF_REGION:-us-east-2}
TF_DDB_TABLE=${TF_DDB_TABLE:-terraform-locks-dev}

COMPONENT_DIRS=(
  "environments/dev/shared"
  "environments/dev/coreapi"
  "environments/dev/data-pipelines-python"
  "environments/dev/directory-web"
)

check_dependencies() {
  command -v aws >/dev/null 2>&1 || { echo "Error: aws CLI not found."; exit 1; }
  command -v terraform >/dev/null 2>&1 || { echo "Error: terraform not found."; exit 1; }
}

check_bucket() {
  echo "Checking S3 bucket: ${TF_BUCKET} in ${TF_REGION}"
  if ! aws s3api head-bucket --bucket "${TF_BUCKET}" 2>/dev/null; then
    echo "Error: S3 bucket '${TF_BUCKET}' not accessible. Ensure it exists and your credentials/region are correct."
    exit 1;
  fi
}

check_dynamodb() {
  echo "Checking DynamoDB table: ${TF_DDB_TABLE} in ${TF_REGION}"
  if ! aws dynamodb describe-table --table-name "${TF_DDB_TABLE}" --region "${TF_REGION}" >/dev/null 2>&1; then
    echo "Error: DynamoDB table '${TF_DDB_TABLE}' not found in region '${TF_REGION}'."
    exit 1
  fi
}

init_component() {
  local dir="$1"
  echo "\nInitializing backend in: ${dir}"
  pushd "$dir" >/dev/null
  terraform init -reconfigure
  popd >/dev/null
}

migrate_component_state() {
  local dir="$1"
  echo "\nMigrating local state to remote (if applicable) in: ${dir}"
  pushd "$dir" >/dev/null
  terraform init -migrate-state || true
  popd >/dev/null
}

main() {
  check_dependencies
  check_bucket
  check_dynamodb

  echo "\nRunning backend reconfigure across components..."
  for c in "${COMPONENT_DIRS[@]}"; do
    init_component "$c"
  done

  echo "\nAttempting state migration where needed..."
  for c in "${COMPONENT_DIRS[@]}"; do
    migrate_component_state "$c"
  done

  echo "\nDone. You can verify remote state with: 'terraform state pull' inside each component."
}

main "$@"
