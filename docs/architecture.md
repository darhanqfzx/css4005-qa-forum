# Architecture

Prefix: `ci-darkhan-kunanbai-5372`, VPC `10.102.0.0/16`, region us-east-1 (Learner Lab).

```mermaid
flowchart TB
  U[Users] -->|HTTPS 443 self-signed| ALB[ALB public subnets a/b]
  ALB -->|NodePort 30080| A1[k3s agent AZ a]
  ALB -->|NodePort 30080| A2[k3s agent AZ b]
  subgraph APP[app subnets 10.102.10.0/24 and 10.102.11.0/24]
    S[k3s server tainted]
    A1
    A2
    ASG[[Agent ASG min2 max4, scheduled peaks + CPU 60%]] -.-> A1
    ASG -.-> A2
  end
  A1 & A2 -->|3306| P[(MySQL primary AZ a)]
  P -->|async GTID replication| R[(MySQL replica AZ b)]
  subgraph DB[db subnets 10.102.20.0/24 and 10.102.21.0/24 + NACL]
    P
    R
  end
  P -->|dump every 10 min| S3B[(S3 backups, 30 d)]
  P -->|snapshots every 6 h, timer| EBS[(EBS snapshots, 30 d)]
  A1 & A2 -->|Fluent Bit| CW[CloudWatch Logs and alarms]
  GH[GitHub Actions] -->|image tag = SHA| ECR[(ECR immutable)]
  GH -->|SSM Run Command| S
  SSM[SSM Parameter Store SecureString] -.->|secrets at boot| S & A1 & A2 & P & R
  NAT[NAT, demo window only] --- APP
  NAT --- DB
```

## Layers
| Layer | Resources |
|---|---|
| Network | VPC, 6 subnets in 2 AZs, IGW, optional NAT, SG chain ALB -> app -> db, NACL on db subnets |
| Compute | k3s server, agent ASG, ALB, ECR |
| Data | MySQL primary + replica, encrypted EBS, S3 files + backups (versioned, encrypted, private) |
| Secrets | SSM SecureString: DB passwords (min 16, no symbol required), app secret key, k3s token |
| Observability | CloudWatch alarms (CPU 70%, 5xx > 20/min, unhealthy targets, p95, replication lag, disk), dashboard, Fluent Bit logs, SNS |
| Delivery | GitHub Actions: lint, tests, gitleaks, Trivy IaC and image scan, ECR push, SSM deploy with rollback |

## Well-Architected notes
- Security: no public instances, no SSH (SSM only), least-privilege SG chain, encrypted storage, secrets only in SSM, scans in CI. Learner Lab forces `LabRole`; the least-privilege policy we would use outside the lab is in `docs/iam/`.
- Reliability: two AZs, ASG self-healing, PDB and topology spread, replica and tested restore path.
- Cost: instances t3.small, windowed applies, 7-day logs, lifecycle rules, budget check in the report.
- Operational excellence: everything in Terraform, deploy by tag, rollback script, runbook in `docs/runbook.md`.
- Performance: HPA 60% plus node autoscaling for peaks.
