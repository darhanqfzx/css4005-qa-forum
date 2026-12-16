#!/bin/bash
# EBS snapshot of this node's MySQL data disk, plus cleanup of snapshots older than
# SNAPSHOT_RETENTION_DAYS. Replaces DLM, which the AWS Academy LabRole cannot be assumed by.
# Uses the instance profile only; no credentials are stored anywhere.
set -euo pipefail
# shellcheck disable=SC1091
. /etc/db/node.env
TOKEN=$(curl -sS -X PUT http://169.254.169.254/latest/api/token -H 'X-aws-ec2-metadata-token-ttl-seconds: 60')
export AWS_DEFAULT_REGION=$(curl -sS -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/placement/region)

SNAP=$(aws ec2 create-snapshot --volume-id "$VOLUME_ID" \
  --description "${PREFIX} mysql ${ROLE} data disk" \
  --tag-specifications "ResourceType=snapshot,Tags=[{Key=Name,Value=${PREFIX}-mysql-${ROLE}-snap},{Key=Project,Value=${PREFIX}},{Key=Backup,Value=${PREFIX}-mysql}]" \
  --query SnapshotId --output text)
echo "snapshot started: $SNAP for $VOLUME_ID"

CUTOFF=$(date -u -d "-${SNAPSHOT_RETENTION_DAYS} days" +%Y-%m-%dT%H:%M:%S)
for id in $(aws ec2 describe-snapshots --owner-ids self \
    --filters "Name=volume-id,Values=${VOLUME_ID}" "Name=tag:Project,Values=${PREFIX}" \
    --query "Snapshots[?StartTime<'${CUTOFF}'].SnapshotId" --output text); do
  aws ec2 delete-snapshot --snapshot-id "$id" && echo "deleted old snapshot $id"
done
