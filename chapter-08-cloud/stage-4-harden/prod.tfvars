# Stage 4: production settings for the SAME Stage 3 stack.
#   make harden        (= make ship CLOUD=aws ENV=prod)
environment = "prod"
vpc_cidr    = "10.81.0.0/16" # never overlaps dev, so they could be connected later

# Highly available: three data centers, a NAT in each, servers out of reach.
az_count               = 3
nat_mode               = "per_az" # ~$100/month* for three. Use "single" (~$33*) to save money and accept that one AZ outage stops outbound traffic.
app_in_private_subnets = true
flow_logs              = true

# Reliable under load: never fewer than 3 (one per AZ), up to 6.
instance_type      = "t3.small"
min_size           = 3
desired_capacity   = 3
max_size           = 6
cpu_target_percent = 50

# Secure and repeatable.
app_repo_ref        = "main" # [PLACEHOLDER: set to v0.8.0 once that tag exists]
deletion_protection = true
detailed_monitoring = true

# HTTPS needs a domain you own and an ACM certificate for it:
# certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/..."

# Watching.
enable_alarms      = true
monthly_budget_usd = 200

# alert_email: export TF_VAR_alert_email="you@example.com"
# allowed_http_cidrs: filled in by `make harden` with your IP.
