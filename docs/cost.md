# Cost estimate (us-east-1, on-demand, approximate)

| Item | Qty | $/hour | Notes |
|---|---|---|---|
| t3.small k3s server | 1 | 0.0208 | |
| t3.small agents | 2 (3-4 at peaks) | 0.0416 - 0.083 | |
| t3.small MySQL | 2 | 0.0416 | primary + replica |
| ALB | 1 | 0.0225 + LCU | demo window only |
| NAT gateway | 1 | 0.045 + $0.045/GB | demo window only |
| EBS gp3 | 7 volumes, about 84 GB | about 0.009 | 20+20x2 agents, 12x2 + 10x2 DB, 20 server |
| S3, ECR, SSM, CloudWatch | small | about 0 | inside free tier at this scale |
| **Total while running** | | **about 0.22 - 0.30** | |

Plan: about 25 hours of total running time across the week (about $6-8), leaving headroom under $15.
The $50 Learner Lab pool is shared with another course, so apply in windows and run `terraform destroy` every session.

## Estimate vs actual
Fill in after the last session from Billing / Cost Explorer (Learner Lab shows "Used $X of $50"):

| Date | Hours up | Estimated | Actual |
|---|---|---|---|
| | | | |
