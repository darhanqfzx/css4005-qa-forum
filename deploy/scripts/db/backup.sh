#!/bin/bash
# Logical backup of the application database to S3 (every BACKUP_INTERVAL_MIN minutes).
# Runs on the primary only. Credentials come from /root/.my.cnf (0600), never from argv.
set -euo pipefail
# systemd units start without HOME, so the client would not read /root/.my.cnf
export HOME=/root
# shellcheck disable=SC1091
. /etc/db/node.env
TS=$(date -u +%Y%m%dT%H%M%SZ)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
OUT="$TMP/${DB_NAME}-${TS}.sql.gz"
mysqldump --single-transaction --routines --triggers --set-gtid-purged=ON \
  --databases "$DB_NAME" | gzip -9 > "$OUT"
[ "$(stat -c %s "$OUT")" -gt 100 ] || { echo "backup suspiciously small" >&2; exit 1; }
aws s3 cp "$OUT" "s3://${BACKUP_BUCKET}/mysql/${DB_NAME}-${TS}.sql.gz" --only-show-errors
echo "backup ok: ${DB_NAME}-${TS}.sql.gz"
