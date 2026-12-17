# ADR 0002: Self-hosted MySQL with asynchronous GTID replication

Status: accepted

## Context
The variant requires MySQL on VMs (no RDS, not in Kubernetes), RPO 15 min and RTO 30 min.

## Decision
Primary and replica on separate EC2 instances in different AZs, asynchronous GTID replication,
replica `read_only`. Data on a dedicated encrypted gp3 volume. Logical dumps to S3 every 10 minutes,
EBS snapshots of each data disk every 6 hours (systemd timer calling `aws ec2 create-snapshot`) kept 30 days.

## Consequences
- Replication lag (measured by the `ReplicationLagSeconds` metric) bounds data loss on failover; the
  alarm fires at 60 s, far under the 15 min RPO.
- Snapshots are taken every 6 hours, so they alone would not meet the RPO. DLM was tried first but the
  Learner Lab LabRole cannot be assumed by `dlm.amazonaws.com`, hence the timer. The 10-minute
  dumps in S3 do, and are also the restore path if both nodes are lost.
- Failover is manual: `promote.sh` on the replica, then change `DB_HOST`. Timed in the failover drill
  against the 30 minute RTO.
- Semi-sync replication was rejected: it blocks writes when the replica is down, a worse trade for a Q&A forum.
