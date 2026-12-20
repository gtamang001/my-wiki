---
description: Hands-on, reproducible labs for disposable Kubernetes and cloud environments.
---

# Labs

My playground. These are hands-on experiments where breaking things is encouraged, as long as it happens on a **disposable** cluster or account and never on anything someone depends on. :test_tube:

| Lab | What it shows | Environment |
| --- | --- | --- |
| [Namespace isolation with Cilium](cilium-policy.md) | Same-namespace allow, other ingress denied | Any cluster with Cilium |
| [Istio Ambient egress](ambient-egress.md) | What Ambient enrollment does and doesn't block | Cluster with Istio Ambient |
| [EKS networking & storage](eks-networking-storage.md) | VPC CNI, EBS vs EFS vs S3 | AWS account |

## AWS (SAA-C03)

Hands-on labs from my Solutions Architect Associate prep. Each one has the architecture, what I tried and what happened, the exam takeaways, CLI commands to verify, and cleanup steps. Built in a personal sandbox account and torn down afterwards.

| Lab | What it shows | Related notes |
| --- | --- | --- |
| [01 · S3 Access Points](aws/s3-access-points.md) | Per-team access points on a shared bucket, VPC-only access, gateway endpoint | [Storage](../notes/aws/storage-services.md) |
| [02 · API Gateway](aws/api-gateway.md) | Lambda proxy, stages, versions and aliases, throttling, caching | [Application integration](../notes/aws/application-integrations-services.md) |
| [03 · EC2 Auto Scaling](aws/ec2-auto-scaling.md) | Self-healing ASG behind an ALB, health checks, four ways to scale, lifecycle hooks | [Application integration](../notes/aws/application-integrations-services.md) |
| [04 · CloudFront](aws/cloudfront.md) | Private S3 origin with OAC, cache headers, TTLs, invalidation | [Networking](../notes/aws/network-services.md) |
| [05 · Global Accelerator](aws/global-accelerator.md) | Static Anycast IPs, endpoint health, traffic dials vs weights | [Networking](../notes/aws/network-services.md) |

Kubernetes example manifests live in the [`examples/`](https://github.com/gtamang001/my-wiki/tree/main/examples) folder of the repository.
