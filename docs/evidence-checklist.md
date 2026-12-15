# Evidence checklist (screenshots with the prefix visible)

Crop out the AWS Details credentials panel. Save as `docs/evidence/NN-name.png`.

- [ ] 01 repo, merged PRs, green CI (tests, gitleaks, Trivy)
- [ ] 02 `terraform plan` summary and `apply` complete (outputs)
- [ ] 03 VPC, 6 subnets, route tables, security groups (names with prefix)
- [ ] 04 S3 buckets (versioning, encryption, public access block), ECR repository
- [ ] 05 SSM parameters (SecureString, values hidden)
- [ ] 06 MySQL: `SHOW REPLICA STATUS` healthy, roles and grants, password policy rejected for short password
- [ ] 07 `kubectl get nodes,pods -A -o wide` across both AZs, HPA
- [ ] 08 ALB, target group healthy, `curl -k https://<alb>/healthz` and `/api/admin/check-password`
- [ ] 09 deploy workflow run, image tag = commit SHA; rollback demo
- [ ] 10 ASG scheduled actions and target tracking policy; scale-out during a peak
- [ ] 11 CloudWatch dashboard, alarms (OK, then one in ALARM and the SNS e-mail)
- [ ] 12 CloudWatch Logs Insights query by `request_id`
- [ ] 13 Drill: node loss (time to recover)
- [ ] 14 Drill: AZ loss
- [ ] 15 Drill: DB failover (measured RTO) and restore from S3 dump (RPO)
- [ ] 16 Billing page, estimate vs actual
- [ ] 17 `terraform destroy` complete and empty console (EC2, NAT, ALB, EBS, EIP)
- [ ] 18 Demo video link
