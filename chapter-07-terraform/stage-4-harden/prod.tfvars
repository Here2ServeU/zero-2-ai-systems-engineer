# Stage 4: production settings for the SAME Stage 3 stack.
#   make harden CLOUD=aws      (uses this file)
#
# What changes compared to dev.tfvars, and why:
environment = "prod" # its own state file and its own server

instance_type = "t3.small" # 2 GB memory: room for the image build and traffic*

# Pin a released tag, never a moving branch: the same input always gives the
# same server. Change this when you deliberately release a new version.
app_repo_ref = "main" # [PLACEHOLDER: set to v0.7.0 once that tag exists]

detailed_monitoring    = true # 1-minute metrics so alarms react fast
termination_protection = true # a stray click in the console can't delete it
enable_guardrails      = true # budget, self-healing alarms, alert email

monthly_budget_usd = 15

# alert_email comes from your shell: export TF_VAR_alert_email="you@example.com"
# allowed_http_cidrs is filled in by `make harden` with your own IP.
