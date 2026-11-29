---
description: One-page overview of the AWS Solutions Architect Associate (SAA-C03) exam, covering the services and decisions that matter in each of the four domains, from security and resilience to performance and cost.
tags:
  - AWS
  - Exam Prep
  - Cheat Sheet
---

# SAA-C03 Exam Domains Overview

Quick revision notes for the AWS Solutions Architect Associate exam: the whole exam on one page. Each domain lists the services and decisions that come up most, goes one layer deeper where questions get tricky, and ends with "if you see X, pick Y" tables. For the full detail, follow the links to the service pages.

| Domain | Weight | In one line |
|---|---|---|
| **1. Secure architectures** | 30% | Who can do what, keep traffic private, protect apps, encrypt everything |
| **2. Resilient architectures** | 26% | Scale out, decouple, survive failures, recover from disasters |
| **3. High-performing architectures** | 24% | Pick the right storage, compute, database, network and data pipeline |
| **4. Cost-optimized architectures** | 20% | Same result for less: purchase options, storage tiers, data transfer |

**Format:** 65 questions (50 scored), 130 minutes, pass mark 720/1000. Questions are scenarios; look for the keywords (*least operational overhead*, *most cost-effective*, *without code changes*), which usually decide between two otherwise correct answers.

---

## Domain 1: Design secure architectures

More detail: [Security services](security-services.md) · [Designing for security](designs-for-security.md)

### Shared responsibility

- **Security *of* the cloud** is AWS: hardware, data centres, the global network, managed service software.
- **Security *in* the cloud** is you: data, IAM, OS patching on EC2, security groups, encryption settings.

### Controlling access (who can do what)

| Building block | What it is |
|---|---|
| **IAM user** | A person or app with long-term credentials |
| **IAM group** | Users that share policies (no nested groups) |
| **IAM role** | Temporary credentials via **STS**, assumed by users, services or other accounts |
| **IAM policy** | JSON that allows or denies actions on resources |

- **Least privilege**: grant only what's needed. Default is deny, an explicit **Allow** grants access, and an explicit **Deny always wins**.
- **Two policy types**: **identity-based** (attached to a user/group/role) and **resource-based** (attached to the resource, e.g. S3 bucket policy, which can name another account).
- **Roles, STS and cross-account access**: create a role in account B that trusts account A; users in A **switch role** (STS `AssumeRole`) and get temporary credentials.
- **Multi-account governance**:
    - **AWS Organizations**: group accounts into OUs, consolidated billing.
    - **Service Control Policies (SCPs)**: set the *maximum* permissions for accounts in an OU. They never grant permissions and also apply to the account's root user.
    - **AWS Control Tower**: sets up a best-practice **landing zone**, **controls** (preventive via SCPs, detective via Config) and a compliance **dashboard**.
- **AWS RAM (Resource Access Manager)**: share resources such as subnets, Transit Gateways and Route 53 Resolver rules with other accounts, so you don't have to duplicate them.

### Federation (signing in with an existing identity)

| Who is signing in? | Answer |
|---|---|
| **Employees** into many AWS accounts | **IAM Identity Center** (SSO, permission sets) |
| Users in an **existing on-prem Active Directory** | **Directory Service**: AWS Managed Microsoft AD, or **AD Connector** (proxy, no sync) |
| **Customers** signing into your app | **Amazon Cognito** |

- Cognito **user pool** = sign-up/sign-in (authentication, returns JWTs). **Identity pool** = swaps that login for **temporary AWS credentials** (e.g. upload straight to S3).

### Network security

- **Systems Manager Session Manager**: shell into EC2 with **no SSH keys, no bastion, no port 22**, fully logged.
- **VPC endpoints** keep traffic to AWS services off the internet:

| | Gateway endpoint | Interface endpoint (PrivateLink) |
|---|---|---|
| Services | **S3 and DynamoDB only** | Most AWS services, your own and SaaS services |
| How | Entry in the route table | ENI with a private IP in your subnet |
| Cost | **Free** | Hourly plus per GB |
| From on-prem? | No | Yes (over VPN/Direct Connect) |

- **Connecting on-prem to AWS**:

| Option | Use when |
|---|---|
| **Site-to-Site VPN** | Encrypted IPsec over the internet; quick to set up, cheap |
| **Direct Connect** | Dedicated private line: consistent bandwidth and latency. Takes weeks; **not encrypted by default** (add VPN over DX or MACsec) |
| **Client VPN** | Individual users' laptops connecting to a VPC |

!!! tip "Exam tip"
    "Private, consistent, high bandwidth" → **Direct Connect**. "Encrypted *and* quick" → **Site-to-Site VPN**. "Resilient DX on a budget" → DX with a **VPN as backup**.

### Protecting applications

| Threat or need | Service |
|---|---|
| **DDoS** (layer 3/4) | **Shield Standard** (free, automatic). **Shield Advanced** adds 24/7 response team, layer 7 help and cost protection |
| **SQL injection, XSS, bad bots, rate limits** (layer 7) | **AWS WAF** on CloudFront, ALB, API Gateway, AppSync, Cognito |
| Same WAF/Shield/SG rules **across all accounts** | **Firewall Manager** |
| Stateful inspection / domain filtering **inside a VPC** | **AWS Network Firewall** |
| **Threat detection** (compromised instances, crypto mining, odd API calls) | **GuardDuty** (reads CloudTrail, VPC Flow Logs, DNS logs) |
| **Vulnerability scanning** (CVEs) on EC2, ECR images, Lambda | **Inspector** |
| **Sensitive data / PII** in S3 | **Macie** |
| **Investigate root cause** of a finding | **Detective** |
| **All findings in one place** plus best-practice checks | **Security Hub** |
| Store secrets with **automatic rotation** | **Secrets Manager** (Parameter Store is cheaper but has no built-in rotation) |

### Encryption

**At rest: KMS**

- **AWS managed keys**: free, AWS rotates them, but you can't change the key policy or share them across accounts.
- **Customer managed keys**: you control the key policy, rotation, disabling and **cross-account** use. Pick these when the question mentions control or audit.
- **CloudHSM**: dedicated, single-tenant **hardware** HSM; only you hold the keys (FIPS 140 Level 3).

**S3 encryption options** (new objects are encrypted with SSE-S3 by default):

| Option | Who manages the key |
|---|---|
| **SSE-S3** | S3, fully managed (default) |
| **SSE-KMS** | Your KMS key: access control plus a CloudTrail audit of each use |
| **DSSE-KMS** | Two layers of KMS encryption for strict compliance |
| **SSE-C** | You send the key with every request; AWS doesn't store it |
| **Client-side** | You encrypt before upload |

**In transit: ACM (AWS Certificate Manager)**. Free public TLS certificates with automatic renewal for ALB, CloudFront and API Gateway.

!!! tip "Keys vs certificates"
    **KMS = keys** for data at rest. **ACM = certificates** for HTTPS/TLS in transit.

### Protecting data and proving compliance

- **S3 Block Public Access**: account- or bucket-level switch that overrides any public ACL or policy. Leave it on.
- **S3 Object Lock**: WORM (write once, read many), needs versioning. **Governance mode** lets privileged users override it; **Compliance mode** means nobody can delete, not even root. Also **legal hold**.
- **AWS Backup**: central backup policies across EBS, RDS, DynamoDB, EFS and more, cross-region/cross-account copies, **Vault Lock** for immutable backups.
- **AWS Config**: records **what a resource looks like** over time and checks it against rules (e.g. "is this bucket public?").
- **AWS CloudTrail**: records **who did what, when** (every API call).
- **AWS Artifact**: download AWS compliance reports (SOC, PCI, ISO) for your auditors.

!!! tip "Config vs CloudTrail"
    "Who deleted the security group?" → **CloudTrail**. "What did the security group look like last Tuesday / is it compliant?" → **Config**.

---

## Domain 2: Design resilient architectures

More detail: [Compute](compute-services.md) · [Application integration](application-integrations-services.md) · [Databases](database-services.md) · [Networking](network-services.md)

The domain has five themes: **(1)** how applications scale, **(2)** splitting an app into independent parts, **(3)** serverless and containers, **(4)** keeping things running when something fails, **(5)** disaster recovery.

### 1. Scaling

- **Vertical** (bigger instance) has a ceiling and needs downtime. **Horizontal** (more instances) is **almost always the answer**.
- **Stateless servers**: keep session state out of the instance, in **ElastiCache** or **DynamoDB**, so any instance can serve any request and can be terminated safely.
- **Elastic Load Balancing**: which load balancer?

| | ALB | NLB | Gateway LB |
|---|---|---|---|
| Layer | 7 (HTTP/HTTPS, gRPC) | 4 (TCP/UDP/TLS) | 3 (IP packets) |
| Pick when | Path/host-based routing, microservices, containers, Lambda targets | **Static IP / Elastic IP**, millions of requests/s, ultra-low latency, non-HTTP | Route traffic through **third-party firewalls/IDS appliances** |

- **EC2 Auto Scaling Group (ASG)**: min/desired/max, spreads instances across AZs and replaces unhealthy ones. Scaling policies:

| Policy | How it works |
|---|---|
| **Target tracking** | Keep a metric at a value, e.g. CPU at 50%. Usually the default answer |
| **Step scaling** | Add more capacity the further the CloudWatch alarm is breached |
| **Scheduled** | Scale at a set time, e.g. every weekday at 08:00 |
| **Predictive** | ML forecast from past traffic; scales **before** the spike |

!!! tip "Exam tip"
    **Amazon EC2 Auto Scaling** scales EC2 only. **AWS Auto Scaling** is one place to scale many resources (EC2, ECS, DynamoDB, Aurora replicas).

### 2. Loose coupling (heavily tested)

Scaling alone isn't enough: if one component slows down or fails, it mustn't drag down the others. Put a buffer or a router between them.

**Amazon SQS** (queue, consumers **pull**, each message goes to **one** consumer):

| Feature | Know this |
|---|---|
| **Standard queue** | Nearly unlimited throughput, best-effort order, **at-least-once** (may arrive twice) |
| **FIFO queue** | **Exact order, exactly-once processing**, lower throughput (e.g. bank transactions) |
| **Visibility timeout** | Hides a message while a worker processes it (default 30 s); if not deleted in time it reappears |
| **Dead-letter queue (DLQ)** | Catches messages that keep failing after *maxReceiveCount* tries |
| **Long polling** | Waits up to 20 s for messages: fewer empty responses, lower cost |
| **Delay queue / retention** | Delay delivery up to 15 min; keep messages up to 14 days |

**Other integration services:**

| Service | Use it for |
|---|---|
| **SNS** | Pub/sub. **Pushes** a copy to **every subscriber** (SQS, Lambda, HTTP, email, SMS) |
| **SNS + SQS fan-out** | One event → several queues, each processed independently |
| **EventBridge** | Event bus: route events from AWS services, SaaS apps and your code by rules; also cron schedules |
| **Amazon MQ** | Managed ActiveMQ/RabbitMQ when **migrating an existing app** that uses AMQP, MQTT, STOMP or JMS (when not SQS/SNS) |
| **Step Functions** | Orchestrate steps with **retries, error handling, branching** and waits |
| **API Gateway** | Front door for APIs, usually backed by many Lambda functions: auth, throttling, caching |
| **Transfer Family** | Managed **SFTP/FTPS/FTP** server that writes straight to S3 or EFS |
| **AppFlow** | Move data between **SaaS apps** (Salesforce, Slack, Zendesk) and AWS with no code |

!!! tip "API Gateway vs ALB"
    Need **API keys, usage plans, per-client throttling, request validation against a schema or caching**? Only **API Gateway** does these. Just spreading HTTP traffic across targets? **ALB** (cheaper at high volume).

**When a single request fails:** retry with **exponential backoff and jitter** (wait 1 s, 2 s, 4 s… plus a random bit) so that clients don't all retry at the same moment.

### 3. Serverless and containers

| Option | Know this |
|---|---|
| **Lambda** | Event-driven, scales automatically, **max 15 minutes** per run, up to 10 GB memory. Longer jobs → containers |
| **ECS** | AWS's own container orchestrator; simpler |
| **EKS** | Managed **Kubernetes**; pick when the question says Kubernetes or portability |
| **ECR** | Private container image registry |
| **Fargate** | Serverless compute for **ECS and EKS**: no EC2 instances to manage |
| **ECS Anywhere / EKS Anywhere** | Run the same orchestration on **your own on-prem servers** |
| **Elastic Beanstalk** | Quickest way to deploy a web app (upload code; it builds EC2, ASG, ELB) |

### 4. Keeping data available

- **High availability** = recovers quickly with a short interruption. **Fault tolerance** = no interruption at all (more expensive).

**RDS Multi-AZ vs read replicas:**

| | Multi-AZ | Read replica |
|---|---|---|
| Purpose | **Availability** (survive an AZ failure) | **Read performance** (scale reads) |
| Replication | **Synchronous** | **Asynchronous** |
| Failover | Automatic, same endpoint | Manual **promotion** |
| Cross-region | No | Yes |

| Scenario | Answer |
|---|---|
| Survive an AZ failure | **RDS Multi-AZ** |
| Slow because of heavy reads (reports, dashboards) | **Read replicas** |
| Both | Multi-AZ **plus** read replicas |
| Survive a **Region** failure | **Cross-region read replica**, or **Aurora Global Database** |

- **Amazon Aurora**: 6 copies of data across 3 AZs, up to 15 read replicas, failover usually under 30 s, **Global Database** replicates to other regions in under 1 s.
- **RDS Proxy**: connection pooling for **"too many DB connections"**, typically from Lambda; also speeds up failover.
- **S3**: stores data across **at least 3 AZs** (except One Zone-IA). **Cross-Region Replication** (CRR) copies objects to another region; needs versioning.
- **DynamoDB global tables**: multi-region, **active-active** read/write.

### Route 53 routing policies

| Policy | Use for |
|---|---|
| **Simple** | One resource, no health checks |
| **Weighted** | Split traffic by percentage (A/B tests, canary) |
| **Latency** | Send users to the **fastest** region |
| **Geolocation** | By user's **country/continent** (language, legal/compliance) |
| **Geoproximity** | By **distance**, with a bias to grow/shrink a region's area |
| **Failover** | Active-passive: primary, then secondary when health check fails |
| **Multivalue answer** | Up to 8 healthy records returned (simple client-side load balancing) |
| **IP-based** | By the client's IP range |

### 5. Disaster recovery

- **RPO** (Recovery Point Objective) = how much **data** you can lose. **RTO** (Recovery Time Objective) = how long you can be **down**. Lower for both means higher cost.

| Strategy | What runs in the DR region | RTO / RPO | Cost |
|---|---|---|---|
| **Backup and restore** | Only backups | Hours | $ |
| **Pilot light** | Core data replicated (DB), servers off | Tens of minutes | $$ |
| **Warm standby** | A scaled-down full copy, always on | Minutes | $$$ |
| **Multi-site active-active** | Full copy serving live traffic | Near zero | $$$$ |

- **Elastic Disaster Recovery** continuously replicates servers for fast failover to AWS.

### Operations that support resilience

- **CloudFormation**: infrastructure as code; rebuild the same stack in another region on demand.
- **CloudWatch**: metrics, logs and alarms that trigger Auto Scaling and notifications.
- **X-Ray**: traces a request across services to find the slow or failing one.

### AI services (pick by keyword)

| Need | Service |
|---|---|
| Sentiment, key phrases, entities in text | **Comprehend** |
| Text → speech | **Polly** |
| Speech → text | **Transcribe** |
| Translate languages | **Translate** |
| Extract text, forms and tables from documents | **Textract** |
| Images/video: faces, objects, moderation | **Rekognition** |
| Chatbots (voice and text) | **Lex** |

---

## Domain 3: Design high-performing architectures

More detail: [Storage](storage-services.md) · [Compute](compute-services.md) · [Databases](database-services.md) · [Networking](network-services.md) · [Data, analytics & ML](data-analytics-ml-services.md)

How you choose **(1)** storage, **(2)** compute, **(3)** databases, **(4)** networking and **(5)** ways to move, stream and analyse large amounts of data. This domain has the most services.

### 1. Storage: block, file or object?

| Type | Service | Pick when |
|---|---|---|
| **Block** | **EBS** | Disk for **one EC2 instance** in **one AZ** (boot volumes, databases) |
| **File** | **EFS / FSx** | **Shared** file system mounted by many instances |
| **Object** | **S3** | Unlimited storage over HTTP: static sites, backups, data lakes |

**EBS**: lives in one AZ, backed up with **snapshots** (copy a snapshot to move a volume to another AZ/region).

| Volume type | Know this |
|---|---|
| **gp3** (general purpose SSD) | 3,000 IOPS / 125 MB/s baseline at any size; add IOPS and throughput **separately**. Default choice |
| **io2 Block Express** (provisioned IOPS SSD) | Most demanding databases; you choose the **exact IOPS** (up to 256,000); supports **Multi-Attach** |
| **st1** (throughput optimised HDD) | Large **sequential** reads/writes (big data, logs), cheaper |
| **sc1** (cold HDD) | Cheapest; data you rarely access |

- **Instance store**: physically attached disk with the **lowest latency and highest IOPS**, but **temporary**: data is lost when the instance stops. Use for caches, buffers and scratch data.

**EFS**: shared, elastic **NFS** file system for **Linux**, multi-AZ, scales automatically. Use the Infrequent Access tier with lifecycle rules to save money.

**Amazon FSx**, four file systems:

| FSx for… | Pick when |
|---|---|
| **Windows File Server** | **SMB**, Windows apps, Active Directory integration |
| **Lustre** | **HPC and machine learning**: very fast, can link to an S3 bucket |
| **NetApp ONTAP** | Multi-protocol (NFS, SMB, iSCSI); moving existing NetApp storage to AWS |
| **OpenZFS** | Moving existing ZFS/Linux file servers; snapshots and clones |

**S3 performance**: **multipart upload** (recommended over 100 MB), **S3 Transfer Acceleration** (fast uploads from far away via edge locations), **byte-range fetches** (parallel downloads), and spreading load across prefixes (each prefix handles 3,500 writes/5,500 reads per second).

### 2. Compute

- **EC2 instance families**: **general purpose** (M, T), **compute optimised** (C: batch, gaming, HPC), **memory optimised** (R, X: in-memory databases), **storage optimised** (I, D: high local IOPS), **accelerated** (P, G, Inf, Trn: GPUs and ML).
- **Placement groups**:

| Type | Pick when |
|---|---|
| **Cluster** | Instances packed close in **one AZ**: lowest latency, highest throughput (HPC) |
| **Spread** | Each instance on separate hardware (max 7 per AZ): critical instances that mustn't fail together |
| **Partition** | Groups of instances on separate racks: large distributed systems (Hadoop, Cassandra, Kafka) |

- **Enhanced networking (ENA)** for higher bandwidth; **Elastic Fabric Adapter (EFA)** for tightly coupled HPC and ML training.
- **Lambda** for short event-driven work; more memory also gives more CPU. **Provisioned concurrency** removes cold starts.

### 3. Databases

| Need | Answer |
|---|---|
| Relational, standard engines (MySQL, PostgreSQL, Oracle, SQL Server) | **RDS** |
| Relational with higher performance, more replicas, global | **Aurora** (Aurora Serverless v2 for unpredictable load) |
| Key-value, single-digit ms at any scale, serverless | **DynamoDB** (on-demand or provisioned capacity) |
| DynamoDB reads in **microseconds** | **DAX** (DynamoDB Accelerator) |
| Cache in front of any database, session store | **ElastiCache**: **Redis/Valkey** (replication, persistence, sorted sets) or **Memcached** (simple, multi-threaded) |
| Data warehouse, complex SQL analytics over TBs/PBs | **Redshift** |
| Graph (social networks, fraud rings) | **Neptune** |
| MongoDB-compatible documents | **DocumentDB** |
| Time series (IoT, metrics) | **Timestream** |
| Apache Cassandra-compatible | **Keyspaces** |
| Immutable, verifiable ledger | QLDB (closing; use Aurora PostgreSQL for new designs) |

### 4. Networking and content delivery

| Need | Answer |
|---|---|
| Cache static/dynamic content close to users, HTTP | **CloudFront** (edge locations; origin can be S3 with **OAC**, ALB, EC2) |
| Fast global route for **TCP/UDP**, **2 static anycast IPs**, fast regional failover | **Global Accelerator** |
| Connect many VPCs and on-prem networks (hub and spoke) | **Transit Gateway** |
| Connect two VPCs directly | **VPC peering** (not transitive) |
| Low-latency compute near users in big cities / 5G | Local Zones / Wavelength |

!!! tip "CloudFront vs Global Accelerator"
    Caching HTTP content → **CloudFront**. Non-HTTP (gaming, VoIP), static IPs, or fast failover between regions → **Global Accelerator**.

### 5. Moving, streaming and analysing data

| Need | Answer |
|---|---|
| Real-time streams, multiple consumers, replay, custom processing | **Kinesis Data Streams** |
| Load streaming data into S3/Redshift/OpenSearch with **no code** (near real time) | **Amazon Data Firehose** |
| Managed **Kafka** | **MSK** |
| Serverless ETL and **data catalog** | **Glue** |
| SQL queries **directly on S3** (serverless, pay per scan) | **Athena** (use Parquet and partitions to cut cost) |
| Big data frameworks (Spark, Hadoop, Hive) | **EMR** |
| Build and secure a data lake with fine-grained permissions | **Lake Formation** |
| Dashboards and BI | **QuickSight** |
| Search, log analytics | **OpenSearch Service** |
| Copy files on-prem ↔ AWS online | **DataSync** |
| TBs–PBs offline, poor bandwidth | **Snowball Edge** |

---

## Domain 4: Design cost-optimized architectures

More detail: [Management & governance](management-governance-services.md) · [Storage](storage-services.md) · [Migration & transfer](migration-services.md)

### EC2 purchase options

| Option | Discount | Pick when |
|---|---|---|
| **On-Demand** | None | Short, unpredictable, can't be interrupted |
| **Savings Plans** | Up to ~72% | Commit to **$/hour for 1 or 3 years**. **Compute SP** covers EC2, Fargate and Lambda in any region; **EC2 Instance SP** is one family in one region, bigger discount |
| **Reserved Instances** | Up to ~72% | Steady usage on a specific instance type (**Standard**, or **Convertible** to change type) |
| **Spot** | Up to 90% | **Fault-tolerant, interruptible** work: batch, CI, big data, stateless web behind ASG (2-minute warning) |
| **Dedicated Hosts** | – | **Bring your own per-socket/per-core licences**, compliance on a physical server |
| **Dedicated Instances** | – | Hardware not shared with other customers (no host-level control) |
| **On-Demand Capacity Reservations** | None | Guarantee capacity in an AZ, no commitment |

!!! tip "Exam tip"
    Steady baseline → **Savings Plans/RIs**, spiky top-up → **On-Demand**, interruptible → **Spot**. Mixed fleet in one ASG → **mixed instances policy** with Spot and On-Demand.

### Storage cost

- **S3 storage classes**: Standard → Standard-IA → One Zone-IA (re-creatable data) → Glacier Instant Retrieval (ms) → Glacier Flexible Retrieval (minutes–hours) → **Glacier Deep Archive** (cheapest, 12–48 h).
- **S3 Intelligent-Tiering**: unknown or changing access patterns; moves objects automatically.
- **Lifecycle rules**: move or expire objects by age (e.g. IA after 30 days, Deep Archive after 1 year).
- **S3 Requester Pays**: the downloader pays the transfer cost.
- **EBS**: migrate **gp2 → gp3** (about 20% cheaper), delete unattached volumes, archive old snapshots.

### Compute, database and network cost

- **Right-size** with **Compute Optimizer**; use **Graviton** instances for better price/performance.
- **Serverless** (Lambda, Fargate, Aurora Serverless, DynamoDB on-demand) for idle or spiky workloads: pay only when used.
- **Data transfer**: inbound is free; same-AZ traffic over private IPs is free; cross-AZ and cross-region cost money; internet egress costs the most.
- **NAT Gateway** charges per GB: send S3/DynamoDB traffic through a **free gateway endpoint** instead.
- **CloudFront** reduces origin egress cost and load.

### Cost management tools

| Tool | Use for |
|---|---|
| **Cost Explorer** | Visualise and forecast spend; RI/Savings Plans recommendations |
| **AWS Budgets** | Alerts (and actions) when cost or usage crosses a threshold |
| **Cost and Usage Report / Data Exports** | Most detailed billing data, query with Athena |
| **Cost Anomaly Detection** | ML alerts on unusual spend |
| **Cost allocation tags** | Break costs down by team/project |
| **Trusted Advisor** | Checks for idle resources, underused RIs and more |
| **Organizations consolidated billing** | One bill, combined volume discounts, shared RIs/SPs |

---

## Quick decision cheat sheet

| Scenario | Answer |
|---|---|
| Give EC2/Lambda access to S3 | IAM role |
| Limit what whole accounts can do | SCP |
| Employee SSO across accounts | IAM Identity Center |
| Customer sign-in for a mobile app | Cognito user pool (+ identity pool for AWS access) |
| Shell into EC2 with no SSH or bastion | Session Manager |
| Private access to S3 from a VPC, free | Gateway endpoint |
| Block SQL injection | WAF |
| Find PII in S3 | Macie |
| Rotate DB credentials | Secrets Manager |
| Who made this API call? | CloudTrail |
| Make backups undeletable | S3 Object Lock (compliance mode) / Backup Vault Lock |
| Decouple tiers, absorb spikes | SQS |
| Strict ordering, no duplicates | SQS FIFO |
| One event to many consumers | SNS fan-out (or EventBridge) |
| Workflow with retries and branching | Step Functions |
| Job longer than 15 minutes | ECS/EKS on Fargate (or Batch) |
| Survive AZ failure for RDS | Multi-AZ |
| Too many DB connections from Lambda | RDS Proxy |
| Global active-active NoSQL | DynamoDB global tables |
| Lowest-latency region for users | Route 53 latency routing |
| Lowest RTO/RPO, cost no object | Multi-site active-active |
| Shared Linux file system | EFS |
| Windows SMB shares | FSx for Windows File Server |
| HPC scratch file system linked to S3 | FSx for Lustre |
| Lowest latency between HPC instances | Cluster placement group |
| Microsecond DynamoDB reads | DAX |
| Static IPs, non-HTTP global traffic | Global Accelerator |
| SQL on S3 without servers | Athena |
| Stream to S3 with no code | Data Firehose |
| Cheapest archive, 12-hour restore is fine | S3 Glacier Deep Archive |
| Unknown access pattern | S3 Intelligent-Tiering |
| Interruptible batch at lowest cost | Spot Instances |
| Steady usage across EC2, Fargate and Lambda | Compute Savings Plan |
| High NAT Gateway bill from S3 traffic | S3 gateway endpoint |
| Alert when spend exceeds $X | AWS Budgets |
