# Dev: two AZs, two small servers, no NAT gateway.
environment = "dev"
vpc_cidr    = "10.80.0.0/16"
az_count    = 2

nat_mode               = "none" # free; servers sit in public subnets ...
app_in_private_subnets = false  # ... but their firewall only accepts the load balancer

instance_type    = "t3.micro"
min_size         = 2
desired_capacity = 2
max_size         = 3

app_repo_ref = "main"

# allowed_http_cidrs is filled in by `make ship` with your own IP.
