---
description: Public examples and planned independent repositories.
---

# Projects

This is where my side projects live. Everything here is built independently, in my own time, on my own clusters, so it's all safe to share.

## Featured projects

<div class="grid cards" markdown>

-   :material-aws:{ .lg .middle } **eks-lab**

    ---

    An Amazon EKS environment built end to end with reusable Terraform modules: VPC, managed node groups, IAM, ECR and S3, plus a containerized Python API deployed with Helm. It also covers ALB Ingress with IP targets, EKS Pod Identity for S3 access, EBS CSI dynamic storage and metrics-based HPA.

    **Stack:** Terraform · Amazon EKS · Helm · ALB · EBS CSI · Python

    [:octicons-arrow-right-24: Repository](https://github.com/gtamang001/eks-lab) · [EKS networking & storage notes](labs/eks-networking-storage.md)

</div>

*A few more projects are in the oven right now. They'll show up here once they're polished and properly tested.* :material-chef-hat:

## What you can explore today

- [Cilium namespace policy lab](labs/cilium-policy.md) — includes a small illustrative policy manifest in this repository.
- [Gateway API troubleshooting case study](case-studies/gateway-api.md) — architecture, diagnostic steps and findings.
- [EKS networking and storage notes](labs/eks-networking-storage.md) — ongoing cloud learning.

## On the workbench

- Reusable GitHub Actions CI workflow example.
- Argo CD app-of-apps reference lab.
- Kubernetes networking and policy test harness.

!!! note
    These are ideas in progress, not finished repositories (yet!). Links will appear here as each one ships.

**GitHub profile:** [github.com/gtamang001](https://github.com/gtamang001)
