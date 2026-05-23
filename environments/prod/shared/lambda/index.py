"""
AWS Transfer Family Custom Identity Provider
Supports both Cognito (password) and SSH key authentication
"""

import json
import os
import boto3
from botocore.exceptions import ClientError

# AWS clients
cognito = boto3.client("cognito-idp")
secretsmanager = boto3.client("secretsmanager")

# Environment variables
USER_POOL_ID = os.environ["USER_POOL_ID"]
USER_POOL_CLIENT_ID = os.environ["USER_POOL_CLIENT_ID"]
AWS_REGION = os.environ.get("AWS_REGION_NAME", "us-east-1")


def handler(event, context):
    """
    Main handler for Transfer Family authentication

    Event structure:
    {
        "username": "string",
        "password": "string",  # For password auth # pragma: allowlist secret
        "protocol": "SFTP",
        "sourceIp": "string",
        "serverId": "string"
    }
    """
    print(f"Authentication request for user: {event.get('username')}")

    username = event.get("username")
    password = event.get("password")
    server_id = event.get("serverId")

    if not username:
        return build_response(success=False, message="Username is required")

    # Try Cognito authentication first (for password-based users)
    if password:
        print(f"Attempting Cognito authentication for user: {username}")
        cognito_result = authenticate_with_cognito(username, password)
        if cognito_result["success"]:
            print(f"Returning response: {json.dumps(cognito_result['response'])}")
            return cognito_result["response"]

    # Try SSH key authentication (check Secrets Manager)
    print(f"Attempting SSH key authentication for user: {username}")
    ssh_key_result = get_ssh_public_keys(username)
    if ssh_key_result["success"]:
        print(f"Returning response: {json.dumps(ssh_key_result['response'])}")
        return ssh_key_result["response"]

    # Authentication failed
    return build_response(success=False, message="Authentication failed")


def authenticate_with_cognito(username, password):
    """Authenticate user with Cognito"""
    try:
        # Initiate auth with Cognito
        response = cognito.admin_initiate_auth(
            UserPoolId=USER_POOL_ID,
            ClientId=USER_POOL_CLIENT_ID,
            AuthFlow="ADMIN_USER_PASSWORD_AUTH",
            AuthParameters={"USERNAME": username, "PASSWORD": password},
        )

        # Get user details to retrieve IAM role
        user_response = cognito.admin_get_user(
            UserPoolId=USER_POOL_ID, Username=username
        )

        # Extract user attributes
        attributes = {
            attr["Name"]: attr["Value"]
            for attr in user_response.get("UserAttributes", [])
        }

        # Get IAM role and S3 bucket from custom attributes
        role_arn = attributes.get(
            "custom:iam_role",
            f"arn:aws:iam::529088256236:role/transfer-family-{username}-prod",
        )
        s3_bucket = attributes.get("custom:s3_bucket", "qhs-xfer-prod")

        # Use custom:home_directory if set, otherwise fall back to bucket root.
        # Logical target must start with /bucket[/optional-path] — no trailing slash.
        home_directory = attributes.get(
            "custom:home_directory", f"/{s3_bucket}"
        ).rstrip("/")

        print(f"Cognito authentication successful for user: {username}")
        print(f"Returning role: {role_arn}, home_directory: {home_directory}")

        return {
            "success": True,
            "response": {
                "Role": role_arn,
                "HomeDirectoryType": "LOGICAL",
                "HomeDirectoryDetails": json.dumps(
                    [{"Entry": "/", "Target": home_directory}]
                ),
                "Policy": "",
            },
        }

    except ClientError as e:
        error_code = e.response["Error"]["Code"]
        print(f"Cognito authentication failed for {username}: {error_code}")
        return {"success": False}
    except Exception as e:
        print(f"Unexpected error during Cognito auth: {str(e)}")
        return {"success": False}


def get_ssh_public_keys(username):
    """Retrieve SSH public keys from Secrets Manager"""
    try:
        secret_name = f"transfer-family/ssh-keys/{username}"

        response = secretsmanager.get_secret_value(SecretId=secret_name)
        secret_data = json.loads(response["SecretString"])

        # Extract configuration from secret
        public_keys = secret_data.get("public_keys", [])
        role_arn = secret_data.get(
            "role_arn",
            f"arn:aws:iam::529088256236:role/transfer-family-{username}-prod",
        )
        s3_bucket = secret_data.get("s3_bucket", "qhs-xfer-prod")

        if not public_keys:
            print(f"No public keys found for user: {username}")
            return {"success": False}

        print(f"SSH key authentication successful for user: {username}")
        print(f"Returning role: {role_arn}, bucket: {s3_bucket}")

        return {
            "success": True,
            "response": {
                "Role": role_arn,
                "HomeDirectoryType": "LOGICAL",
                "HomeDirectoryDetails": json.dumps(
                    [{"Entry": "/", "Target": f"/{s3_bucket}"}]
                ),
                "PublicKeys": public_keys,
                "Policy": "",
            },
        }

    except ClientError as e:
        if e.response["Error"]["Code"] == "ResourceNotFoundException":
            print(f"No SSH keys configured for user: {username}")
        else:
            print(f"Error retrieving SSH keys for {username}: {str(e)}")
        return {"success": False}
    except Exception as e:
        print(f"Unexpected error during SSH key retrieval: {str(e)}")
        return {"success": False}


def build_response(success=False, message="", **kwargs):
    """Build Transfer Family authentication response"""
    if not success:
        return {}  # Empty response = authentication failure

    return kwargs
