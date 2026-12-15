# ADR 0003: k3s on autoscaled VMs behind an ALB

Status: accepted

## Context
Variant cluster type is `k3s-on-autoscaled-vms`; EKS is not allowed. Traffic pattern is
`scheduled-peaks`.

## Decision
One tainted k3s server (no workloads) and an agent Auto Scaling Group (min 2, max 4) across two AZs.
Scheduled actions raise capacity before two daily peak windows; target tracking (CPU 60%) covers
unexpected load. Pods are scaled by an HPA (CPU 60%, min 2). An ALB forwards to a NodePort on the agents.
Join token and secrets are read from SSM Parameter Store at boot.

## Consequences
A single k3s server is a control-plane single point of failure: running pods keep serving if it dies, but
no new scheduling happens until it is replaced. Accepted for the course scope and covered in the node drill.
Deploys go through SSM Run Command on the server, so no SSH and no open inbound ports.
