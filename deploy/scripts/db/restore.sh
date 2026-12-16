#!/bin/bash
# Restore the newest (or a named) logical backup from S3 into THIS node. Used in the DR drill.
# Usage: restore.sh [object-name]   (run as root on a primary or a freshly built node)
set -euo pipefail
# systemd units start without HOME, so the client would not read /root/.my.cnf
export HOME=/root
# shellcheck disable=SC1091
. /etc/db/node.env
KEY=${1:-$(aws s3 ls "s3://${BACKUP_BUCKET}/mysql/" | sort | tail -1 | awk '{print $4}')}
[ -n "$KEY" ] || { echo "no backups found" >&2; exit 1; }
echo "restoring $KEY"
START=$(date +%s)
aws s3 cp "s3://${BACKUP_BUCKET}/mysql/${KEY}" - --only-show-errors | gunzip | mysql
echo "restore finished in $(( $(date +%s) - START )) s (RTO budget: ${RTO_MINUTES} min)"
mysql -e "SELECT COUNT(*) AS tables_restored FROM information_schema.tables WHERE table_schema='${DB_NAME}'"
