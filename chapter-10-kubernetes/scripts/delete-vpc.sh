#!/usr/bin/env bash
set -u
: "${VPC:?set VPC first}"
F="Name=vpc-id,Values=$VPC"
q() { aws "$@" --output text; }
read -p "Type $VPC to delete it and everything in it: " ok; [ "$ok" = "$VPC" ] || exit 1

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

aws ec2 delete-vpc --vpc-id $VPC && echo "Deleted $VPC"