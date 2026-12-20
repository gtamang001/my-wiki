---
description: Reference notes, cheat sheets and study notes organized by subject.
---

# Notes

Cheat sheets and study notes, grouped by subject. They're written for quick revision: main points first, tables wherever they help, and exam tips for the bits that are easy to mix up.

## Kubernetes

- [Journey of a network packet](../blog/posts/2026-12-07-kubernetes-packet-journey.md) (blog post): follow a packet from a Pod to the internet and back, through Services, Ingress and network policies, with commands to observe and debug each step.
- [Operational checklist](kubernetes/operational-checklist.md): read-only `kubectl` checks for workloads, services, policy and cluster health.

## Networking

- [Networking commands](networking/commands.md): essential commands and a layer-by-layer triage order.

## AWS

Want to see these in practice? The [AWS hands-on labs](../labs/index.md#aws-saa-c03) walk through S3 Access Points, API Gateway, Auto Scaling, CloudFront and Global Accelerator.

- [SAA-C03 exam domains overview](aws/saa-c03-exam-domains-overview.md): the whole Solutions Architect Associate exam on one page, domain by domain, with decision tables. Start here.
- [Zing cheat sheet](aws/zing-cheatsheet.md): a quick-lookup directory of the under-the-radar services, each with a one-to-five-word reminder of what it's for.
- [Compute services](aws/compute-services.md): EC2, Elastic Beanstalk, Lightsail, ECS, EKS, ECR, App Runner, Batch, Lambda, SAM, Amplify and hybrid options such as Outposts.
- [Storage services](aws/storage-services.md): EBS, instance store, EFS, FSx, S3 storage classes, versioning and access points, AWS Backup and Storage Gateway.
- [Network services](aws/network-services.md): VPC, subnets, routing, NAT, security groups and NACLs, load balancers, VPN, Direct Connect, Transit Gateway, PrivateLink, CloudFront and Route 53.
- [Database services](aws/database-services.md): RDS, Aurora, RDS Proxy, Redshift, DynamoDB, DAX, ElastiCache, MemoryDB and the purpose-built databases.
- [Application integration](aws/application-integrations-services.md): Auto Scaling, ELB, API Gateway, SNS/SQS, Amazon MQ, EventBridge, SES and the workflow services.
- [Data, analytics & ML](aws/data-analytics-ml-services.md): Kinesis, MSK, Glue, EMR, Lake Formation, Athena, QuickSight, SageMaker and the AI services.
- [Security](aws/security-services.md): IAM, Identity Center, Cognito, CloudTrail, Config, GuardDuty, Inspector, Macie, KMS, WAF, Shield and Network Firewall.
- [Designing for security](aws/designs-for-security.md): the SAPTRAP design principles, the seven security areas, the shared responsibility model and securing a VPC.
- [Management & governance](aws/management-governance-services.md): CloudFormation, CDK, CloudWatch, X-Ray, Trusted Advisor, Compute Optimizer, Organizations and Control Tower.
- [Migration & transfer](aws/migration-services.md): Application Migration Service, DMS, Elastic Disaster Recovery, DataSync, Transfer Family and the Snow Family.
