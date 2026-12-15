# IAM & Least-Privilege Policy

## Why `LabRole` is used in AWS Academy Learner Lab

AWS Academy Learner Lab restricts IAM write operations (`iam:CreateRole`, `iam:CreateInstanceProfile`, `iam:AttachRolePolicy`, `iam:PutRolePolicy`). Because Terraform cannot create dedicated IAM roles or instance profiles in this environment, [deploy/terraform/modules/iam/main.tf](../../deploy/terraform/modules/iam/main.tf) looks up the pre-provisioned `LabRole` and `LabInstanceProfile` via data sources and attaches `LabInstanceProfile` to all EC2 instances.

## The `LabRole` least-privilege gap

`LabRole` carries broad, lab-wide permissions across many AWS services and all resources (`*`), rather than permissions scoped to `ci-darkhan-kunanbai-5372`. In a real AWS account, sharing one broad role across app and database nodes violates least privilege and expands blast radius if an instance is compromised.

## Mapping `least-privilege-policy.json` to a real account

[least-privilege-policy.json](./least-privilege-policy.json) defines the scoped permissions we would attach to a dedicated EC2 instance role (replacing `ACCOUNT_ID` with the target AWS account ID):

| Statement | Scope in real account | Current Learner Lab equivalent |
|---|---|---|
| `ReadProjectSSMParameters` | `ssm:GetParameter`, `GetParameters`, `GetParametersByPath` limited to `/ci-darkhan-kunanbai-5372/*` | Broad SSM access via `LabRole` |
| `ListFilesAndBackupsBuckets` / `ReadWriteFilesAndBackupsObjects` | `s3:ListBucket`, `GetObject`, `PutObject` on `ci-darkhan-kunanbai-5372-files` and `ci-darkhan-kunanbai-5372-backups` only | Broad S3 access via `LabRole` |
| `ECRAuthToken` / `ECRPullAppImage` | `ecr:GetAuthorizationToken` (`*`) plus pull-only actions on repository `ci-darkhan-kunanbai-5372-app` | Broad ECR access via `LabRole` |
| `SSMSessionManagerMinimum` | Minimum `ssm:UpdateInstanceInformation`, `ssmmessages:*`, and `ec2messages:*` actions for Session Manager (no SSH) | Broad SSM/EC2 access via `LabRole` |

In a further production split, app nodes would receive only `/ci-darkhan-kunanbai-5372/app/*`, `/ci-darkhan-kunanbai-5372/k3s/*`, `/ci-darkhan-kunanbai-5372/db/app_rw_password`, `files` S3 access, and ECR pull; database nodes would receive only `/ci-darkhan-kunanbai-5372/db/*`, `backups` S3 access, and Session Manager.
