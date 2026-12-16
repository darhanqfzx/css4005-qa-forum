#!/bin/bash
# k3s agent bootstrap (Auto Scaling Group launch template user data).
set -euo pipefail
. /etc/k3s-node.env
log() { echo "[$(date -u +%FT%TZ)] $*"; }
retry() { local n=$1 i; shift; for i in $(seq 1 "$n"); do "$@" && return 0; sleep 10; done; return 1; }
retry 60 curl -fsS --max-time 5 -o /dev/null https://get.k3s.io
retry 90 curl -ksS --max-time 5 -o /dev/null "https://${SERVER_IP}:6443/ping"
TOKEN=$(aws ssm get-parameter --name "$PARAM_TOKEN" --with-decryption --query Parameter.Value --output text)
# k3s has no cloud provider, so nodes get no zone label. Without it topologySpreadConstraints
# on topology.kubernetes.io/zone cannot spread pods across AZs. Read the AZ from IMDSv2.
IMDS_TOKEN=$(curl -sS --max-time 5 -X PUT http://169.254.169.254/latest/api/token -H 'X-aws-ec2-metadata-token-ttl-seconds: 60')
AZ=$(curl -sS --max-time 5 -H "X-aws-ec2-metadata-token: $IMDS_TOKEN" http://169.254.169.254/latest/meta-data/placement/availability-zone)
log "joining k3s cluster at $SERVER_IP (zone $AZ)"
curl -sfL https://get.k3s.io | \
  INSTALL_K3S_VERSION="$K3S_VERSION" K3S_URL="https://${SERVER_IP}:6443" K3S_TOKEN="$TOKEN" \
  sh -s - agent --node-label "topology.kubernetes.io/zone=$AZ"
unset TOKEN
log "agent joined"
