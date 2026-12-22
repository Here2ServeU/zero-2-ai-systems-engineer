#!/usr/bin/env bash
# delete-vpc.sh: LAST RESORT. Deletes one VPC and everything in it, for when
# terraform destroy can't (VpcLimitExceeded, DependencyViolation).
# Read first: chapter-10-kubernetes/PLATFORM.md, "Clean up a leftover VPC".
#
#   AWS_REGION=us-east-1 VPC=vpc-0abc123def4567890 bash chapter-10-kubernetes/scripts/delete-vpc.sh
#
# Nothing is deleted until the safety checks pass and you type the VPC ID.
# Safe to run again: it only deletes what's left.
set -u
: "${VPC:?set VPC first, e.g. VPC=vpc-0abc123def4567890}"
AWS_REGION="${AWS_REGION:-${AWS_DEFAULT_REGION:-$(aws configure get region 2>/dev/null)}}"
[ -n "$AWS_REGION" ] || { echo "Set AWS_REGION first (the course uses us-east-1)." >&2; exit 1; }
export AWS_REGION
F="Name=vpc-id,Values=$VPC"
q() { aws "$@" --output text; }
stop() { printf 'Stopped. Nothing was deleted.\n%s\n' "$*" >&2; exit 1; }
# look <what> <aws args...>: a read-only check. If your login may not run it,
# say so (you check by hand) instead of pretending there was nothing to find.
look() { local what="$1"; shift; q "$@" 2>/dev/null || echo "Couldn't check for $what (your login may not look). Make sure there are none in this VPC." >&2; }

# ---- Safety checks -----------------------------------------------------------
info=$(q ec2 describe-vpcs --vpc-ids "$VPC" --query 'Vpcs[0].[IsDefault,CidrBlock,Tags[?Key==`Name`]|[0].Value]' 2>/dev/null) \
  || stop "There is no $VPC in $AWS_REGION. Check the ID, or set AWS_REGION to the VPC's region."
read -r default cidr name <<<"$info"
[ "$default" = "False" ] || stop "$VPC is the region's DEFAULT VPC. Chapter 07 uses it: never delete it."

# An EKS node group starts new servers as fast as this script stops them.
for c in $(look "EKS clusters" eks list-clusters --query clusters); do
  [ "$(q eks describe-cluster --name "$c" --query cluster.resourcesVpcConfig.vpcId)" = "$VPC" ] \
    && stop "EKS cluster $c is in this VPC. Delete it first: bash chapter-10-kubernetes/scripts/platform-down.sh <env>
(If it's already being deleted, wait until 'aws eks list-clusters' no longer shows it.)"
done

# Databases hold data, so this script never deletes them. Their chapter does.
D=$(look "RDS databases" rds describe-db-instances --query "DBInstances[?DBSubnetGroup.VpcId=='$VPC'].DBInstanceIdentifier")
[ -n "$D" ] && stop "RDS database in this VPC: $D. Delete it first (Chapter 13: make down-db)."
for g in $(look "ElastiCache" elasticache describe-cache-subnet-groups --query "CacheSubnetGroups[?VpcId=='$VPC'].CacheSubnetGroupName"); do
  C=$(q elasticache describe-cache-clusters --query "CacheClusters[?CacheSubnetGroupName=='$g'].CacheClusterId")
  [ -n "$C" ] && stop "ElastiCache in this VPC: $C. Delete it first (Chapter 18: make down-redis)."
done

# Auto Scaling groups (Chapter 08's servers) replace stopped servers, so they go first.
SUBNETS=$(q ec2 describe-subnets --filters $F --query 'Subnets[].SubnetId')
ASGS=""
while read -r g ids; do
  for s in $SUBNETS; do case ",$ids," in *",$s,"*) ASGS="$ASGS $g"; break ;; esac; done
done <<EOF
$(look "Auto Scaling groups" autoscaling describe-auto-scaling-groups --query 'AutoScalingGroups[].[AutoScalingGroupName,VPCZoneIdentifier]')
EOF

echo "VPC:    $VPC  ($name, $cidr)  in $AWS_REGION"
[ -n "$ASGS" ] && echo "Auto Scaling groups to delete:$ASGS"
read -r -p "Type $VPC to delete it and everything in it: " ok; [ "$ok" = "$VPC" ] || stop "The ID didn't match."

# ---- Delete, from the outside in -----------------------------------------------
# Auto Scaling groups (--force-delete also stops their servers)
for g in $ASGS; do aws autoscaling delete-auto-scaling-group --auto-scaling-group-name "$g" --force-delete; done
for g in $ASGS; do
  echo "Waiting for Auto Scaling group $g to go..."
  for _ in $(seq 60); do
    [ -z "$(q autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$g" --query 'AutoScalingGroups[].AutoScalingGroupName')" ] && break
    sleep 10
  done
done

# Servers
I=$(q ec2 describe-instances --filters $F Name=instance-state-name,Values=pending,running,stopping,stopped --query 'Reservations[].Instances[].InstanceId')
[ -n "$I" ] && aws ec2 terminate-instances --instance-ids $I >/dev/null && aws ec2 wait instance-terminated --instance-ids $I

# Load balancers
for x in $(q elbv2 describe-load-balancers --query "LoadBalancers[?VpcId=='$VPC'].LoadBalancerArn"); do aws elbv2 delete-load-balancer --load-balancer-arn $x; done
for x in $(q elb describe-load-balancers --query "LoadBalancerDescriptions[?VPCId=='$VPC'].LoadBalancerName"); do aws elb delete-load-balancer --load-balancer-name $x; done

# NAT gateways, then their Elastic IPs (both cost money)
N=$(q ec2 describe-nat-gateways --filter $F Name=state,Values=available,pending --query 'NatGateways[].NatGatewayId')
E=$(q ec2 describe-nat-gateways --filter $F Name=state,Values=available,pending --query 'NatGateways[].NatGatewayAddresses[].AllocationId')
for x in $N; do aws ec2 delete-nat-gateway --nat-gateway-id $x >/dev/null; done
[ -n "$N" ] && aws ec2 wait nat-gateway-deleted --nat-gateway-ids $N
for x in $E; do aws ec2 release-address --allocation-id $x; done

# VPC endpoints
P=$(q ec2 describe-vpc-endpoints --filters $F --query 'VpcEndpoints[].VpcEndpointId')
[ -n "$P" ] && aws ec2 delete-vpc-endpoints --vpc-endpoint-ids $P >/dev/null
echo "Waiting 2 minutes for network interfaces to clear..."; sleep 120

# Network interfaces nothing uses any more (left behind by load balancers, EKS, Lambda, ...)
for x in $(q ec2 describe-network-interfaces --filters $F Name=status,Values=available --query 'NetworkInterfaces[].NetworkInterfaceId'); do
  aws ec2 delete-network-interface --network-interface-id $x; done

# Internet gateway, subnets, route tables, network ACLs
for x in $(q ec2 describe-internet-gateways --filters Name=attachment.vpc-id,Values=$VPC --query 'InternetGateways[].InternetGatewayId'); do
  aws ec2 detach-internet-gateway --internet-gateway-id $x --vpc-id $VPC; aws ec2 delete-internet-gateway --internet-gateway-id $x; done
for x in $(q ec2 describe-subnets --filters $F --query 'Subnets[].SubnetId'); do aws ec2 delete-subnet --subnet-id $x; done
M=$(q ec2 describe-route-tables --filters $F Name=association.main,Values=true --query 'RouteTables[].RouteTableId')
for x in $(q ec2 describe-route-tables --filters $F --query 'RouteTables[].RouteTableId'); do [ "$x" = "$M" ] || aws ec2 delete-route-table --route-table-id $x; done
for x in $(q ec2 describe-network-acls --filters $F --query 'NetworkAcls[?!IsDefault].NetworkAclId'); do aws ec2 delete-network-acl --network-acl-id $x; done

# Security groups: clear the rules first, because groups can point at each other
S=$(q ec2 describe-security-groups --filters $F --query "SecurityGroups[?GroupName!='default'].GroupId")
for x in $S; do
  R=$(q ec2 describe-security-group-rules --filters Name=group-id,Values=$x --query 'SecurityGroupRules[?!IsEgress].SecurityGroupRuleId')
  [ -n "$R" ] && aws ec2 revoke-security-group-ingress --group-id $x --security-group-rule-ids $R >/dev/null
  R=$(q ec2 describe-security-group-rules --filters Name=group-id,Values=$x --query 'SecurityGroupRules[?IsEgress].SecurityGroupRuleId')
  [ -n "$R" ] && aws ec2 revoke-security-group-egress --group-id $x --security-group-rule-ids $R >/dev/null
done
for x in $S; do aws ec2 delete-security-group --group-id $x >/dev/null; done

if aws ec2 delete-vpc --vpc-id $VPC; then echo "Deleted $VPC"; exit 0; fi
echo "Something is still in $VPC. What's left (wait a few minutes and run this again, or delete these in the console):" >&2
aws ec2 describe-network-interfaces --filters $F \
  --query 'NetworkInterfaces[].[NetworkInterfaceId,Status,InterfaceType,Description]' --output table >&2
exit 1
