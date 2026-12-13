---
description: A quick-lookup directory of the lesser-known AWS services for the Solutions Architect exam, each with a memorable one-to-five-word "zing".
tags:
  - AWS
  - Cheat Sheet
  - Exam Prep
---

# AWS Zing Cheat Sheet

Quick revision directory for the Solutions Architect exam. The big services (EC2, S3, Lambda, IAM, VPC, RDS, DynamoDB, CloudWatch) are left out on purpose: you won't forget those. This page is for the ones that fly **under the radar** and then show up as the right answer. Each one gets a short "zing" to jog the memory. For the full story, follow the links to the topic pages.

---

## AI & machine learning

| Service | Zing |
| --- | --- |
| **Polly** | Text → speech |
| **Transcribe** | Speech → text |
| **Translate** | Language translation |
| **Comprehend** | NLP: sentiment, entities, PII |
| **Comprehend Medical** | Medical text NLP |
| **Lex** | Chatbots ("Alexa, remember Lex") |
| **Rekognition** | Image & video recognition |
| **Textract** | Text from scanned documents |
| **Kendra** | Smart document search |
| **Personalize** | Recommendations ("you may like…") |
| **Forecast** | Time-series predictions |
| **Fraud Detector** | Online fraud detection |
| **Augmented AI (A2I)** | Human review of ML |
| **SageMaker AI** | Build, train, deploy ML |
| **Bedrock** | Generative AI foundation models |
| **Q** | GenAI work assistant |

!!! tip "Exam tip"
    Text **in** a picture → **Rekognition**. Text **from** a form/PDF → **Textract**. Meaning **of** text → **Comprehend**.

---

## Security, identity & compliance

| Service | Zing |
| --- | --- |
| **GuardDuty** | ML threat detector (logs) |
| **Inspector** | Vulnerability scanner (EC2, ECR, Lambda) |
| **Macie** | Find PII in S3 |
| **Detective** | Investigate root cause |
| **Security Hub** | Central security dashboard |
| **Security Lake** | Security data lake |
| **WAF** | Layer 7: SQLi, XSS |
| **Shield** | DDoS protection |
| **Network Firewall** | VPC-level firewall |
| **Firewall Manager** | WAF/Shield rules org-wide |
| **KMS** | Managed encryption keys |
| **CloudHSM** | Your own dedicated HSM |
| **Secrets Manager** | Auto-rotating secrets |
| **Certificate Manager (ACM)** | Free SSL/TLS certs |
| **Private CA** | Your own internal CA |
| **Cognito** | App user login |
| **Directory Service** | Managed Microsoft AD |
| **IAM Identity Center** | Workforce single sign-on |
| **Resource Access Manager (RAM)** | Share resources across accounts |
| **Verified Access** | VPN-less app access |
| **Verified Permissions** | App permissions (Cedar) |
| **Artifact** | Download compliance reports |
| **Audit Manager** | Collect audit evidence |

!!! tip "Exam tip"
    **GuardDuty** = threats happening now. **Inspector** = weak spots (CVEs). **Macie** = sensitive data in S3. **Detective** = "why did it happen?"

---

## Management, governance & cost

| Service | Zing |
| --- | --- |
| **CloudTrail** | Who called which API |
| **Config** | What changed, compliant? |
| **Systems Manager** | Ops toolbox: patch, run, params |
| **AppConfig** | Feature flags, safe config |
| **X-Ray** | Trace requests end to end |
| **Managed Grafana** | Managed dashboards |
| **Managed Prometheus** | Container metrics |
| **Trusted Advisor** | Best-practice checks |
| **Compute Optimizer** | Right-sizing recommendations |
| **Health Dashboard** | AWS outages affecting you |
| **Organizations** | Multi-account + SCP guardrails |
| **Control Tower** | Landing zone autopilot |
| **Service Catalog** | Pre-approved products menu |
| **License Manager** | Track software licenses |
| **CloudFormation** | Infrastructure as code (YAML) |
| **CDK** | IaC in real code |
| **Cost Explorer** | Visualise spend |
| **Budgets** | Spend alerts |
| **Cost and Usage Report** | Most detailed billing data |
| **Savings Plans** | Commit $/hour, save |

!!! tip "Exam tip"
    **CloudTrail** = *who did it*. **Config** = *what it looked like and whether it's compliant*. **Systems Manager Parameter Store** = free config/secrets; **Secrets Manager** = paid, **rotates**.

---

## Migration & transfer

| Service | Zing |
| --- | --- |
| **Data Transfer Terminal** | Physical upload location (bring drives) |
| **Snowball Edge** | Offline data box (physical) |
| **DataSync** | Online bulk copy |
| **Transfer Family** | SFTP/FTPS/FTP into S3/EFS |
| **Storage Gateway** | On-prem ↔ cloud storage bridge |
| **S3 Transfer Acceleration** | S3 upload/download speeder |
| **Database Migration Service (DMS)** | Move databases |
| **Schema Conversion Tool (SCT)** | Convert DB engine schema |
| **Application Migration Service (MGN)** | Lift-and-shift servers |
| **Elastic Disaster Recovery (DRS)** | Server DR replication |
| **Application Discovery Service** | On-prem inventory |
| **Migration Hub** | Track migration progress |

!!! tip "Exam tip"
    Slow/no network or tens of TB+ → **Snowball / Data Transfer Terminal**. Good network, recurring → **DataSync**. Partners need SFTP → **Transfer Family**. Keep using on-prem apps → **Storage Gateway**.

!!! note "Snow Family changes"
    Snowmobile and Snowcone are retired, and Snowball Edge is no longer offered to new customers. Expect older exam questions to still mention them, so know what they did.

---

## Networking & edge

| Service | Zing |
| --- | --- |
| **Global Accelerator** | Static anycast IPs, TCP/UDP |
| **Transit Gateway** | Hub for many VPCs |
| **PrivateLink** | Private service endpoint |
| **Direct Connect** | Dedicated private line |
| **Site-to-Site VPN** | Encrypted tunnel to on-prem |
| **Client VPN** | Laptop VPN into VPC |
| **Route 53 Resolver** | Hybrid DNS forwarding |
| **VPC Lattice** | Service-to-service networking |
| **Cloud WAN** | Managed global WAN |
| **Outposts** | AWS rack on-prem |
| **Local Zones** | AWS near a city |
| **Wavelength** | AWS inside 5G networks |

!!! tip "Exam tip"
    HTTP caching → **CloudFront**. Non-HTTP (gaming, IoT, UDP) or **static IPs** with fast failover → **Global Accelerator**.

---

## Compute & containers

| Service | Zing |
| --- | --- |
| **Fargate** | Serverless containers |
| **ECS** | AWS container orchestrator |
| **EKS** | Managed Kubernetes |
| **ECR** | Container image registry |
| **App Runner** | Code → web app, zero ops |
| **Elastic Beanstalk** | Upload code, AWS runs it |
| **Lightsail** | Simple cheap VPS |
| **Batch** | Batch jobs at scale |
| **Amplify** | Full-stack web/mobile apps |

---

## Storage

| Service | Zing |
| --- | --- |
| **EFS** | Shared Linux NFS |
| **FSx for Windows File Server** | Windows SMB share + AD |
| **FSx for Lustre** | HPC super-fast files |
| **FSx for NetApp ONTAP** | NetApp, multi-protocol |
| **FSx for OpenZFS** | ZFS/NFS, lift and shift |
| **AWS Backup** | Central backup policies |

!!! tip "Exam tip"
    Windows → **FSx for Windows**. HPC / ML training with S3 → **FSx for Lustre**. Linux, many instances → **EFS**.

---

## Databases

| Service | Zing |
| --- | --- |
| **Aurora Serverless** | Auto-scaling relational DB |
| **RDS Proxy** | Connection pooling |
| **ElastiCache** | In-memory cache (Redis/Memcached) |
| **MemoryDB** | Durable Redis database |
| **DAX** | DynamoDB microsecond cache |
| **Redshift** | Data warehouse (OLAP) |
| **Neptune** | Graph database |
| **DocumentDB** | MongoDB-compatible |
| **Keyspaces** | Cassandra-compatible |
| **Timestream** | Time-series database |

!!! note "Retired"
    **QLDB** (ledger database) has been discontinued. If an older question asks for an immutable ledger, QLDB was the answer.

---

## Analytics & data

| Service | Zing |
| --- | --- |
| **Athena** | SQL on S3, serverless |
| **Glue** | Serverless ETL + catalog |
| **Glue DataBrew** | No-code data cleaning |
| **EMR** | Managed Hadoop/Spark |
| **Kinesis Data Streams** | Real-time streaming |
| **Data Firehose** | Stream → S3/Redshift loader |
| **Managed Service for Apache Flink** | Real-time stream analytics |
| **MSK** | Managed Kafka |
| **Lake Formation** | Data lake permissions |
| **QuickSight** | BI dashboards |
| **OpenSearch Service** | Search & log analytics |
| **Data Exchange** | Buy third-party data |
| **AppFlow** | SaaS data → AWS |

!!! tip "Exam tip"
    Need to **process** each record in real time → **Kinesis Data Streams**. Just **deliver** to S3/Redshift, near real time → **Data Firehose**.

---

## Application integration

| Service | Zing |
| --- | --- |
| **SQS** | Queue, decouple |
| **SNS** | Pub/sub fan-out |
| **EventBridge** | Event bus + scheduler |
| **Step Functions** | Workflow orchestration |
| **Amazon MQ** | Managed ActiveMQ/RabbitMQ |
| **AppSync** | Managed GraphQL |
| **API Gateway** | API front door |
| **SES** | Send email |
| **MWAA** | Managed Airflow |

!!! tip "Exam tip"
    Migrating an app that already speaks **AMQP/MQTT/JMS** → **Amazon MQ**, not SQS/SNS.

---

## Developer tools, end-user & IoT

| Service | Zing |
| --- | --- |
| **CodePipeline** | CI/CD pipeline |
| **CodeBuild** | Build & test |
| **CodeDeploy** | Automated deployments |
| **WorkSpaces** | Virtual desktops |
| **AppStream 2.0** | Stream apps to browser |
| **IoT Core** | Connect IoT devices |
| **Device Farm** | Test on real phones |

---

## Look-alikes that trip people up

| If you see… | Think… |
| --- | --- |
| Threat detection from logs | **GuardDuty** |
| CVE / vulnerability scan | **Inspector** |
| PII in S3 | **Macie** |
| One pane for all security findings | **Security Hub** |
| SQL injection / XSS | **WAF** |
| DDoS | **Shield** |
| Manage WAF/Shield across accounts | **Firewall Manager** |
| Keys you fully control, single-tenant | **CloudHSM** |
| Rotate DB passwords automatically | **Secrets Manager** |
| Login for app customers | **Cognito** |
| Login for employees across accounts | **IAM Identity Center** |
| Compliance report (SOC, PCI) download | **Artifact** |
| Speed up uploads to S3 from far away | **S3 Transfer Acceleration** |
| Static IPs for global app | **Global Accelerator** |
| Graph / relationships | **Neptune** |
| MongoDB workload | **DocumentDB** |
| Cassandra workload | **Keyspaces** |
| IoT sensor readings over time | **Timestream** |
