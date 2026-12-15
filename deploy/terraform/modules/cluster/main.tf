# TODO(cluster): k3s server in an app subnet, plus an agent Auto Scaling Group
# across both app subnets (min 2). The launch template reads the join token
# from SSM at boot. Do not hard-code it.
# TODO(cluster): scheduled scale-out plus target tracking for scheduled-peaks.
# The HPA (CPU target var.hpa_cpu_target, min 2) is a Kubernetes object applied
# from deploy/k8s, not an AWS resource.
