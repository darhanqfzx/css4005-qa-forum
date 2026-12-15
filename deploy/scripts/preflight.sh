#!/bin/bash
# Run BEFORE terraform apply, from deploy/terraform, with Learner Lab credentials exported in this shell.
# Read-only: it only calls describe/get APIs and creates nothing.
set -uo pipefail
ok() { echo "  OK   $*"; }
bad() { echo "  FAIL $*"; FAILED=1; }
FAILED=0

echo "1. AWS identity and region"
ID=$(aws sts get-caller-identity --query Arn --output text 2>&1) && ok "$ID" || { bad "no valid credentials: $ID"; exit 1; }
[ "${AWS_DEFAULT_REGION:-}" = us-east-1 ] && ok "region us-east-1" || bad "export AWS_DEFAULT_REGION=us-east-1"

echo "2. LabRole and LabInstanceProfile"
aws iam get-role --role-name LabRole --query Role.Arn --output text >/dev/null 2>&1 && ok LabRole || bad "LabRole not found"
aws iam get-instance-profile --instance-profile-name LabInstanceProfile >/dev/null 2>&1 && ok LabInstanceProfile || bad "LabInstanceProfile not found"
TRUST=$(aws iam get-role --role-name LabRole --query Role.AssumeRolePolicyDocument --output json 2>/dev/null)
for svc in ec2 ssm; do grep -q "$svc.amazonaws.com" <<<"$TRUST" && ok "LabRole trusts $svc" || bad "LabRole does not trust $svc"; done
grep -q "dlm.amazonaws.com" <<<"$TRUST" && ok "LabRole trusts dlm" || echo "  WARN LabRole does not trust dlm: set enable_dlm = false in terraform.tfvars"

echo "3. AMI parameters (public SSM)"
aws ssm get-parameter --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 --query Parameter.Value --output text >/dev/null 2>&1 && ok "AL2023 AMI parameter" || bad "cannot read AMI parameter"

echo "4. Leftovers from earlier runs (should all be empty)"
P=$(grep -E '^prefix' terraform.tfvars 2>/dev/null | cut -d'"' -f2); P=${P:-ci-darkhan-kunanbai-5372}
N=$(aws ec2 describe-instances --filters "Name=tag:Project,Values=$P" "Name=instance-state-name,Values=pending,running,stopped" --query 'length(Reservations[].Instances[])' --output text 2>/dev/null)
[ "${N:-0}" = 0 ] && ok "no running instances tagged $P" || bad "$N instances already exist (destroy first or import)"
NATS=$(aws ec2 describe-nat-gateways --filter "Name=state,Values=available,pending" --query 'length(NatGateways)' --output text 2>/dev/null)
[ "${NATS:-0}" = 0 ] && ok "no NAT gateways" || bad "$NATS NAT gateway(s) already running (costing money)"

echo "5. Local files"
[ -f terraform.tfvars ] && ok "terraform.tfvars present" || bad "copy terraform.tfvars.example to terraform.tfvars"
git check-ignore -q terraform.tfvars && ok "terraform.tfvars is gitignored" || bad "terraform.tfvars is NOT gitignored"
git check-ignore -q terraform.tfstate && ok "state is gitignored" || bad "terraform.tfstate is NOT gitignored"

[ "$FAILED" = 0 ] && echo "Preflight passed." || { echo "Preflight FAILED."; exit 1; }
