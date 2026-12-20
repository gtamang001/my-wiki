---
description: "Hands-on SAA-C03 lab: a standard Global Accelerator with static Anycast IPs in front of an EC2 endpoint, plus traffic dials, endpoint weights, failover and how it compares with CloudFront and Route 53."
tags:
  - AWS
  - Global Accelerator
  - Networking
  - Exam Prep
---

# Lab 05: AWS Global Accelerator

Hands-on lab for the AWS Solutions Architect Associate (SAA-C03) exam: put two static Anycast IP addresses in front of an EC2 web server and see what Global Accelerator does (and doesn't do).

!!! info "Lab status"
    **Hands-on:** single-region standard accelerator, EC2 Apache endpoint, TCP listener, static IPv4 connectivity, endpoint health, managed ENIs, a connection-timing exercise (no measured results recorded).
    **Theory only:** regional failover, endpoint weights, traffic dials, custom routing, client IP preservation (not checked in Apache logs). An endpoint stop/start test was proposed but not confirmed.
    **Cleanup:** not yet confirmed.

Related notes: [Global Accelerator](../../notes/aws/network-services.md#aws-global-accelerator) · [Lab 04: CloudFront](cloudfront.md)

---

## Architecture

```mermaid
flowchart TD
  C[Client] --> A[Two static Anycast IPv4 addresses]
  A --> L[TCP listener port 80]
  L --> B[AWS global backbone]
  B --> G[Ohio endpoint group: dial 100%]
  G --> E[EC2 Apache: weight 128]
```

## Setup

Use an IAM Identity Center CLI profile and region `us-east-2`.

**EC2 instance** `ga-lab-web-01`: Amazon Linux 2023, t3.micro, 8 GiB gp3, public subnet with public IPv4. Security group `ga-lab-web-sg` allows HTTP 80 from anywhere; no SSH needed.

!!! warning
    Public HTTP from anywhere is only acceptable for a disposable lab instance.

User data:

```bash
#!/bin/bash
dnf install -y httpd
printf '<h1>Global Accelerator Lab</h1>\n<p>Region: us-east-2</p>\n' > /var/www/html/index.html
systemctl enable --now httpd
```

**Accelerator** `ga-lab-accelerator`:

| Setting | Value |
|---|---|
| Type | Standard, IPv4, Amazon-provided addresses |
| Listener | TCP port 80, no client affinity |
| Endpoint group | Ohio (`us-east-2`), traffic dial 100 % |
| Health check | HTTP, port 80, path `/`, interval 30 s, threshold 3 |
| Endpoint | The EC2 instance, weight 128 |

---

## Verification

Global Accelerator is a global service whose API lives in **`us-west-2`**, so its CLI calls pass `--region us-west-2` even though the endpoint is in Ohio.

```bash
export AWS_DEFAULT_REGION=us-east-2
# Set AWS_PROFILE to your own configured SSO profile first.
aws sts get-caller-identity
aws globalaccelerator list-accelerators --region us-west-2
GA_ARN=$(aws globalaccelerator list-accelerators --region us-west-2 --query "Accelerators[?Name=='ga-lab-accelerator'].AcceleratorArn | [0]" --output text)
LISTENER_ARN=$(aws globalaccelerator list-listeners --region us-west-2 --accelerator-arn "$GA_ARN" --query 'Listeners[0].ListenerArn' --output text)
aws globalaccelerator list-endpoint-groups --region us-west-2 --listener-arn "$LISTENER_ARN"
aws ec2 describe-network-interfaces --query 'NetworkInterfaces[].{ID:NetworkInterfaceId,Description:Description,Managed:RequesterManaged}' --output table
```

Expected: accelerator `DEPLOYED`, two IPv4 addresses, endpoint `HEALTHY`. Set `GA_IP` to either accelerator address and `EC2_IP` to the instance's public address:

```bash
curl -i "http://${GA_IP}/"
for HOST in "$EC2_IP" "$GA_IP"; do
  curl -s -o /dev/null -w 'Connect: %{time_connect}s TTFB: %{time_starttransfer}s Total: %{time_total}s\n' "http://${HOST}/"
done
```

Expected HTTP 200. Over a short distance the timings aren't a meaningful benchmark.

**If the endpoint is unhealthy**, check that Apache started, the security group, the endpoint port and the health check settings.

---

## Under the hood

| Mechanism | How it works |
|---|---|
| **Anycast entry** | BGP Anycast brings clients to the nearest AWS edge location. |
| **Split TCP** | TCP terminates at the edge; a separate connection runs to the backend over the AWS network. App TLS is **not** terminated by Global Accelerator. |
| **Managed ENIs** | AWS-managed ENIs in your VPC enable client IP preservation (supported for EC2 endpoints). Never delete them by hand. |
| **Traffic dial** | Share of the traffic *already headed for that region* (0–100 %), not a global percentage. |
| **Endpoint weight** | 0–255; relative distribution between endpoints **within** a region. |
| **Health-based failover** | New connections go to healthy endpoints, with no DNS change. Existing connections may need to reconnect. |
| **Fail-open** | If no endpoint is healthy, traffic is sent to all endpoints anyway. |
| **Custom routing** | Deterministic IP/port mapping to specific EC2 destinations in VPC subnets; no automatic health-based routing. |

---

## Enterprise architecture and exam takeaways

```mermaid
flowchart TD
  C[Customer] --> G[Global Accelerator static destination IPs]
  G --> L[Regional ALB]
  L --> E[EKS application]
  E --> N[Public NAT Gateway EIP]
  N --> V[External vendor API]
```

| Service | Role |
|---|---|
| **Global Accelerator** | Global TCP/UDP acceleration and fixed **inbound** addresses |
| **CloudFront** | HTTP content caching and delivery |
| **Route 53** | DNS routing and failover (subject to DNS caching) |
| **ALB** | Regional HTTP routing |
| **NLB** | Regional TCP/UDP with static IPs per AZ |
| **NAT Gateway EIP** | Fixed **outbound** source IP for partner allowlists |

!!! tip "Exam tip"
    Global Accelerator doesn't speed up outbound requests your app starts, and it never caches. "Static IPs + fast regional failover + UDP/gaming" → **Global Accelerator**. "Cache static content" → **CloudFront**. "Partner must allowlist our outbound IP" → **NAT Gateway with an Elastic IP**.

---

## Cleanup

1. In the Global Accelerator console, **disable** the accelerator and wait for it to deploy. Disabling alone does **not** stop billing.
2. Delete the endpoint group and listener if required, then delete the accelerator.
3. In EC2, terminate the instance and confirm its root EBS volume was deleted.
4. Once the managed ENIs are gone, delete the lab security group.

Don't delete unrelated resources or the default VPC.

```bash
aws globalaccelerator list-accelerators --region us-west-2 --query "Accelerators[?Name=='ga-lab-accelerator']"
aws ec2 describe-instances --filters Name=tag:Name,Values=ga-lab-web-01 Name=instance-state-name,Values=pending,running,stopping,stopped,shutting-down --query 'Reservations[].Instances[].InstanceId'
aws ec2 describe-security-groups --filters Name=group-name,Values=ga-lab-web-sg --query 'SecurityGroups[].GroupId'
```

Expected: empty arrays. Also check that the root volume and managed ENIs are gone.

**Cost:** an hourly fee per accelerator plus a data-transfer premium, on top of EC2, EBS and public IPv4 charges. These are estimates, not measured billing.

## Quick decision cheat sheet

| Scenario | Answer |
|---|---|
| Two fixed IPs for a global app | Global Accelerator |
| Fast multi-region failover without DNS TTL delays | Global Accelerator |
| UDP game traffic over the AWS backbone | Global Accelerator |
| Shift 20 % of a region's traffic away for maintenance | Traffic dial |
| Split traffic between endpoints in one region | Endpoint weights |
| Map each user to a specific EC2 instance/port | Custom routing accelerator |
| Cache static content at the edge | CloudFront |

## Official references

- [Global Accelerator developer guide](https://docs.aws.amazon.com/global-accelerator/latest/dg/what-is-global-accelerator.html)
- [Pricing](https://aws.amazon.com/global-accelerator/pricing/)
- [CLI reference](https://docs.aws.amazon.com/cli/latest/reference/globalaccelerator/)
