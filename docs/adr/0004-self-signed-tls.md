# ADR 0004: Self-signed certificate on the ALB

Status: accepted

## Context
HTTPS is required, but we do not own a domain and Learner Lab cannot create Route 53 zones or ACM-validated certs.

## Decision
Generate a certificate with the Terraform `tls` provider and import it into ACM. Port 80 redirects to 443.
The private key lives only in the local Terraform state (gitignored).

## Consequences
Browsers show a warning; clients use `curl -k` in the demo. In production this is replaced by an
ACM-issued certificate with DNS validation. TLS 1.2+ only (ELBSecurityPolicy-TLS13-1-2-2021-06).
