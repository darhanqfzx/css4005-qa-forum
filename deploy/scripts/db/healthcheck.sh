#!/bin/bash
# Health check for a MySQL node. Exit code 0 = healthy. With --push, also publishes
# CloudWatch metrics (namespace <prefix>/db) for alarms: ReplicationLagSeconds, DiskUsedPercent.
set -euo pipefail
# systemd units start without HOME, so the client would not read /root/.my.cnf
export HOME=/root
# shellcheck disable=SC1091
. /etc/db/node.env
PUSH=${1:-}
status=0
mysqladmin --silent ping || { echo "CRITICAL: mysqld is not answering"; status=2; }
lag=0
if [ "$ROLE" = replica ] && [ "$status" = 0 ]; then
  out=$(mysql -e 'SHOW REPLICA STATUS\G')
  io=$(awk '/Replica_IO_Running:/ {print $2}' <<<"$out")
  sql=$(awk '/Replica_SQL_Running:/ {print $2}' <<<"$out")
  lag=$(awk '/Seconds_Behind_Source:/ {print $2}' <<<"$out")
  if [ "$io" != Yes ] || [ "$sql" != Yes ]; then echo "CRITICAL: replication stopped (io=$io sql=$sql)"; status=2; lag=9999; fi
  [ "$lag" = NULL ] && lag=9999
fi
disk=$(df --output=pcent /var/lib/mysql | tail -1 | tr -dc '0-9')
[ "$disk" -lt 85 ] || { echo "WARNING: data disk ${disk}% full"; [ "$status" = 0 ] && status=1; }
echo "role=$ROLE status=$status lag=${lag}s disk=${disk}%"
if [ "$PUSH" = --push ]; then
  aws cloudwatch put-metric-data --namespace "${PREFIX}/db" --metric-data \
    "MetricName=ReplicationLagSeconds,Value=${lag},Unit=Seconds,Dimensions=[{Name=Role,Value=${ROLE}}]" \
    "MetricName=DiskUsedPercent,Value=${disk},Unit=Percent,Dimensions=[{Name=Role,Value=${ROLE}}]" \
    || echo "metric push failed (non-fatal)"
fi
exit "$status"
