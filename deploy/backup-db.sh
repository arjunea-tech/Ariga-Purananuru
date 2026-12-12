#!/usr/bin/env bash
set -euo pipefail

BACKUP_DIR="/var/backups/purananuru"
RETENTION_DAYS=14
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")

# Load DB credentials from Laravel .env
ENV_FILE="/var/www/Ariga-Purananuru/backend/.env"
DB_DATABASE=$(grep -E '^DB_DATABASE=' "$ENV_FILE" | cut -d '=' -f2- | tr -d '"' | tr -d "'")
DB_USERNAME=$(grep -E '^DB_USERNAME=' "$ENV_FILE" | cut -d '=' -f2- | tr -d '"' | tr -d "'")
DB_PASSWORD=$(grep -E '^DB_PASSWORD=' "$ENV_FILE" | cut -d '=' -f2- | tr -d '"' | tr -d "'")

mkdir -p "$BACKUP_DIR"

mysqldump -u "$DB_USERNAME" -p"$DB_PASSWORD" --single-transaction --routines --triggers "$DB_DATABASE" \
  | gzip > "$BACKUP_DIR/${DB_DATABASE}_${TIMESTAMP}.sql.gz"

# Remove backups older than RETENTION_DAYS
find "$BACKUP_DIR" -type f -name "*.sql.gz" -mtime +"$RETENTION_DAYS" -delete

echo "Backup completed: ${DB_DATABASE}_${TIMESTAMP}.sql.gz"
