# AGENTS.md — CSS4005 Final Project (read this before every task)

Individual project. Everything below is the student's personal variant. Never change these values, never invent others, never copy values from any other project.

## Variant (source of truth)

| Field | Value |
|---|---|
| theme / APP_NAME | Q&A forum (APP_NAME=qa-forum; `title` = question, `description` = body) |
| resource_prefix | `ci-darkhan-kunanbai-5372` (start of EVERY resource name + tag `Project=ci-darkhan-kunanbai-5372`) |
| vpc_cidr | `10.102.0.0/16` |
| traffic_pattern | scheduled-peaks (ASG scheduled actions + target tracking) |
| RPO / RTO | 15 min / 30 min |
| monthly_budget_usd | 15 |
| db_engine | mysql (self-hosted on EC2, primary + async-binlog replica, different AZs) |
| clickhouse_required | no (leave CLICKHOUSE_URL unset, deploy nothing) |
| cluster | k3s-on-autoscaled-vms (1 k3s server + agent ASG, min 2, 2 AZs) |
| hpa_cpu_target | 60 |
| password_min_length | 16 |
| password_require_symbol | no |
| alert_cpu_pct | 70 |
| alert_5xx_per_min | 20 |
| backup_retention_days | 30 |

Name limits: prefix is 24 chars. ALB/target group names max 32 chars, so use short suffixes (`-alb`, `-tg`).

## Environment: AWS Academy Learner Lab

- Region: `us-east-1` only.
- Cannot create IAM users/roles. Use `LabRole` / `LabInstanceProfile` everywhere. Document in the report the least-privilege policy JSON we would use in a real account.
- Sessions expire after a few hours: everything must be rebuildable with `terraform apply`. Save evidence (screenshots, outputs) as we go.
- Secrets: SSM Parameter Store SecureString (fallback if Secrets Manager is blocked). Document it.
- CI to AWS: no OIDC role possible. Use a self-hosted runner on a VM with LabInstanceProfile, or short-lived lab creds in GitHub Secrets (document as a known limitation).
- Budgets may be blocked: show the Learner Lab credit counter instead of a budget alert. Credit pool is $50 and shared with another course.

## Hard rules for the AI agent

1. NEVER run `terraform apply`, `terraform destroy`, or any command that creates/deletes cloud resources. Only the student does that. You may run `terraform fmt`, `validate`, `plan` (read-only) when asked.
2. NEVER put secrets, AWS keys, session tokens, passwords, join tokens, or private keys in git, user data, Dockerfiles, tfvars committed to git, or outputs. Terraform password outputs are `sensitive = true`; passwords from `random_password` are written to SSM, never printed.
3. Keep `terraform.tfvars` with variant values only (no secrets). Commit `terraform.tfvars.example`; gitignore real tfvars and all state.
4. Cost control (budget $15): NO always-on NAT Gateway design as default. Use ONE NAT only for the evidence window (or a NAT instance), with an ADR. Small instances (t3.micro/t3.small or t4g.* only if the image is arm64). ALB only for the demo window. Log retention a few days.
5. No `0.0.0.0/0` inbound except the ALB on 80/443 (documented NACL return-traffic exceptions excepted). No SSH from the internet: use SSM Session Manager.
6. Do not replace the app (FastAPI template). Small edits only. Do not deploy the database inside Kubernetes. No RDS/Aurora/Cloud SQL. No EKS.
7. Small steps: one module or one concern per change, conventional commits (`feat:`, `fix:`, `ci:`, `docs:`), one PR per step. Explain every file you add in plain language so the student can defend it.
8. Prefer `Read`/`Edit` over rewriting files. Never touch files outside this repo.

## Done so far

- App: password policy 16 chars, symbol optional (PASSWORD_REQUIRE_SYMBOL), S3 presigned URLs signed with SigV4 (pods need AWS_DEFAULT_REGION=us-east-1), qa-forum theme.
- Terraform skeleton, network module (6 subnets, SG chain, NACL on db subnets, optional NAT).

## Target architecture

- VPC `10.102.0.0/16`, 2 AZs, 3 tiers. Public `10.102.0.0/24`, `10.102.1.0/24`. App `10.102.10.0/24`, `10.102.11.0/24`. DB `10.102.20.0/24`, `10.102.21.0/24`.
- Security groups chained by SG reference: internet -> ALB(80/443) -> app SG -> DB SG(3306). NACLs on DB subnets as second layer. DB tier reaches SSM/S3 over 443 only through NAT (enable_nat=true during demo).
- k3s server + agent ASG (min 2, two AZs). Join token from SSM at boot. Image from ECR via instance profile. Deployment >= 2 replicas, requests/limits, liveness `/healthz`, readiness `/readyz`, non-root uid 10001, topologySpreadConstraints on `topology.kubernetes.io/zone`, HPA 60% (min 2), ConfigMap + Secret created at deploy time from SSM, mounted as `*_FILE`.
- ALB in 2 AZs, health check `/readyz`. Scaling: scheduled actions + target tracking near 60% CPU. HTTPS: self-signed on ALB if no domain (document warning).
- MySQL primary + replica in db subnets, separate encrypted EBS data volume, `validate_password` length 16 and `special_char_count = 0`, roles `admin` (schema owner), `app_rw` (DML only), `app_ro` (SELECT only), replication user, users bound to app subnets. Show denied actions.
- Backups: mysqldump to S3 at least every 15 min (RPO), snapshots of data disk with 30-day retention, S3 lifecycle 30 days. Restore test and failover drill, both timed under 30 min.
- S3 bucket `ci-darkhan-kunanbai-5372-files`: versioning, block public access, SSE, lifecycle. ECR with scan on push, immutable git-SHA tags.
- Monitoring: >= 4 alarms: CPU > 70%, 5xx > 20/min, plus two of unhealthy targets / p95 latency / replication lag / disk. Show one firing + clearing. Logs shipped to CloudWatch, saved Logs Insights query by `request_id`.
- CI: lint, test, `terraform fmt -check`, `terraform validate`, gitleaks (full history), Trivy image (fail CRITICAL), IaC scan (trivy config/tfsec/checkov), password policy test, push to ECR (SHA tag), deploy + `kubectl rollout status`, rollback demo.

## Repo layout

`deploy/terraform/modules/{network,cluster,database,storage,iam,monitoring}`, `deploy/k8s/`, `deploy/scripts/` (user data), `app/sql/mysql_roles.sql` (hardened), `docs/adr/` (>= 4 ADRs: NAT choice, MySQL async replication, k3s + ALB, self-signed TLS / why DLM alone misses 15-min RPO), `README.md` (diagram, deploy, rollback, what I learned).

## Order of work

1. App edits + tests (`make test && make lint`). DONE
2. Terraform skeleton + CI (fmt/validate/scans). Network module DONE.
3. Storage (S3, ECR), SSM parameters, IAM docs.
4. MySQL primary + replica, roles, policy, backups, restore test.
5. k3s server + agent ASG, manifests, HPA, ALB.
6. CI/CD deploy + rollback.
7. Monitoring, logs, alarms, load test.
8. Drills (node, zone, DB failover), cost estimate vs actual, report, then student runs `terraform destroy`.
