#!/bin/bash
# k3s server bootstrap. Runs once from EC2 user data. Reads /etc/k3s-node.env (no secrets).
set -euo pipefail
. /etc/k3s-node.env
log() { echo "[$(date -u +%FT%TZ)] $*"; }
retry() { local n=$1 i; shift; for i in $(seq 1 "$n"); do "$@" && return 0; sleep 10; done; return 1; }

log "waiting for outbound HTTPS (NAT gateway required)"
retry 60 curl -fsS --max-time 5 -o /dev/null https://get.k3s.io

TOKEN=$(aws ssm get-parameter --name "$PARAM_TOKEN" --with-decryption --query Parameter.Value --output text)
log "installing k3s $K3S_VERSION server"
curl -sfL https://get.k3s.io | \
  INSTALL_K3S_VERSION="$K3S_VERSION" K3S_TOKEN="$TOKEN" sh -s - server \
  --disable traefik --disable servicelb \
  --node-taint node-role.kubernetes.io/control-plane=true:NoSchedule \
  --tls-san "$SERVER_IP" --write-kubeconfig-mode 0600
unset TOKEN
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
retry 30 kubectl get nodes

mkdir -p /opt/k3s-ops
cat > /opt/k3s-ops/sync-secrets.sh <<'EOS'
#!/bin/bash
# (Re)creates the app secret and the ECR pull secret from SSM / ECR. Secrets never touch git.
set -euo pipefail
. /etc/k3s-node.env
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
kubectl create namespace app --dry-run=client -o yaml | kubectl apply -f -
get() { aws ssm get-parameter --name "$1" --with-decryption --query Parameter.Value --output text; }
kubectl -n app create secret generic app-secrets \
  --from-literal=DB_PASSWORD="$(get "$PARAM_DB_RW")" \
  --from-literal=SECRET_KEY="$(get "$PARAM_SECRET_KEY")" \
  --dry-run=client -o yaml | kubectl apply -f -
REG="${ECR_URL%%/*}"
kubectl -n app create secret docker-registry ecr-pull \
  --docker-server="$REG" --docker-username=AWS \
  --docker-password="$(aws ecr get-login-password --region "$AWS_REGION")" \
  --dry-run=client -o yaml | kubectl apply -f -
EOS
cat > /opt/k3s-ops/deploy.sh <<'EOS'
#!/bin/bash
# Usage: deploy.sh <image-tag>   Pulls manifests from S3, substitutes IMAGE/DB_HOST, applies, waits.
set -euo pipefail
. /etc/k3s-node.env
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
TAG=${1:?image tag required}
export IMAGE="${ECR_URL}:${TAG}" DB_HOST AWS_REGION APP_NAME
export FILES_BUCKET="$DEPLOY_BUCKET" LOG_GROUP
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
aws s3 sync "s3://${DEPLOY_BUCKET}/_deploy/k8s/" "$W/" --only-show-errors
/opt/k3s-ops/sync-secrets.sh
for f in "$W"/*.yaml; do envsubst '${IMAGE} ${DB_HOST} ${AWS_REGION} ${APP_NAME} ${FILES_BUCKET} ${LOG_GROUP}' < "$f" | kubectl apply -f -; done
kubectl -n app rollout status deployment/qa-forum --timeout=300s
EOS
cat > /opt/k3s-ops/rollback.sh <<'EOS'
#!/bin/bash
set -euo pipefail
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
kubectl -n app rollout undo deployment/qa-forum
kubectl -n app rollout status deployment/qa-forum --timeout=300s
EOS
chmod 0750 /opt/k3s-ops/*.sh

cat > /etc/systemd/system/ecr-refresh.service <<'EOS'
[Unit]
Description=Refresh ECR pull secret (tokens last 12h)
[Service]
Type=oneshot
ExecStart=/opt/k3s-ops/sync-secrets.sh
EOS
cat > /etc/systemd/system/ecr-refresh.timer <<'EOS'
[Unit]
Description=Refresh ECR pull secret every 6h
[Timer]
OnBootSec=2min
OnUnitActiveSec=6h
[Install]
WantedBy=timers.target
EOS
systemctl daemon-reload
systemctl enable --now ecr-refresh.timer
log "k3s server ready"
