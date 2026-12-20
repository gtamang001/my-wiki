---
description: "Hands-on SAA-C03 lab: a self-healing, auto-scaling Apache fleet behind an ALB, covering health checks, target tracking, step and scheduled scaling, and lifecycle hooks."
tags:
  - AWS
  - EC2
  - Auto Scaling
  - Exam Prep
---

# Lab 03: EC2 Auto Scaling Group

Hands-on lab for the AWS Solutions Architect Associate (SAA-C03) exam. I built a self-healing, auto-scaling Apache fleet behind an Application Load Balancer, configured it in the console and verified it with the CLI.

!!! info "Lab status"
    **Hands-on:** self-healing, EC2 vs ELB health checks, target tracking, step scaling, scheduled scaling, launch lifecycle hook.
    **Theory only:** termination hooks, predictive scaling, instance refresh, warm pools, mixed instances, capacity rebalancing.
    **Cleanup:** instructed but not independently verified.

Related notes: [EC2 Auto Scaling](../../notes/aws/application-integrations-services.md#ec2-auto-scaling) · [Compute services](../../notes/aws/compute-services.md)

---

## Architecture

```mermaid
flowchart LR
  C[Client] --> ALB["Internet-facing ALB<br/>HTTP:80"]
  ALB --> TG["Target group<br/>HTTP:80 /health"]
  TG --> A[EC2 in AZ A]
  TG --> B[EC2 in AZ B]
  CW[CloudWatch metrics] --> P[Scaling policies] --> ASG[Auto Scaling group]
  LT[Launch template] --> ASG
  ASG --> A
  ASG --> B
  TG -. health checks .-> ASG
```

ALB health checks only trigger replacement when **ELB health checks are enabled** on the ASG.

Set up the CLI first (use your own SSO profile; see [AWS CLI with IAM Identity Center](#cli-setup) below):

```bash title="CLI setup"
export AWS_PROFILE=your-sso-profile AWS_DEFAULT_REGION=us-east-2 AWS_PAGER=""
aws sso login --profile "$AWS_PROFILE"
aws sts get-caller-identity
```

---

## 1. Build the infrastructure

| Resource | Settings |
|---|---|
| **Network** | Default VPC, two public subnets in different AZs. A lab shortcut to avoid NAT charges; production usually puts app instances in private subnets. |
| **EC2 SG** `asg-lab-ec2-sg` | First HTTP + SSH from My IP. After the ALB exists: HTTP **from the ALB SG only**, SSH from My IP, all outbound. |
| **Launch template** `asg-lab-template` v1 | Amazon Linux 2023 x86, t3.micro, existing key pair, EC2 SG, no fixed subnet, 8 GiB gp3 root (delete on termination), **IMDSv2 required**, detailed monitoring, Standard CPU credits. Tags `Name=asg-lab-worker`, `Project=asg-lab`. |
| **ASG** `asg-lab-group` | Template v1, two AZs, On-Demand, min/desired/max = **1/1/3**, EC2 health checks, 120 s grace period, 120 s default warmup, group metrics on. |
| **ALB SG** `asg-lab-alb-sg` | Inbound HTTP from My IP; outbound HTTP to the EC2 SG. |
| **Target group** `asg-lab-tg` | Instance targets, HTTP/80, path `/health`, success 200, interval 10 s, timeout 5 s, healthy/unhealthy threshold 2, deregistration delay 30 s. |
| **ALB** `asg-lab-alb` | Internet-facing, IPv4, two AZs, HTTP listener → target group. Attach the target group **to the ASG** (no manual registration), then set desired = 2. |

User data (uses IMDSv2 tokens to print the instance ID and AZ):

```bash
#!/bin/bash
set -euxo pipefail
dnf install -y httpd
TOKEN=$(curl -fsS -X PUT http://169.254.169.254/latest/api/token -H 'X-aws-ec2-metadata-token-ttl-seconds: 21600')
ID=$(curl -fsS -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/instance-id)
AZ=$(curl -fsS -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/placement/availability-zone)
printf '<h1>ASG Lab V1</h1>\n<p>Instance ID: %s</p>\n<p>Availability Zone: %s</p>\n' "$ID" "$AZ" > /var/www/html/index.html
echo OK > /var/www/html/health
systemctl enable --now httpd
```

Verify:

```bash
TG_ARN=$(aws elbv2 describe-target-groups --names asg-lab-tg --query 'TargetGroups[0].TargetGroupArn' --output text)
ALB_DNS=$(aws elbv2 describe-load-balancers --names asg-lab-alb --query 'LoadBalancers[0].DNSName' --output text)
aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names asg-lab-group
aws elbv2 describe-target-health --target-group-arn "$TG_ARN"
curl "http://$ALB_DNS/"
```

---

## 2. Experiments and results

| Experiment | How to reproduce | Result / lesson |
|---|---|---|
| Infrastructure self-healing | Terminate one EC2 instance directly | ASG launches a replacement to keep desired capacity. |
| Application failure | SSH to one of two instances; `sudo systemctl stop httpd` | ALB marks the target unhealthy, but with **EC2-only health checks the ASG does not replace it**. |
| Application self-healing | Enable ELB health checks on the ASG while Apache is stopped | ASG replaces the failed instance; the new one registers automatically. |
| Target tracking | Average CPU target 40 %, scale-in enabled | Scaled out to 3 and back in to 1 on its own. AWS manages the alarms. |
| Step scaling | Remove target tracking; create high/low CPU alarms and separate policies | Scaled out to 3, then in 3 → 2 → 1. |
| Scheduled scaling | Remove step policies/alarms; one-time actions desired = 3, then desired = 1, 10 min apart | Capacity changes with no CPU load at all. |
| Launch lifecycle hook | Create hook, desired 1 → 2, inspect `Pending:Wait`, approve | New instance waits for custom validation before entering service. |

### Scaling settings

| Policy | Settings |
|---|---|
| Target tracking `asg-lab-cpu-target` | Average CPU 40 %, warmup 120 s |
| Step scaling, scale-out | Alarm CPU ≥ 50 %, 1-min period, 2 of 2 datapoints. Add 1 for 50 – <70 %, add 2 for ≥ 70 %. |
| Step scaling, scale-in | Alarm CPU < 20 %, 1-min period, 3 of 3 datapoints. Remove 1. |

These are the proposed settings for reproducing the lab; the exact saved scale-out adjustment wasn't independently verified. **Delete competing policies between experiments.**

### Generating load

On the instance(s), create bounded CPU load (needs enough CPU credits on a t3):

```bash
for i in $(seq 1 $(nproc)); do
  nohup timeout 300 yes >/dev/null 2>&1 &
done
top
```

From your laptop, watch scaling and alarms:

```bash
aws autoscaling describe-scaling-activities --auto-scaling-group-name asg-lab-group --max-items 5
aws autoscaling describe-policies --auto-scaling-group-name asg-lab-group
aws cloudwatch describe-alarms --alarm-name-prefix asg-lab
aws elbv2 describe-target-health --target-group-arn "$TG_ARN"
```

### Lifecycle hook

Create `asg-lab-launch-hook` (instance launch, 300 s timeout, default result `CONTINUE`). Raise desired to 2, find the waiting instance, check Apache over SSH, then approve:

```bash
WAIT_INSTANCE=$(aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names asg-lab-group --query "AutoScalingGroups[0].Instances[?LifecycleState=='Pending:Wait'].InstanceId | [0]" --output text)
aws autoscaling complete-lifecycle-action --lifecycle-hook-name asg-lab-launch-hook --auto-scaling-group-name asg-lab-group --instance-id "$WAIT_INSTANCE" --lifecycle-action-result CONTINUE
```

A termination hook works the same way with `Terminating:Wait`, running cleanup before approval (not run in this lab). In production, automate it with EventBridge, Lambda and Systems Manager.

---

## 3. Exam recall

| Concept | Remember |
|---|---|
| EC2 health check | Infrastructure only (instance status checks) |
| ELB health check | App-aware; replaces instances only when enabled on the ASG |
| Target tracking | Keep a metric at a target, like a thermostat |
| Step scaling | Bigger adjustments for bigger alarm breaches |
| Scheduled scaling | Known times (e.g. 9 am weekdays) |
| Predictive scaling | Forecasts recurring demand from history |
| Health check grace period | Delays health-based replacement while an instance boots |
| Instance warmup | Keeps new instances out of scaling metrics until stable |
| Deregistration delay | Lets in-flight connections drain from the ALB |
| Lifecycle hook | Pauses launch/terminate for custom work |
| Instance refresh | Rolling rollout of a new template/AMI |
| Warm pool | Pre-initialized instances for faster scale-out |
| Mixed instances policy | Combine instance types and Spot/On-Demand |
| Capacity rebalancing | Replaces Spot instances proactively when interruption risk rises |

!!! tip "Exam tip"
    "Instance is running but the app is down and it's never replaced" → enable **ELB health checks** on the ASG. Production HA means **at least two instances across AZs**; min = 1 here was only to save cost.

---

## 4. Cleanup

Delete only lab resources, in the right account and region:

1. Lifecycle hooks and scheduled actions (if any), then the ASG (force delete if needed). Wait for instances to terminate.
2. The ALB (wait for deletion), then the target group, launch template and any manual CloudWatch alarms.
3. Remove the security groups' references to each other, then delete both lab SGs.
4. Check for leftover EBS volumes, public IPv4/Elastic IPs and ENIs from the lab.

Don't delete the default VPC, your key pair or the IAM Identity Center configuration.

```bash
aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names asg-lab-group
aws ec2 describe-instances --filters Name=tag:Name,Values=asg-lab-worker Name=instance-state-name,Values=pending,running,stopping,stopped
aws elbv2 describe-load-balancers --names asg-lab-alb
aws elbv2 describe-target-groups --names asg-lab-tg
aws ec2 describe-launch-templates --launch-template-names asg-lab-template
aws cloudwatch describe-alarms --alarm-name-prefix asg-lab
aws ec2 describe-security-groups --filters Name=group-name,Values=asg-lab-ec2-sg,asg-lab-alb-sg
```

Expected: empty results or "not found" errors.

## Quick decision cheat sheet

| Scenario | Answer |
|---|---|
| Replace instances whose app stops responding | ELB health checks on the ASG |
| Keep average CPU around 50 % | Target tracking |
| Scale harder for bigger spikes | Step scaling |
| Traffic jumps every Monday 9 am | Scheduled (or predictive) scaling |
| Run a script before an instance takes traffic | Launch lifecycle hook |
| Ship logs before an instance terminates | Termination lifecycle hook |
| Roll out a new AMI across the group | Instance refresh |
| Scale out faster when apps boot slowly | Warm pool |
| Instances reachable only through the ALB | EC2 SG allows HTTP from the ALB SG only |

## CLI setup

The CLI commands above assume an [IAM Identity Center](../../notes/aws/security-services.md) profile. Export `AWS_PROFILE` in `~/.zshrc` **or** name the profile `[default]` in `~/.aws/config`, not both; otherwise the CLI looks for a profile that no longer exists.
