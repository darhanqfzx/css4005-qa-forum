# Runbook: apply, verify, drill, destroy

Credentials are temporary. Never paste them into chat or git.

## Before apply
1. Start the Learner Lab, open the AWS console once, and note the remaining credit.
2. In your terminal: `export AWS_ACCESS_KEY_ID=... AWS_SECRET_ACCESS_KEY=... AWS_SESSION_TOKEN=... AWS_DEFAULT_REGION=us-east-1`
   (copy from "AWS Details"; they exist only in that shell).
3. `cd deploy/terraform && cp terraform.tfvars.example terraform.tfvars` and set `alarm_email`.

## Preflight
`../scripts/preflight.sh` from deploy/terraform: read-only checks of credentials, LabRole, leftovers and gitignore.

## Apply (screenshot each step with the prefix visible)
```
terraform init
terraform plan -out tfplan
terraform apply tfplan
```
Wait about 8 minutes: MySQL installs, k3s starts, agents join.

## Verify
- `aws ssm start-session --target <k3s_server_instance_id>` then `sudo -i; export KUBECONFIG=/etc/rancher/k3s/k3s.yaml; kubectl get nodes`
- DB: `aws ssm start-session` to the primary, `sudo /opt/db-ops/healthcheck.sh`; on the replica it prints lag.
- Push the image: run the `deploy` workflow (needs the three AWS secrets in GitHub), then `curl -k https://<alb_dns_name>/healthz`.

## Drills (record time and screenshots)
1. Node: terminate one agent instance; ASG replaces it, pods reschedule.
2. Zone: scale agents so both AZs hold pods, stop all instances in one AZ; service stays up.
3. DB failover: stop the primary; run `sudo /opt/db-ops/promote.sh` on the replica, then on the k3s server (as root):
   ```
   sed -i 's/^DB_HOST=.*/DB_HOST=<promoted replica IP>/' /etc/k3s-node.env
   TAG=$(kubectl -n app get deploy qa-forum -o jsonpath='{.spec.template.spec.containers[0].image}' | cut -d: -f2)
   /opt/k3s-ops/deploy.sh "$TAG"      # applies the new DB_URL; press Ctrl+C once "configmap/app-config configured" appears
   kubectl -n app rollout restart deploy/qa-forum
   kubectl -n app rollout status deploy/qa-forum
   ```
   Running pods do not re-read a changed ConfigMap, so the restart is required. `deploy.sh` waits up to 5 minutes for
   pods that still point at the dead database and then fails, so it must not be chained with `&&` before the restart
   (drill of 2026-12-16: RTO 6 min 55 s, about 5 of them lost to this wait; expected without it: about 2 min, not measured).
   Note the elapsed time (RTO budget 30 min).
4. Restore: `sudo /opt/db-ops/restore.sh` from the newest S3 dump; RPO is the age of that dump (budget 15 min).

## Destroy (must do each session end)
`terraform destroy`, then check in the console that EC2, NAT, ALB, EBS and EIPs are gone. Keep the console screenshot.
