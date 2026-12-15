#!/bin/bash
# k3s agent bootstrap (Auto Scaling Group launch template user data).
set -euo pipefail
. /etc/k3s-node.env
log() { echo "[$(date -u +%FT%TZ)] $*"; }
retry() { local n=$1 i; shift; for i in $(seq 1 "$n"); do "$@" && return 0; sleep 10; done; return 1; }
retry 60 curl -fsS --max-time 5 -o /dev/null https://get.k3s.io
retry 90 curl -ksS --max-time 5 -o /dev/null "https://${SERVER_IP}:6443/ping"
TOKEN=$(aws ssm get-parameter --name "$PARAM_TOKEN" --with-decryption --query Parameter.Value --output text)
log "joining k3s cluster at $SERVER_IP"
curl -sfL https://get.k3s.io | \
  INSTALL_K3S_VERSION="$K3S_VERSION" K3S_URL="https://${SERVER_IP}:6443" K3S_TOKEN="$TOKEN" sh -s - agent
unset TOKEN
log "agent joined"
