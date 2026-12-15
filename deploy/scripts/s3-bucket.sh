#!/bin/bash
# Creates / deletes an S3 bucket with the AWS CLI. Used by Terraform (terraform_data) because the
# Learner Lab SCP denies s3:GetBucketObjectLockConfiguration, which the aws_s3_bucket resource always reads.
# Usage: s3-bucket.sh create <bucket> <project-tag> | destroy <bucket>
set -euo pipefail
ACTION=${1:?action}
BUCKET=${2:?bucket}
export AWS_DEFAULT_REGION=${AWS_DEFAULT_REGION:-us-east-1}

case "$ACTION" in
  create)
    PROJECT=${3:?project tag}
    if aws s3api head-bucket --bucket "$BUCKET" 2>/dev/null; then
      echo "bucket $BUCKET already exists"
    else
      aws s3api create-bucket --bucket "$BUCKET" --region "$AWS_DEFAULT_REGION" >/dev/null
      echo "bucket $BUCKET created"
    fi
    aws s3api put-bucket-tagging --bucket "$BUCKET" \
      --tagging "TagSet=[{Key=Project,Value=$PROJECT},{Key=Name,Value=$BUCKET}]"
    ;;
  destroy)
    if ! aws s3api head-bucket --bucket "$BUCKET" 2>/dev/null; then
      echo "bucket $BUCKET already gone"
      exit 0
    fi
    TMP=$(mktemp -d)
    trap 'rm -rf "$TMP"' EXIT
    while :; do
      aws s3api list-object-versions --bucket "$BUCKET" --max-items 1000 --output json > "$TMP/v.json"
      python3 - "$TMP/v.json" "$TMP/del.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
objs = [{"Key": o["Key"], "VersionId": o["VersionId"]} for k in ("Versions", "DeleteMarkers") for o in (d.get(k) or [])]
json.dump({"Objects": objs[:1000], "Quiet": True}, open(sys.argv[2], "w"))
print(len(objs))
PY
      N=$(python3 -c "import json;print(len(json.load(open('$TMP/del.json'))['Objects']))")
      [ "$N" -gt 0 ] || break
      aws s3api delete-objects --bucket "$BUCKET" --delete "file://$TMP/del.json" >/dev/null
    done
    aws s3api delete-bucket --bucket "$BUCKET"
    echo "bucket $BUCKET deleted"
    ;;
  *) echo "unknown action $ACTION" >&2; exit 2 ;;
esac
