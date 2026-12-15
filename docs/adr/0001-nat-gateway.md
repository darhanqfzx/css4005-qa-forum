# ADR 0001: One NAT gateway, only during a demo window

Status: accepted

## Context
Nodes and MySQL hosts live in private subnets. They need outbound HTTPS to install k3s and
MySQL, pull images from ECR/public ECR, and reach SSM, S3 and CloudWatch. The budget is $15 and the
Learner Lab credit pool is shared with another course.

## Options
1. NAT gateway (about $0.045/h plus data).
2. VPC endpoints for SSM/S3/ECR/Logs (interface endpoints are about $0.01/h each per AZ, several needed) and still no path to get.k3s.io or repo.mysql.com.
3. Public subnets for nodes (no NAT, but nodes get public IPs).

## Decision
A single NAT gateway (`enable_nat`), created for apply/demo windows and destroyed with the rest of
the stack afterwards. Nodes keep no public IPs and have no inbound path from the internet.

## Consequences
Single-AZ NAT is a failure-domain trade-off we accept for cost; an AZ-a outage would cut outbound
access for AZ b. Running time is limited to a few hours a day, so about $0.15-0.30/h for the whole stack.
