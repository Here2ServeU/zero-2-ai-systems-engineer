# AWS Free plan: node settings added ON TOP of <env>.tfvars (later files win).
#
# Accounts on AWS's Free plan (Chapter 07 picks it) may only launch Free Tier
# instance types. t3.medium is not one of them, so without this file the node
# group fails about 15 minutes into terraform apply with:
#   "The specified instance type is not eligible for Free Tier"
#
# platform-up.sh asks AWS which plan your account is on and adds this file for
# you. You never pass it by hand. On the Paid plan it is not used.
#
# m7i-flex.large: 2 vCPU, 8 GiB memory, Free Tier eligible. Big enough for the
# platform add-ons (Prometheus, Grafana, the load balancer controller...).
# On-Demand, not Spot, because AWS doesn't say whether the Free plan allows Spot.
# It is paid from your Free plan credits.
#
# See which types are Free Tier eligible in your region:
#   aws ec2 describe-instance-types --filters Name=free-tier-eligible,Values=true \
#     --query 'InstanceTypes[].[InstanceType,MemoryInfo.SizeInMiB]' --output table
# Pick one with at least 4096 MiB (c7i-flex.large is the other good choice).
node_capacity_type  = "ON_DEMAND"
node_instance_types = ["m7i-flex.large"]
