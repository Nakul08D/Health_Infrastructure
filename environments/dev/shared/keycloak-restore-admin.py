#!/usr/bin/env python3
"""
Emergency script to restore Keycloak admin role via RDS database.
Run via Lambda to avoid need for direct database access.
"""

import json
import psycopg2
import boto3
import sys

def restore_keycloak_admin():
    """Restore realm-admin role for qualexadev87 user"""
    
    # Get the DB password from Secrets Manager
    sm = boto3.client('secretsmanager', region_name='us-east-2')
    response = sm.get_secret_value(SecretId='dev-keycloak-db-password')
    db_password = response['SecretString']
    
    # Database connection details
    db_host = 'dev-keycloak-db.cf0ecq208ntm.us-east-2.rds.amazonaws.com'
    db_port = 5432
    db_name = 'keycloak'
    db_user = 'keycloak_admin'
    
    try:
        # Connect to PostgreSQL
        conn = psycopg2.connect(
            host=db_host,
            port=db_port,
            database=db_name,
            user=db_user,
            password=db_password
        )
        cursor = conn.cursor()
        
        # Get user ID
        cursor.execute("SELECT id FROM user_entity WHERE username = %s", ('qualexadev87',))
        user_result = cursor.fetchone()
        if not user_result:
            return {'success': False, 'message': 'User qualexadev87 not found'}
        user_id = user_result[0]
        
        # Get realm-admin role ID
        cursor.execute(
            "SELECT id FROM keycloak_role WHERE name = %s AND realm_id = (SELECT id FROM realm WHERE name = %s)",
            ('admin', 'master')
        )
        role_result = cursor.fetchone()
        if not role_result:
            return {'success': False, 'message': 'Admin role not found in master realm'}
        role_id = role_result[0]
        
        # Check if role mapping already exists
        cursor.execute(
            "SELECT 1 FROM user_role_mapping WHERE user_id = %s AND role_id = %s",
            (user_id, role_id)
        )
        if cursor.fetchone():
            cursor.close()
            conn.close()
            return {'success': True, 'message': 'User already has admin role'}
        
        # Insert role mapping
        cursor.execute(
            "INSERT INTO user_role_mapping (user_id, role_id) VALUES (%s, %s)",
            (user_id, role_id)
        )
        
        conn.commit()
        cursor.close()
        conn.close()
        
        return {
            'success': True,
            'message': f'Successfully restored admin role for qualexadev87',
            'user_id': user_id,
            'role_id': role_id
        }
        
    except Exception as e:
        return {'success': False, 'message': f'Error: {str(e)}'}

def lambda_handler(event, context):
    """AWS Lambda handler"""
    result = restore_keycloak_admin()
    return {
        'statusCode': 200 if result['success'] else 400,
        'body': json.dumps(result)
    }

if __name__ == '__main__':
    result = restore_keycloak_admin()
    print(json.dumps(result, indent=2))
