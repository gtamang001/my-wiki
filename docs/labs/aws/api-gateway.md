---
description: "Hands-on SAA-C03 lab: a Lambda-backed REST API in API Gateway with routing, stages, Lambda versions and aliases, throttling and caching."
tags:
  - AWS
  - API Gateway
  - Lambda
  - Exam Prep
---

# Lab 02: API Gateway

Hands-on lab for the AWS Solutions Architect Associate (SAA-C03) exam. The goal: understand how API Gateway exposes a Lambda-backed app and controls routing, releases, traffic, security and performance.

!!! info "Lab status"
    **Hands-on:** REST API + Lambda proxy integration, path routing, stages, Lambda versions and aliases, throttling setup.
    **Walked through:** caching (test outputs not recorded). Security and networking features were reviewed conceptually.
    **Cleanup:** instructed but not independently verified.

Related notes: [API Gateway](../../notes/aws/application-integrations-services.md#amazon-api-gateway) · [Compute: Lambda](../../notes/aws/compute-services.md)

---

## Architecture

```mermaid
flowchart LR
  C[Client] --> S["API Gateway stage<br/>(dev / uat / prod)"]
  S --> T{Throttling}
  T -->|over limit| X[HTTP 429]
  T --> K{"Response cache<br/>(optional)"}
  K -->|hit| C
  K -->|miss| R["Resource + method<br/>GET /employees/{id}"]
  R --> L[Lambda saa-apigateway-lab]
```

Lambda aliases were tested on their own; the API stages were **not** wired to them.

## What I did

| Experiment | What it demonstrated |
|---|---|
| Regional REST API `saa-employee-api` + Lambda `saa-apigateway-lab` | **Lambda proxy integration** passes the whole HTTP request to Lambda as an event. |
| `GET /employees` and `GET /employees/{id}` | Resource/method routing; `event.pathParameters` drives the employee lookup. |
| `dev`, `uat` and `prod` stages with stage variables | One API, several deployment stages, each with its own config. |
| Lambda versions 1 and 2; `dev`/`uat`/`prod` aliases | Versions are immutable releases; aliases allow independent promotion and rollback (dev → v2, uat/prod → v1). |
| Throttling: rate 2 req/s, burst 5 | Excess traffic gets **HTTP 429** before it reaches Lambda. |
| Caching: 0.5 GB, TTL 30 s | A repeated timestamp/request ID means a cache hit; after the TTL the next request calls the backend again. |

---

## Key settings and SAA takeaways

### Traffic and performance

- **Throttling** protects backend capacity. Raising limits doesn't make the backend faster.
- **Caching** (REST API only): set capacity, TTL (default 300 s, max 3600 s), cache keys and encryption. Cache keys must include the employee ID, or different IDs would share one entry. Billed per hour.
- **API keys + usage plans**: identify consumers and apply throttling and quotas (best effort). They are **not** authentication.

### Security

| Need | Use |
|---|---|
| Callers are AWS identities | IAM authorization (SigV4) |
| App users signing in | Cognito user pool authorizer |
| Custom logic or a third-party token | Lambda authorizer |
| JWT (OIDC/OAuth 2.0) on an HTTP API | Native JWT authorizer |
| Browser calls from another origin | CORS |
| Reject malformed requests early | Request validation |

### API types and networking

| Type | Use it for |
|---|---|
| **REST API** | Full features: caching, usage plans, request validation, WAF, private APIs |
| **HTTP API** | Simpler, cheaper, lower-latency proxying to Lambda/HTTP backends |
| **WebSocket API** | Persistent two-way connections (chat, live dashboards) |

- **Interface VPC endpoint** (`execute-api`): private *inbound* access to a **private REST API**.
- **VPC Link**: private *outbound* connection from API Gateway to backends in a VPC (NLB, or ALB/Cloud Map for HTTP APIs).

### Monitoring (REST API CloudWatch metrics)

| Metric | Meaning |
|---|---|
| `Latency` | Full time from request received to response sent |
| `IntegrationLatency` | Time spent waiting on the backend only |
| `4XXError` / `5XXError` | Client errors (incl. 429 throttles) / server errors |
| `CacheHitCount` / `CacheMissCount` | Cache effectiveness |

!!! tip "Exam tip"
    High `Latency` but low `IntegrationLatency` → the time is spent in API Gateway (auth, mapping), not the backend. "Limit requests per customer" → **usage plans + API keys**. "Authenticate users" → **Cognito / IAM / Lambda authorizer**, never API keys.

---

## CLI recall

```bash
curl -s "$API_URL/employees/101" | python3 -m json.tool
aws lambda list-aliases --function-name saa-apigateway-lab
aws apigateway get-rest-apis
```

## Cleanup

Disable the cache, then delete the REST API, the Lambda function (including versions and aliases), the lab log groups and the lab IAM role if nothing else uses it. Confirm everything is gone.

## Quick decision cheat sheet

| Scenario | Answer |
|---|---|
| Protect a backend from traffic spikes | Stage/method throttling |
| Cut repeated backend calls for the same request | REST API caching |
| Per-customer quotas | Usage plans + API keys |
| Cheapest simple Lambda proxy with JWT auth | HTTP API |
| Real-time two-way messaging | WebSocket API |
| API reachable only from inside a VPC | Private REST API + interface endpoint |
| API calling a private backend in a VPC | VPC Link |
| Safe Lambda release with rollback | Versions + aliases |
