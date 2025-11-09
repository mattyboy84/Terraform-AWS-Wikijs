#!/bin/bash
set -e

echo "[Custom] Running Bootstrap"

echo "[Custom] Database host: $DB_HOST"
echo "[Custom] Retrieving Database credentials"

SECRET_JSON=$(aws secretsmanager get-secret-value --secret-id "$RDS_SECRET" --query SecretString --output text)

export DB_USER=$(echo "$SECRET_JSON" | jq -r '.username')
export DB_PASS=$(echo "$SECRET_JSON" | jq -r '.password')
export DB_PORT=$(echo "$SECRET_JSON" | jq -r '.port')

echo "[Custom] Database credentials configured"

exec node server