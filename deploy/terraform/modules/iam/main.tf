# TODO(iam): instance roles only, no access keys. App role can read its own
# SSM parameters, read/write its own bucket prefix, and pull its own ECR image.
# On Learner Lab use LabRole / LabInstanceProfile and keep the least-privilege
# policy JSON in the report. Mark future password outputs sensitive.
