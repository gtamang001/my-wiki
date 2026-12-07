#!/bin/bash

# Set the region
REGION="us-east-1"

VPC_ID_2=$(aws ec2 create-vpc --cidr-block 192.168.0.0/16 --region $REGION --output text --query 'Vpc.VpcId')
VPC_ID_3=$(aws ec2 create-vpc --cidr-block 172.16.0.0/16 --region $REGION --output text --query 'Vpc.VpcId')

aws ec2 create-tags --resources $VPC_ID_2 --tags Key=Name,Value=vpc-2 --region $REGION
aws ec2 create-tags --resources $VPC_ID_3 --tags Key=Name,Value=vpc-3 --region $REGION

# Create Subnets
SUBNET_ID_2_1=$(aws ec2 create-subnet --vpc-id $VPC_ID_2 --cidr-block 192.168.0.0/24 --availability-zone ${REGION}a --region $REGION --output text --query 'Subnet.SubnetId')
SUBNET_ID_2_2=$(aws ec2 create-subnet --vpc-id $VPC_ID_2 --cidr-block 192.168.1.0/24 --availability-zone ${REGION}b --region $REGION --output text --query 'Subnet.SubnetId')
SUBNET_ID_3_1=$(aws ec2 create-subnet --vpc-id $VPC_ID_3 --cidr-block 172.16.0.0/24 --availability-zone ${REGION}a --region $REGION --output text --query 'Subnet.SubnetId')
SUBNET_ID_3_2=$(aws ec2 create-subnet --vpc-id $VPC_ID_3 --cidr-block 172.16.1.0/24 --availability-zone ${REGION}b --region $REGION --output text --query 'Subnet.SubnetId')

# Tag Subnets
aws ec2 create-tags --resources $SUBNET_ID_2_1 --tags Key=Name,Value=subnet-2-1 --region $REGION
aws ec2 create-tags --resources $SUBNET_ID_2_2 --tags Key=Name,Value=subnet-2-2 --region $REGION
aws ec2 create-tags --resources $SUBNET_ID_3_1 --tags Key=Name,Value=subnet-3-1 --region $REGION
aws ec2 create-tags --resources $SUBNET_ID_3_2 --tags Key=Name,Value=subnet-3-2 --region $REGION

IGW_ID_2=$(aws ec2 create-internet-gateway --region $REGION --output text --query 'InternetGateway.InternetGatewayId')
IGW_ID_3=$(aws ec2 create-internet-gateway --region $REGION --output text --query 'InternetGateway.InternetGatewayId')

# Tag Internet Gateways
aws ec2 create-tags --resources $IGW_ID_2 --tags Key=Name,Value=igw-2 --region $REGION
aws ec2 create-tags --resources $IGW_ID_3 --tags Key=Name,Value=igw-3 --region $REGION

# Attach Internet Gateways to VPCs
aws ec2 attach-internet-gateway --vpc-id $VPC_ID_2 --internet-gateway-id $IGW_ID_2 --region $REGION
aws ec2 attach-internet-gateway --vpc-id $VPC_ID_3 --internet-gateway-id $IGW_ID_3 --region $REGION

# Create Route Tables
RT_ID_2=$(aws ec2 create-route-table --vpc-id $VPC_ID_2 --region $REGION --output text --query 'RouteTable.RouteTableId')
RT_ID_3=$(aws ec2 create-route-table --vpc-id $VPC_ID_3 --region $REGION --output text --query 'RouteTable.RouteTableId')

# Tag Route Tables
aws ec2 create-tags --resources $RT_ID_2 --tags Key=Name,Value=rt-2 --region $REGION
aws ec2 create-tags --resources $RT_ID_3 --tags Key=Name,Value=rt-3 --region $REGION

# Create Routes
aws ec2 create-route --route-table-id $RT_ID_2 --destination-cidr-block 0.0.0.0/0 --gateway-id $IGW_ID_2 --region $REGION
aws ec2 create-route --route-table-id $RT_ID_3 --destination-cidr-block 0.0.0.0/0 --gateway-id $IGW_ID_3 --region $REGION

# Associate Route Tables with Subnets
aws ec2 associate-route-table --subnet-id $SUBNET_ID_2_1 --route-table-id $RT_ID_2 --region $REGION
aws ec2 associate-route-table --subnet-id $SUBNET_ID_3_1 --route-table-id $RT_ID_3 --region $REGION

vpc_id=$(aws ec2 describe-vpcs --filters "Name=tag:Name,Values=vpc-1" --query "Vpcs[0].VpcId" --output text --region us-east-1)

# Create Security Groups
SEC_GROUP_ID_1=$(aws ec2 create-security-group --group-name sec-vpc1 --description "Security Group for VPC 1" --vpc-id $vpc_id --region $REGION --output text --query 'GroupId')
SEC_GROUP_ID_2=$(aws ec2 create-security-group --group-name sec-vpc2 --description "Security Group for VPC 2" --vpc-id $VPC_ID_2 --region $REGION --output text --query 'GroupId')
SEC_GROUP_ID_3=$(aws ec2 create-security-group --group-name sec-vpc3 --description "Security Group for VPC 3" --vpc-id $VPC_ID_3 --region $REGION --output text --query 'GroupId')

# Add Inbound Rules to Security Groups
aws ec2 authorize-security-group-ingress --group-id $SEC_GROUP_ID_1 --protocol -1 --cidr 0.0.0.0/0 --region $REGION
aws ec2 authorize-security-group-ingress --group-id $SEC_GROUP_ID_2 --protocol -1 --cidr 0.0.0.0/0 --region $REGION
aws ec2 authorize-security-group-ingress --group-id $SEC_GROUP_ID_3 --protocol -1 --cidr 0.0.0.0/0 --region $REGION
