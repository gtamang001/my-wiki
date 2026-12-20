---
description: "Hands-on SAA-C03 lab: CloudFront in front of a private S3 bucket with Origin Access Control, cache headers, TTLs, invalidation, and how CloudFront compares with Global Accelerator and Route 53."
tags:
  - AWS
  - CloudFront
  - Networking
  - Exam Prep
---

# Lab 04: Amazon CloudFront

Hands-on lab and architecture review for the AWS Solutions Architect Associate (SAA-C03) exam (global networking and content delivery).

CloudFront is a global HTTP/HTTPS content delivery network and reverse proxy. It caches responses near viewers, reduces origin load, speeds up dynamic traffic and enforces viewer-facing security controls.

!!! info "Lab status"
    **Hands-on:** distribution backed by a private S3 bucket, Origin Access Control (OAC), cache headers, updating an object and invalidating its cached copy.
    **Theory only:** custom cache policies (needed a paid plan) and the advanced architecture sections.
    **Cleanup:** distribution deletion confirmed; the rest not independently verified.

Related notes: [CloudFront](../../notes/aws/network-services.md#amazon-cloudfront) · [Lambda@Edge](../../notes/aws/network-services.md#lambdaedge-and-cloudfront-functions) · [Lab 05: Global Accelerator](global-accelerator.md)

---

## Architecture

```mermaid
flowchart TD
    U[Viewer / curl] -->|HTTPS| C[CloudFront edge]
    C --> D{Fresh cached response?}
    D -->|Yes| R[Return cached content]
    D -->|No| O[Upstream cache or origin fetch]
    O -->|OAC / SigV4| S[Private S3 bucket in us-east-2]
    S --> C
    U -. Anonymous direct request denied .-> S
```

CloudFront is global; the S3 origin is regional. A local cache miss can be satisfied by an upstream cache rather than S3. No EC2 instances or load balancers are required for this lab.

## 1. Prepare the private origin

Authenticate with IAM Identity Center and select your own CLI profile. All names below are placeholders or lab examples; no account identifiers are published.

```bash
export AWS_PROFILE=your-sso-profile
export AWS_REGION=us-east-2
export AWS_PAGER=""
aws sso login --profile "$AWS_PROFILE"
aws sts get-caller-identity
export BUCKET_NAME=your-globally-unique-lab-bucket
```

In the S3 console, create a general-purpose bucket in Ohio with:

- Object Ownership: Bucket owner enforced.
- Block all public access: enabled.
- Encryption: SSE-S3; versioning disabled for this disposable lab.
- Static website hosting: disabled (use the S3 REST endpoint).

Create two files locally, then upload them in the console:

```bash
mkdir -p cloudfront-lab && cd cloudfront-lab
printf '<h1>CloudFront Lab</h1><p>Version 1.0</p>\n' > index.html
cat > data.json <<'JSON'
{"application":"cloudfront-lab","version":"1.0","region":"us-east-2"}
JSON
```

```bash
aws s3 ls "s3://${BUCKET_NAME}/"
aws s3api get-public-access-block --bucket "$BUCKET_NAME"
curl -i "https://${BUCKET_NAME}.s3.us-east-2.amazonaws.com/index.html"
```

Expected: authenticated CLI succeeds; anonymous HTTP request returns 403.

## 2. Create the distribution and configure OAC

In CloudFront, create a single website/app distribution named `cloudfront-lab-01`. Choose the Free plan if offered and appropriate; select the S3 bucket, enable private S3 access, use recommended origin/cache settings and avoid paid add-ons. Set default root object to `index.html`. Console labels and plan entitlements may change.

```bash
aws cloudfront list-distributions --query 'DistributionList.Items[].{ID:Id,Domain:DomainName,Status:Status}' --output table
export CF_ID=YOUR_DISTRIBUTION_ID
export CF_DOMAIN=YOUR_DISTRIBUTION_DOMAIN
aws cloudfront wait distribution-deployed --id "$CF_ID"
aws cloudfront get-distribution --id "$CF_ID" --query 'Distribution.DistributionConfig.Origins.Items[].{Origin:DomainName,OAC:OriginAccessControlId}'
aws s3api get-bucket-policy --bucket "$BUCKET_NAME" --query Policy --output text | python3 -m json.tool
```

The bucket policy should authorize the CloudFront service principal, scoped to the distribution ARN. Example statement (substitute placeholders):

```json
{
  "Effect": "Allow",
  "Principal": {"Service": "cloudfront.amazonaws.com"},
  "Action": "s3:GetObject",
  "Resource": "arn:aws:s3:::BUCKET_NAME/*",
  "Condition": {"StringEquals": {"AWS:SourceArn": "arn:aws:cloudfront::ACCOUNT_ID:distribution/DISTRIBUTION_ID"}}
}
```

```bash
curl -i "https://${CF_DOMAIN}/"
curl -i "https://${CF_DOMAIN}/index.html"
curl -i "https://${BUCKET_NAME}.s3.us-east-2.amazonaws.com/index.html"
```

Expected: CloudFront 200, direct S3 403. OAC signs origin requests using SigV4 when configured to always sign. It does not authenticate viewers.

!!! tip "Exam tip"
    "Only allow S3 access through CloudFront" → **OAC** + bucket policy scoped to the distribution ARN. OAI is the older (legacy) mechanism. Neither works with an **S3 website endpoint**: that is a custom origin, so restrict it another way (e.g. a secret custom header).

## 3. Observe caching and DNS

```bash
for i in {1..5}; do
  curl -sI "https://${CF_DOMAIN}/data.json" | grep -Ei '^(x-cache|age|x-amz-cf-pop|etag):'
  sleep 2
done
dig "$CF_DOMAIN" +short
dig "${BUCKET_NAME}.s3.us-east-2.amazonaws.com" +short
```

| Header | Interpretation |
|---|---|
| `x-cache` | Hit, Miss or RefreshHit from CloudFront |
| `age` | Age of cached response in seconds |
| `x-amz-cf-pop` | Serving point of presence |
| `x-amz-cf-id` | Request identifier for troubleshooting |
| `etag` | HTTP entity validator |

A hit avoids an origin fetch. A miss may reach a regional cache before the origin. POP selection depends on network routing, not simply geographic distance. Actual header values vary; examples are not captured measurements.

### TTL and freshness

Inspect the actual behavior's cache policy ID before assuming it uses CachingOptimized:

```bash
aws cloudfront get-distribution --id "$CF_ID" --query 'Distribution.DistributionConfig.DefaultCacheBehavior.CachePolicyId'
aws cloudfront get-cache-policy --id 658327ea-f89d-4fab-a63d-7e88639e58f6 --query 'CachePolicy.CachePolicyConfig'
```

AWS-managed CachingOptimized: minimum 1 second, default 86,400 seconds, maximum 31,536,000 seconds. Default TTL applies when origin freshness headers are absent; minimum and maximum constrain freshness. `s-maxage`, `max-age` and `Expires` can influence caching. A positive minimum TTL can override `no-cache`, `no-store` and `private`. Objects can be evicted before TTL expiry.

Expired objects may be revalidated using `If-None-Match` or `If-Modified-Since`; a 304 can permit reuse of cached content (`RefreshHit`).

## 4. Update content and invalidate the cache

```bash
printf '{"application":"cloudfront-lab","version":"2.0","region":"us-east-2"}\n' > data.json
```

Upload the updated file through S3 console, then compare:

```bash
aws s3 cp "s3://${BUCKET_NAME}/data.json" -
curl -i "https://${CF_DOMAIN}/data.json"
```

S3 returns v2; CloudFront may still return v1 while its cached response is fresh. Create an invalidation for `/data.json` in the console, or use the equivalent CLI:

```bash
INVALIDATION_ID=$(aws cloudfront create-invalidation --distribution-id "$CF_ID" --paths '/data.json' --query Invalidation.Id --output text)
aws cloudfront wait invalidation-completed --distribution-id "$CF_ID" --id "$INVALIDATION_ID"
curl -i "https://${CF_DOMAIN}/data.json"
```

Expected: v2 after invalidation, then cache hits on repeat requests. Invalidation is asynchronous; it does not prefetch content or clear browser caches. Prefer targeted paths over `/*` where practical.

**CI/CD pattern:** publish immutable hashed JS/CSS filenames first, then publish updated HTML and invalidate HTML entry points as needed. Long TTL for immutable assets, shorter TTL for HTML. This reduces invalidations and makes rollbacks predictable.

## 5. Cache keys, policies and behaviors (theory)

The custom policy exercise was skipped because the lab console required a Business plan. No upgrade was made.

| Component | Responsibility |
|---|---|
| Cache behavior | Path matching, origin, allowed methods, viewer protocol and associated policies |
| Cache policy | TTL and cache key dimensions (selected headers, cookies, query strings) |
| Origin request policy | Additional values forwarded without adding them to the cache key |
| Response headers policy | Adds or overrides response headers |

Values in the cache key are automatically forwarded on origin requests. With CachingOptimized, query strings are excluded; `/data.json?id=101` and `?id=102` can share a cache entry. A custom policy including `id` would separate them. A hypothetical `/data.json` behavior with minimum/default/maximum TTL of 0/60/300 seconds would demonstrate expiry and revalidation.

Minimize cache-key cardinality: 100 IDs × 5 languages × 1,000 sessions can create 500,000 potential variants. Never share cached personalized responses across users; disable caching for sensitive endpoints unless isolation is explicitly designed.

## 6. Advanced architecture (theory)

```mermaid
flowchart TD
    V[Viewer] --> C[CloudFront + optional WAF]
    C -->|/static/* - long TTL| S[S3]
    C -->|/api/* - caching disabled| A[API Gateway / Lambda]
    C -->|Default behavior| L[ALB / EKS / EC2]
```

Dynamic content can benefit from edge TLS termination, persistent origin connections and optimized networking even without caching. CloudFront complements ALB and Kubernetes ingress rather than replacing them.

| Feature | Architectural takeaway |
|---|---|
| Origin groups | Primary/secondary failover on configured errors; GET, HEAD and OPTIONS only. Not active-active; replication is separate. |
| Signed URLs | Restrict viewer access to individual resources. |
| Signed cookies | Restrict access to multiple resources without changing URLs. |
| S3 presigned URLs | Temporary direct S3 access; distinct from CloudFront signed URLs. |
| Custom HTTPS domain | ACM viewer certificate must be in us-east-1; Route 53 alias can point to distribution. |
| CloudFront Functions | Lightweight JavaScript viewer request/response processing; no external network calls. |
| Lambda@Edge | More complex viewer/origin processing; Node.js or Python, network access supported with restrictions. |
| WAF | Application-layer filtering, rate rules, SQL injection and XSS protection. |
| Shield | Standard DDoS protection; Advanced is a separate paid offering. |
| Geographic restrictions | Restrict viewer access by country. |

## 7. CloudFront vs Global Accelerator vs Route 53

| Dimension | CloudFront | Global Accelerator | Route 53 |
|---|---|---|---|
| Purpose | CDN / HTTP reverse proxy | Global TCP/UDP acceleration | DNS resolution and routing |
| Caching content | Yes | No | No |
| Application traffic path | Yes | Yes | No |
| Dedicated static IPs by default | No | Yes (two IPv4 addresses for standard IPv4 accelerator) | No |
| Failover | Origin groups | Healthy regional endpoints | DNS routing and health checks |
| Typical use | Websites, media, APIs | Gaming, TCP/UDP, fixed inbound IPs | DNS failover, weighted or latency routing |

- CloudFront brings content closer to viewers.
- Global Accelerator brings entry to the AWS network closer to clients; new connections can fail over without changing the accelerator IPs.
- Route 53 tells clients which endpoint to connect to; cached DNS answers can delay failover.

For outbound partner IP whitelisting from private workloads, use a public NAT Gateway with an Elastic IP where appropriate. Global Accelerator is primarily for inbound traffic. CloudFront has specialized static IP options, but not by default.

## 8. Cleanup and cost control

Capture OAC ID before deleting the distribution. In the console, disable the distribution, wait for deployment, then delete it. Follow any pricing-plan cancellation workflow shown by the console. The distribution deletion was confirmed during the lab; remaining resource cleanup was not independently verified.

```bash
# Before deleting the distribution:
OAC_ID=$(aws cloudfront get-distribution --id "$CF_ID" --query 'Distribution.DistributionConfig.Origins.Items[0].OriginAccessControlId' --output text)
# After distribution deletion, only if this OAC belongs exclusively to the lab:
OAC_ETAG=$(aws cloudfront get-origin-access-control --id "$OAC_ID" --query ETag --output text)
aws cloudfront delete-origin-access-control --id "$OAC_ID" --if-match "$OAC_ETAG"
# Verify bucket name before destructive commands:
echo "$BUCKET_NAME"
aws s3 rm "s3://${BUCKET_NAME}" --recursive
aws s3 rb "s3://${BUCKET_NAME}"
```

Skip OAC deletion if already removed; never delete a shared OAC. Bucket cleanup assumes versioning was never enabled. Verify only lab resources are gone:

```bash
aws cloudfront list-distributions --query 'DistributionList.Items[].{ID:Id,Domain:DomainName}' --output table
aws cloudfront list-origin-access-controls --query 'OriginAccessControlList.Items[].{ID:Id,Name:Name}' --output table
aws cloudfront list-cache-policies --type custom --query 'CachePolicyList.Items[].CachePolicy.CachePolicyConfig.Name'
aws s3 ls
```

Review billing and plan status separately. Free plan entitlements and pricing can change; S3 charges are separate. No paid add-ons or custom policy were intentionally created.

## Quick decision cheat sheet

| Scenario | Answer |
|---|---|
| Prevent direct S3 access | OAC + scoped bucket policy |
| Refresh content before TTL expires | Invalidation |
| Frequent immutable asset deployments | Versioned filenames |
| Different caching by path | Cache behaviors |
| Different caching by query parameter | Cache policy |
| Forward extra headers without varying cache | Origin request policy |
| Personalized sensitive API | CachingDisabled |
| Private content for authorized viewers | Signed URLs / cookies |
| Regional origin resilience | Origin group + independent replication |
| Global fixed inbound IPs / UDP | Global Accelerator |
| DNS-level failover | Route 53 |

## Further reading

- [CloudFront Developer Guide](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/Introduction.html)
- [Restrict access to an S3 origin](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/private-content-restricting-access-to-s3.html)
- [Control the cache key](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/controlling-the-cache-key.html)
- [CloudFront pricing](https://aws.amazon.com/cloudfront/pricing/)

---

**Next lab:** [Global Accelerator](global-accelerator.md), then Amazon Route 53.
