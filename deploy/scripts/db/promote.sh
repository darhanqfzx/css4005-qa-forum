#!/bin/bash
# Failover: promote THIS replica to primary after the old primary is lost.
set -euo pipefail
# systemd units start without HOME, so the client would not read /root/.my.cnf
export HOME=/root
# shellcheck disable=SC1091
. /etc/db/node.env
[ "$ROLE" = replica ] || { echo "run on the replica" >&2; exit 1; }
START=$(date +%s)
mysql -e "STOP REPLICA; RESET REPLICA ALL; SET PERSIST super_read_only = OFF; SET PERSIST read_only = OFF;"
sed -i 's/^ROLE=.*/ROLE=primary/' /etc/db/node.env
systemctl enable --now mysql-backup.timer
echo "promoted in $(( $(date +%s) - START )) s; point the app DB_HOST at $(hostname -I | awk '{print $1}')"
