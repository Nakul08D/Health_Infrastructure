"""
RDS Daily Sync Lambda Function
Copies production CoreAPI RDS database to QA environment daily.

Process:
1. Creates a snapshot of production RDS
2. Copies the snapshot from us-east-1 to us-west-1
3. Restores from the snapshot to the QA RDS instance (replacing existing data)
4. Deletes old snapshots and copies to clean up
"""

import boto3
import json
import os
from datetime import datetime, timedelta
import time

# Environment variables
PROD_RDS_IDENTIFIER = os.environ.get("PROD_RDS_IDENTIFIER", "coreapidb-prod")
PROD_RDS_REGION = os.environ.get("PROD_RDS_REGION", "us-east-1")
QA_RDS_IDENTIFIER = os.environ.get("QA_RDS_IDENTIFIER", "qualexa-coreapi-qa-db")
QA_RDS_REGION = os.environ.get("QA_RDS_REGION", "us-west-1")
AWS_ACCOUNT_ID = os.environ.get("AWS_ACCOUNT_ID")

# Create RDS clients for both regions
rds_prod = boto3.client("rds", region_name=PROD_RDS_REGION)
rds_qa = boto3.client("rds", region_name=QA_RDS_REGION)


def handler(event, context):
    """
    Main Lambda handler for RDS sync
    """
    try:
        print(f"Starting RDS daily sync at {datetime.utcnow().isoformat()}")
        print(f"Source: {PROD_RDS_IDENTIFIER} ({PROD_RDS_REGION})")
        print(f"Target: {QA_RDS_IDENTIFIER} ({QA_RDS_REGION})")

        # Step 1: Create snapshot of production RDS
        snapshot_id = create_prod_snapshot()
        print(f"✓ Created production snapshot: {snapshot_id}")

        # Step 2: Wait for snapshot to complete
        wait_for_snapshot(snapshot_id, rds_prod, PROD_RDS_REGION)
        print(f"✓ Snapshot {snapshot_id} completed and available")

        # Step 3: Copy snapshot to QA region
        copied_snapshot_id = copy_snapshot_to_qa(snapshot_id)
        print(f"✓ Initiated snapshot copy to QA: {copied_snapshot_id}")

        # Step 4: Wait for copy to complete
        wait_for_snapshot(copied_snapshot_id, rds_qa, QA_RDS_REGION)
        print(f"✓ Snapshot {copied_snapshot_id} copied to {QA_RDS_REGION}")

        # Step 5: Stop the QA RDS instance (required for restore)
        stop_qa_rds_instance()
        print(f"✓ Stopped {QA_RDS_IDENTIFIER} instance")

        # Step 6: Restore from snapshot to QA RDS
        restore_qa_from_snapshot(copied_snapshot_id)
        print(f"✓ Initiated restore of {QA_RDS_IDENTIFIER} from snapshot")

        # Step 7: Wait for restore to complete
        wait_for_restore()
        print(f"✓ Restore of {QA_RDS_IDENTIFIER} completed")

        # Step 8: Clean up old snapshots (keep last 7 days)
        cleanup_old_snapshots()
        print(f"✓ Cleaned up old snapshots")

        result = {
            "statusCode": 200,
            "message": "RDS daily sync completed successfully",
            "snapshot_id": snapshot_id,
            "copied_snapshot_id": copied_snapshot_id,
            "timestamp": datetime.utcnow().isoformat(),
        }
        print(json.dumps(result))
        return result

    except Exception as e:
        error_msg = f"RDS sync failed: {str(e)}"
        print(f"✗ ERROR: {error_msg}", flush=True)
        return {
            "statusCode": 500,
            "error": error_msg,
            "timestamp": datetime.utcnow().isoformat(),
        }


def create_prod_snapshot():
    """
    Create a snapshot of the production RDS instance
    """
    timestamp = datetime.utcnow().strftime("%Y%m%d-%H%M%S")
    snapshot_id = f"rds-sync-coreapi-{timestamp}"

    try:
        response = rds_prod.create_db_snapshot(
            DBSnapshotIdentifier=snapshot_id,
            DBInstanceIdentifier=PROD_RDS_IDENTIFIER,
            Tags=[
                {"Key": "Name", "Value": f"rds-sync-coreapi-{timestamp}"},
                {"Key": "Purpose", "Value": "Daily QA sync"},
                {"Key": "ManagedBy", "Value": "Lambda"},
            ],
        )
        return snapshot_id
    except Exception as e:
        print(f"Error creating snapshot: {str(e)}")
        raise


def wait_for_snapshot(snapshot_id, client, region, max_attempts=60, wait_time=30):
    """
    Wait for a snapshot to be available
    """
    attempt = 0
    while attempt < max_attempts:
        try:
            response = client.describe_db_snapshots(DBSnapshotIdentifier=snapshot_id)
            snapshot = response["DBSnapshots"][0]
            status = snapshot["Status"]

            print(
                f"Snapshot {snapshot_id} status: {status} (attempt {attempt + 1}/{max_attempts})"
            )

            if status == "available":
                return True
            elif status in ["failed", "deleted"]:
                raise Exception(f"Snapshot {snapshot_id} failed with status: {status}")

            time.sleep(wait_time)
            attempt += 1
        except client.exceptions.DBSnapshotNotFoundFault:
            print(f"Snapshot not found yet, waiting...")
            time.sleep(wait_time)
            attempt += 1

    raise Exception(
        f"Snapshot {snapshot_id} did not complete within {max_attempts * wait_time} seconds"
    )


def copy_snapshot_to_qa(snapshot_id):
    """
    Copy snapshot from prod region to QA region
    """
    timestamp = datetime.utcnow().strftime("%Y%m%d-%H%M%S")
    copied_snapshot_id = f"rds-sync-coreapi-qa-{timestamp}"

    source_arn = (
        f"arn:aws:rds:{PROD_RDS_REGION}:{AWS_ACCOUNT_ID}:snapshot:{snapshot_id}"
    )

    try:
        response = rds_qa.copy_db_snapshot(
            SourceDBSnapshotIdentifier=source_arn,
            TargetDBSnapshotIdentifier=copied_snapshot_id,
            Tags=[
                {"Key": "Name", "Value": f"rds-sync-coreapi-qa-{timestamp}"},
                {"Key": "Purpose", "Value": "Daily QA sync"},
                {"Key": "ManagedBy", "Value": "Lambda"},
            ],
        )
        return copied_snapshot_id
    except Exception as e:
        print(f"Error copying snapshot: {str(e)}")
        raise


def stop_qa_rds_instance():
    """
    Stop the QA RDS instance (required before modifying or restoring)
    """
    try:
        response = rds_qa.stop_db_instance(DBInstanceIdentifier=QA_RDS_IDENTIFIER)
        # Wait for instance to stop
        wait_for_db_instance_status(QA_RDS_IDENTIFIER, "stopped", rds_qa)
        return True
    except rds_qa.exceptions.InvalidDBInstanceStateFault as e:
        if "already stopped" in str(e):
            print(f"{QA_RDS_IDENTIFIER} is already stopped")
            return True
        raise
    except Exception as e:
        print(f"Error stopping RDS instance: {str(e)}")
        raise


def restore_qa_from_snapshot(snapshot_id):
    """
    Restore the QA RDS instance from a snapshot
    This will overwrite the existing QA database
    """
    try:
        # First, delete the existing QA instance
        print(f"Deleting existing {QA_RDS_IDENTIFIER} instance...")
        rds_qa.delete_db_instance(
            DBInstanceIdentifier=QA_RDS_IDENTIFIER, SkipFinalSnapshot=True
        )

        # Wait for deletion to complete
        wait_for_instance_deletion(QA_RDS_IDENTIFIER, rds_qa)
        print(f"✓ {QA_RDS_IDENTIFIER} deleted")

        # Now restore from snapshot
        print(f"Restoring {QA_RDS_IDENTIFIER} from snapshot {snapshot_id}...")
        response = rds_qa.restore_db_instance_from_db_snapshot(
            DBInstanceIdentifier=QA_RDS_IDENTIFIER,
            DBSnapshotIdentifier=snapshot_id,
            PubliclyAccessible=False,
            MultiAZ=False,
            Tags=[
                {"Key": "Name", "Value": QA_RDS_IDENTIFIER},
                {"Key": "Environment", "Value": "qa"},
                {"Key": "ManagedBy", "Value": "Lambda"},
            ],
        )
        return True
    except Exception as e:
        print(f"Error restoring from snapshot: {str(e)}")
        raise


def wait_for_db_instance_status(
    identifier, target_status, client, max_attempts=120, wait_time=10
):
    """
    Wait for a DB instance to reach a specific status
    """
    attempt = 0
    while attempt < max_attempts:
        try:
            response = client.describe_db_instances(DBInstanceIdentifier=identifier)
            instance = response["DBInstances"][0]
            current_status = instance["DBInstanceStatus"]

            print(
                f"DB Instance {identifier} status: {current_status} (attempt {attempt + 1}/{max_attempts})"
            )

            if current_status == target_status:
                return True

            time.sleep(wait_time)
            attempt += 1
        except client.exceptions.DBInstanceNotFoundFault:
            if target_status == "deleted":
                return True
            raise

    raise Exception(
        f"DB Instance {identifier} did not reach {target_status} status within {max_attempts * wait_time} seconds"
    )


def wait_for_instance_deletion(identifier, client, max_attempts=120, wait_time=10):
    """
    Wait for a DB instance to be deleted
    """
    attempt = 0
    while attempt < max_attempts:
        try:
            response = client.describe_db_instances(DBInstanceIdentifier=identifier)
            print(
                f"Waiting for {identifier} to be deleted (attempt {attempt + 1}/{max_attempts})"
            )
            time.sleep(wait_time)
            attempt += 1
        except client.exceptions.DBInstanceNotFoundFault:
            print(f"✓ {identifier} has been deleted")
            return True

    raise Exception(
        f"DB Instance {identifier} was not deleted within {max_attempts * wait_time} seconds"
    )


def wait_for_restore():
    """
    Wait for the QA RDS restore to complete
    """
    return wait_for_db_instance_status(
        QA_RDS_IDENTIFIER, "available", rds_qa, max_attempts=120, wait_time=30
    )


def cleanup_old_snapshots(days=7):
    """
    Delete snapshots older than the specified number of days
    """
    try:
        cutoff_date = datetime.utcnow() - timedelta(days=days)

        # Clean up from prod region
        print(f"Cleaning snapshots older than {days} days from {PROD_RDS_REGION}...")
        response = rds_prod.describe_db_snapshots(
            DBInstanceIdentifier=PROD_RDS_IDENTIFIER, IncludeShared=False
        )

        for snapshot in response["DBSnapshots"]:
            if snapshot["SnapshotCreateTime"].replace(tzinfo=None) < cutoff_date:
                if "rds-sync-coreapi" in snapshot["DBSnapshotIdentifier"]:
                    try:
                        rds_prod.delete_db_snapshot(
                            DBSnapshotIdentifier=snapshot["DBSnapshotIdentifier"]
                        )
                        print(f"✓ Deleted snapshot: {snapshot['DBSnapshotIdentifier']}")
                    except Exception as e:
                        print(
                            f"Warning: Could not delete {snapshot['DBSnapshotIdentifier']}: {str(e)}"
                        )

        # Clean up from QA region
        print(f"Cleaning snapshots older than {days} days from {QA_RDS_REGION}...")
        response = rds_qa.describe_db_snapshots(IncludeShared=False)

        for snapshot in response["DBSnapshots"]:
            if snapshot["SnapshotCreateTime"].replace(tzinfo=None) < cutoff_date:
                if "rds-sync-coreapi" in snapshot["DBSnapshotIdentifier"]:
                    try:
                        rds_qa.delete_db_snapshot(
                            DBSnapshotIdentifier=snapshot["DBSnapshotIdentifier"]
                        )
                        print(f"✓ Deleted snapshot: {snapshot['DBSnapshotIdentifier']}")
                    except Exception as e:
                        print(
                            f"Warning: Could not delete {snapshot['DBSnapshotIdentifier']}: {str(e)}"
                        )

    except Exception as e:
        print(f"Warning: Error during cleanup: {str(e)}")
        # Don't fail the entire sync if cleanup fails
        return False

    return True


"""
RDS Daily Sync Lambda Function
Copies production CoreAPI RDS database to QA environment daily.

Process:
1. Creates a snapshot of production RDS
2. Copies the snapshot from us-east-1 to us-west-1
3. Restores from the snapshot to the QA RDS instance (replacing existing data)
4. Deletes old snapshots and copies to clean up
"""

import boto3
import json
import os
from datetime import datetime, timedelta
import time

# Environment variables
PROD_RDS_IDENTIFIER = os.environ.get("PROD_RDS_IDENTIFIER", "coreapidb-prod")
PROD_RDS_REGION = os.environ.get("PROD_RDS_REGION", "us-east-1")
QA_RDS_IDENTIFIER = os.environ.get("QA_RDS_IDENTIFIER", "qualexa-coreapi-qa-db")
QA_RDS_REGION = os.environ.get("QA_RDS_REGION", "us-west-1")
AWS_ACCOUNT_ID = os.environ.get("AWS_ACCOUNT_ID")

# Create RDS clients for both regions
rds_prod = boto3.client("rds", region_name=PROD_RDS_REGION)
rds_qa = boto3.client("rds", region_name=QA_RDS_REGION)


def handler(event, context):
    """
    Main Lambda handler for RDS sync
    """
    try:
        print(f"Starting RDS daily sync at {datetime.utcnow().isoformat()}")
        print(f"Source: {PROD_RDS_IDENTIFIER} ({PROD_RDS_REGION})")
        print(f"Target: {QA_RDS_IDENTIFIER} ({QA_RDS_REGION})")

        # Step 1: Create snapshot of production RDS
        snapshot_id = create_prod_snapshot()
        print(f"✓ Created production snapshot: {snapshot_id}")

        # Step 2: Wait for snapshot to complete
        wait_for_snapshot(snapshot_id, rds_prod, PROD_RDS_REGION)
        print(f"✓ Snapshot {snapshot_id} completed and available")

        # Step 3: Copy snapshot to QA region
        copied_snapshot_id = copy_snapshot_to_qa(snapshot_id)
        print(f"✓ Initiated snapshot copy to QA: {copied_snapshot_id}")

        # Step 4: Wait for copy to complete
        wait_for_snapshot(copied_snapshot_id, rds_qa, QA_RDS_REGION)
        print(f"✓ Snapshot {copied_snapshot_id} copied to {QA_RDS_REGION}")

        # Step 5: Stop the QA RDS instance (required for restore)
        stop_qa_rds_instance()
        print(f"✓ Stopped {QA_RDS_IDENTIFIER} instance")

        # Step 6: Restore from snapshot to QA RDS
        restore_qa_from_snapshot(copied_snapshot_id)
        print(f"✓ Initiated restore of {QA_RDS_IDENTIFIER} from snapshot")

        # Step 7: Wait for restore to complete
        wait_for_restore()
        print(f"✓ Restore of {QA_RDS_IDENTIFIER} completed")

        # Step 8: Clean up old snapshots (keep last 7 days)
        cleanup_old_snapshots()
        print(f"✓ Cleaned up old snapshots")

        result = {
            "statusCode": 200,
            "message": "RDS daily sync completed successfully",
            "snapshot_id": snapshot_id,
            "copied_snapshot_id": copied_snapshot_id,
            "timestamp": datetime.utcnow().isoformat(),
        }
        print(json.dumps(result))
        return result

    except Exception as e:
        error_msg = f"RDS sync failed: {str(e)}"
        print(f"✗ ERROR: {error_msg}", flush=True)
        return {
            "statusCode": 500,
            "error": error_msg,
            "timestamp": datetime.utcnow().isoformat(),
        }


def create_prod_snapshot():
    """
    Create a snapshot of the production RDS instance
    """
    timestamp = datetime.utcnow().strftime("%Y%m%d-%H%M%S")
    snapshot_id = f"rds-sync-coreapi-{timestamp}"

    try:
        response = rds_prod.create_db_snapshot(
            DBSnapshotIdentifier=snapshot_id,
            DBInstanceIdentifier=PROD_RDS_IDENTIFIER,
            Tags=[
                {"Key": "Name", "Value": f"rds-sync-coreapi-{timestamp}"},
                {"Key": "Purpose", "Value": "Daily QA sync"},
                {"Key": "ManagedBy", "Value": "Lambda"},
            ],
        )
        return snapshot_id
    except Exception as e:
        print(f"Error creating snapshot: {str(e)}")
        raise


def wait_for_snapshot(snapshot_id, client, region, max_attempts=60, wait_time=30):
    """
    Wait for a snapshot to be available
    """
    attempt = 0
    while attempt < max_attempts:
        try:
            response = client.describe_db_snapshots(DBSnapshotIdentifier=snapshot_id)
            snapshot = response["DBSnapshots"][0]
            status = snapshot["Status"]

            print(
                f"Snapshot {snapshot_id} status: {status} (attempt {attempt + 1}/{max_attempts})"
            )

            if status == "available":
                return True
            elif status in ["failed", "deleted"]:
                raise Exception(f"Snapshot {snapshot_id} failed with status: {status}")

            time.sleep(wait_time)
            attempt += 1
        except client.exceptions.DBSnapshotNotFoundFault:
            print(f"Snapshot not found yet, waiting...")
            time.sleep(wait_time)
            attempt += 1

    raise Exception(
        f"Snapshot {snapshot_id} did not complete within {max_attempts * wait_time} seconds"
    )


def copy_snapshot_to_qa(snapshot_id):
    """
    Copy snapshot from prod region to QA region
    """
    timestamp = datetime.utcnow().strftime("%Y%m%d-%H%M%S")
    copied_snapshot_id = f"rds-sync-coreapi-qa-{timestamp}"

    source_arn = (
        f"arn:aws:rds:{PROD_RDS_REGION}:{AWS_ACCOUNT_ID}:snapshot:{snapshot_id}"
    )

    try:
        response = rds_qa.copy_db_snapshot(
            SourceDBSnapshotIdentifier=source_arn,
            TargetDBSnapshotIdentifier=copied_snapshot_id,
            Tags=[
                {"Key": "Name", "Value": f"rds-sync-coreapi-qa-{timestamp}"},
                {"Key": "Purpose", "Value": "Daily QA sync"},
                {"Key": "ManagedBy", "Value": "Lambda"},
            ],
        )
        return copied_snapshot_id
    except Exception as e:
        print(f"Error copying snapshot: {str(e)}")
        raise


def stop_qa_rds_instance():
    """
    Stop the QA RDS instance (required before modifying or restoring)
    """
    try:
        response = rds_qa.stop_db_instance(DBInstanceIdentifier=QA_RDS_IDENTIFIER)
        # Wait for instance to stop
        wait_for_db_instance_status(QA_RDS_IDENTIFIER, "stopped", rds_qa)
        return True
    except rds_qa.exceptions.InvalidDBInstanceStateFault as e:
        if "already stopped" in str(e):
            print(f"{QA_RDS_IDENTIFIER} is already stopped")
            return True
        raise
    except Exception as e:
        print(f"Error stopping RDS instance: {str(e)}")
        raise


def restore_qa_from_snapshot(snapshot_id):
    """
    Restore the QA RDS instance from a snapshot
    This will overwrite the existing QA database
    """
    try:
        # First, delete the existing QA instance
        print(f"Deleting existing {QA_RDS_IDENTIFIER} instance...")
        rds_qa.delete_db_instance(
            DBInstanceIdentifier=QA_RDS_IDENTIFIER, SkipFinalSnapshot=True
        )

        # Wait for deletion to complete
        wait_for_instance_deletion(QA_RDS_IDENTIFIER, rds_qa)
        print(f"✓ {QA_RDS_IDENTIFIER} deleted")

        # Now restore from snapshot
        print(f"Restoring {QA_RDS_IDENTIFIER} from snapshot {snapshot_id}...")
        response = rds_qa.restore_db_instance_from_db_snapshot(
            DBInstanceIdentifier=QA_RDS_IDENTIFIER,
            DBSnapshotIdentifier=snapshot_id,
            PubliclyAccessible=False,
            MultiAZ=False,
            Tags=[
                {"Key": "Name", "Value": QA_RDS_IDENTIFIER},
                {"Key": "Environment", "Value": "qa"},
                {"Key": "ManagedBy", "Value": "Lambda"},
            ],
        )
        return True
    except Exception as e:
        print(f"Error restoring from snapshot: {str(e)}")
        raise


def wait_for_db_instance_status(
    identifier, target_status, client, max_attempts=120, wait_time=10
):
    """
    Wait for a DB instance to reach a specific status
    """
    attempt = 0
    while attempt < max_attempts:
        try:
            response = client.describe_db_instances(DBInstanceIdentifier=identifier)
            instance = response["DBInstances"][0]
            current_status = instance["DBInstanceStatus"]

            print(
                f"DB Instance {identifier} status: {current_status} (attempt {attempt + 1}/{max_attempts})"
            )

            if current_status == target_status:
                return True

            time.sleep(wait_time)
            attempt += 1
        except client.exceptions.DBInstanceNotFoundFault:
            if target_status == "deleted":
                return True
            raise

    raise Exception(
        f"DB Instance {identifier} did not reach {target_status} status within {max_attempts * wait_time} seconds"
    )


def wait_for_instance_deletion(identifier, client, max_attempts=120, wait_time=10):
    """
    Wait for a DB instance to be deleted
    """
    attempt = 0
    while attempt < max_attempts:
        try:
            response = client.describe_db_instances(DBInstanceIdentifier=identifier)
            print(
                f"Waiting for {identifier} to be deleted (attempt {attempt + 1}/{max_attempts})"
            )
            time.sleep(wait_time)
            attempt += 1
        except client.exceptions.DBInstanceNotFoundFault:
            print(f"✓ {identifier} has been deleted")
            return True

    raise Exception(
        f"DB Instance {identifier} was not deleted within {max_attempts * wait_time} seconds"
    )


def wait_for_restore():
    """
    Wait for the QA RDS restore to complete
    """
    return wait_for_db_instance_status(
        QA_RDS_IDENTIFIER, "available", rds_qa, max_attempts=120, wait_time=30
    )


def cleanup_old_snapshots(days=7):
    """
    Delete snapshots older than the specified number of days
    """
    try:
        cutoff_date = datetime.utcnow() - timedelta(days=days)

        # Clean up from prod region
        print(f"Cleaning snapshots older than {days} days from {PROD_RDS_REGION}...")
        response = rds_prod.describe_db_snapshots(
            DBInstanceIdentifier=PROD_RDS_IDENTIFIER, IncludeShared=False
        )

        for snapshot in response["DBSnapshots"]:
            if snapshot["SnapshotCreateTime"].replace(tzinfo=None) < cutoff_date:
                if "rds-sync-coreapi" in snapshot["DBSnapshotIdentifier"]:
                    try:
                        rds_prod.delete_db_snapshot(
                            DBSnapshotIdentifier=snapshot["DBSnapshotIdentifier"]
                        )
                        print(f"✓ Deleted snapshot: {snapshot['DBSnapshotIdentifier']}")
                    except Exception as e:
                        print(
                            f"Warning: Could not delete {snapshot['DBSnapshotIdentifier']}: {str(e)}"
                        )

        # Clean up from QA region
        print(f"Cleaning snapshots older than {days} days from {QA_RDS_REGION}...")
        response = rds_qa.describe_db_snapshots(IncludeShared=False)

        for snapshot in response["DBSnapshots"]:
            if snapshot["SnapshotCreateTime"].replace(tzinfo=None) < cutoff_date:
                if "rds-sync-coreapi" in snapshot["DBSnapshotIdentifier"]:
                    try:
                        rds_qa.delete_db_snapshot(
                            DBSnapshotIdentifier=snapshot["DBSnapshotIdentifier"]
                        )
                        print(f"✓ Deleted snapshot: {snapshot['DBSnapshotIdentifier']}")
                    except Exception as e:
                        print(
                            f"Warning: Could not delete {snapshot['DBSnapshotIdentifier']}: {str(e)}"
                        )

    except Exception as e:
        print(f"Warning: Error during cleanup: {str(e)}")
        # Don't fail the entire sync if cleanup fails
        return False

    return True
