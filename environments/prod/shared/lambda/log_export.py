import boto3
import json
import os
import time
from datetime import datetime, timedelta, timezone

logs_client = boto3.client("logs")


def handler(event, context):
    bucket = os.environ["ARCHIVE_BUCKET"]
    log_groups = json.loads(os.environ["LOG_GROUPS"])

    yesterday = datetime.now(timezone.utc) - timedelta(days=1)
    start_ms = int(
        datetime(
            yesterday.year, yesterday.month, yesterday.day, tzinfo=timezone.utc
        ).timestamp()
        * 1000
    )
    end_ms = start_ms + 86_400_000 - 1

    date_prefix = yesterday.strftime("%Y/%m/%d")

    results = []

    for log_group in log_groups:
        safe_name = log_group.strip("/").replace("/", "-")
        destination_prefix = f"cloudwatch-logs/{safe_name}/{date_prefix}"

        print(f"Starting export: {log_group} -> s3://{bucket}/{destination_prefix}")

        try:
            response = logs_client.create_export_task(
                logGroupName=log_group,
                fromTime=start_ms,
                to=end_ms,
                destination=bucket,
                destinationPrefix=destination_prefix,
            )
            task_id = response["taskId"]
            print(f"Export task created: {task_id} for {log_group}")

            final_state = "UNKNOWN"
            for _ in range(60):
                status = logs_client.describe_export_tasks(taskId=task_id)
                state = status["exportTasks"][0]["status"]["code"]
                if state in ("COMPLETED", "FAILED", "CANCELLED"):
                    final_state = state
                    break
                time.sleep(5)

            print(f"Export task {task_id} finished with state: {final_state}")
            results.append(
                {"logGroup": log_group, "taskId": task_id, "status": final_state}
            )

        except Exception as e:
            print(f"ERROR exporting {log_group}: {e}")
            results.append(
                {
                    "logGroup": log_group,
                    "taskId": None,
                    "status": "ERROR",
                    "error": str(e),
                }
            )

    failed = [r for r in results if r["status"] not in ("COMPLETED",)]
    if failed:
        print(
            f"WARNING: {len(failed)} export(s) did not complete successfully: {failed}"
        )
    else:
        print(f"All {len(results)} exports completed successfully.")

    return {"results": results}
