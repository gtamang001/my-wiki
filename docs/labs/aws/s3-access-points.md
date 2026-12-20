---
description: "Hands-on SAA-C03 lab: share one S3 bucket between teams with per-app access points, block direct bucket access and restrict a VPC-only access point through a gateway endpoint."
tags:
  - AWS
  - S3
  - Security
  - Exam Prep
---

# Lab 01: S3 Access Points

Hands-on lab for the AWS Solutions Architect Associate (SAA-C03) exam. The question: how do S3 Access Points simplify authorization for several apps or teams sharing one bucket, and how do you limit access to a VPC?

!!! info "Lab status"
    **Hands-on:** shared bucket, two prefix-scoped access points, bucket policy denying direct access, VPC-only access point, S3 gateway endpoint.
    **Cleanup:** instructed but not independently verified.

Related notes: [S3 access points](../../notes/aws/storage-services.md#s3-access-points) · [VPC endpoints](../../notes/aws/network-services.md#aws-privatelink-vpc-endpoints)

---

## Architecture

```mermaid
flowchart LR
  F[Finance app] --> FA[finance-ap] --> FP["bucket/finance/"]
  E[Engineering app] --> EA[engineering-ap] --> EP["bucket/engineering/"]
  V[VPC workload] --> GW[S3 gateway endpoint] --> PA["private-ap (VPC only)"] --> B[Shared bucket]
```

## What I did

| Experiment | What it demonstrated |
|---|---|
| Created a shared S3 bucket with `finance/` and `engineering/` prefixes | Several teams can share storage without separate buckets. |
| Created `finance-ap` and `engineering-ap` | Each access point has its own policy, scoped to its team's prefix. |
| Bucket policy denying direct object `GetObject`/`PutObject` | Direct bucket access can be blocked while authorized access-point requests still work. |
| Created VPC-only `private-ap` | Network origin is restricted independently of IAM authorization. |
| Created S3 gateway endpoint `s3-lab-endpoint` | VPC workloads reach S3 without an internet gateway or NAT gateway. |

---

## Key settings and SAA takeaways

| Control | What it does |
|---|---|
| **Access point policy** | App-specific permissions. The bucket policy must also allow or delegate the access. Explicit denies always win. |
| **IAM policy** | Decides what the identity may do. An access point does **not** grant access by itself. |
| **Network origin** | `Internet` or `VPC`. A VPC-only access point rejects requests from outside that VPC. |
| **Endpoint policy** | An extra filter on S3 traffic through the endpoint. Doesn't replace IAM or bucket policies. |
| **Gateway endpoint** | Added to route tables, **no hourly charge**. Interface endpoints (PrivateLink) are billed per hour and per GB. |

- Access points **don't copy objects** or create separate storage. Each one is just a named network endpoint with its own policy.
- Common pattern: delegate access control to access points by having the bucket policy allow any access point owned by the account (`s3:DataAccessPointAccount` condition).

!!! tip "Exam tip"
    "Many apps or teams, one bucket, separate permissions, bucket policy getting too big" → **S3 Access Points**. "Reach S3 privately from a VPC at no extra cost" → **gateway endpoint**. "Reach S3 privately from on-premises over VPN/Direct Connect" → **interface endpoint**.

---

## CLI recall

```bash
aws s3control list-access-points --account-id "$ACCOUNT_ID"
aws s3api get-bucket-policy --bucket "$BUCKET"
aws ec2 describe-vpc-endpoints
```

## Cleanup

Delete the lab access points, gateway endpoint, bucket objects and bucket, then confirm they're gone.

## Quick decision cheat sheet

| Scenario | Answer |
|---|---|
| Separate permissions per app on a shared bucket | Access point per app |
| Only allow access from inside a VPC | VPC-only access point (+ gateway endpoint) |
| Stop apps from bypassing access points | Bucket policy denying direct access |
| Private S3 access from a VPC, no NAT, no extra cost | S3 gateway endpoint |
| Limit which buckets can be reached through the endpoint | Endpoint policy |
