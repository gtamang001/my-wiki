---
date: 2026-12-08
authors:
  - ganga
categories:
  - Troubleshooting
tags:
  - Kubernetes
  - Networking
  - Cilium
description: 26 Kubernetes network engineering interview questions with short answers and the commands to back them up, covering Cilium, eBPF, VXLAN, BGP, MTU, DNS, Services, upgrades and incident response.
---

# Kubernetes network engineer: interview review

Twenty-six questions I worked through while preparing for Kubernetes network engineering interviews, each with a short answer and the commands I'd actually run. Cilium, eBPF, VXLAN, BGP, MTU, DNS, upgrades and a few "production is on fire" scenarios.

<!-- more -->

!!! note "About the commands"
    Commands use placeholders (`NS`, `POD`, `NODE`, `DEST_IP`, `PORT`): substitute your own values. Interface names, CLI syntax and features vary by environment and version. Run disruptive tests only in a lab or an approved maintenance window.

## Troubleshooting framework

Scope → isolate the layer → run commands → interpret the evidence → mitigate → validate. In production, restore service first; root cause analysis can wait.

## 1. Same-node pods communicate, cross-node pods fail. Why?

Test destination pod IP and port directly, then compare same-node and cross-node flows. Check node reachability, Cilium health, policies, routing mode and MTU. Capture on both nodes. For VXLAN verify UDP 8472; for Geneve verify UDP 6081; for native routing verify pod CIDR reachability and return routes.

```bash
kubectl get pods -A -o wide
kubectl exec -n NS POD -- nc -vz DEST_IP PORT
ip addr
ip route
ip route get DEST_IP
cilium status
kubectl -n kube-system logs CILIUM_POD -c cilium-agent
kubectl -n kube-system exec CILIUM_POD -- cilium-dbg monitor --type drop
hubble observe --verdict DROPPED
tcpdump -ni any host DEST_IP
tcpdump -ni eth0 udp port 8472
```

## 2. Explain the VXLAN packet journey.

Pod eth0 → veth peer on host → Cilium eBPF policy and forwarding lookup → cilium_vxlan → UDP encapsulation → physical network → remote node decapsulation → ingress policy → destination veth. Inner addresses are pod IPs; outer addresses are node IPs. Typical IPv4 VXLAN overhead is 50 bytes.

## 3. How does native routing with BGP work?

No tunnel encapsulation; the underlying network must route pod CIDRs. Cilium can advertise node pod prefixes to BGP peers, which learn the next hops. BGP exchanges reachability; it does not forward packets or automatically program Cilium's datapath. Native routing can also use static routes. In production I've run Cilium with native routing; I haven't configured BGP peers directly.

```bash
ip route
ip route get DEST_POD_IP
cilium bgp peers
cilium bgp routes
```

BGP CLI availability depends on Cilium version and configuration.

## 4. BGP versus OSPF?

BGP is a path-vector, policy-driven routing protocol, using TCP 179, common between autonomous systems and in data center fabrics. OSPF is a link-state protocol using IP protocol 89, usually within an organization; it computes shortest paths based on cost. OSPF often converges faster in typical internal deployments, but timing depends on design. I understand the concepts but have not configured peers directly.

## 5. Ping succeeds but TCP 8080 times out.

Verify the application listens on the correct address and port. Test TCP from source; capture on both endpoints; inspect firewall and routing.

```bash
ss -tulpn
netstat -tulpn
nc -vz SERVER_IP 8080
tcpdump -ni any tcp port 8080
iptables -L -n -v
nft list ruleset
ip route get SOURCE_IP
```

No SYN at destination: investigate path or upstream filtering. SYN without response: local filtering or TCP stack. RST: active rejection, often no listener. SYN-ACK leaves but no ACK: investigate return path and source-side filtering.

## 6. SYN-ACK leaves B but never reaches A.

Check incorrect gateway, missing routes, asymmetric routing through stateful firewalls, ACLs and NAT. Verify the actual egress interface and capture along the path.

```bash
ip route get SOURCE_IP
ip rule
tcpdump -ni eth0 'host SOURCE_IP and tcp port 8080'
traceroute SOURCE_IP
```

## 7. Intermittent node packet loss despite normal CPU/memory.

Inspect increasing interface errors, NIC ring drops, throughput, retransmissions, kernel counters, queue drops and per-core softirq load. Compare healthy and unhealthy nodes.

```bash
ip -s link
ethtool -S eth0
sar -n DEV,EDEV 1
ss -ti
nstat
mpstat -P ALL 1
tc -s qdisc show
cat /proc/net/softnet_stat
hubble observe --verdict DROPPED
```

Overall CPU can hide a saturated individual core. Some commands require sysstat or ethtool packages.

## 8. What is eBPF and why does Cilium use it?

Verified sandboxed programs execute at kernel hooks without modifying kernel source or loading traditional custom modules. Cilium uses eBPF for forwarding, policy enforcement, load balancing and observability. BPF maps hold endpoint identities, policies and service backends. The verifier checks safety. Efficient map lookups and avoiding unnecessary processing can improve performance; iptables also runs in the kernel.

## 9. Roll out zero-trust networking for 50 applications.

Discover dependencies with Hubble, group namespaces with labels, prepare allow policies including DNS UDP/TCP 53 and required infrastructure dependencies. Test in lower environments, use audit mode where appropriate, progressively enforce isolation, monitor drops and application health, and retain rollback. Kubernetes and Cilium allow rules are additive; explicit Cilium deny rules override allows. Default-deny isolation is not an explicit deny-all rule.

```bash
kubectl get networkpolicy -A
kubectl get ciliumnetworkpolicy -A
kubectl get ciliumclusterwidenetworkpolicy
kubectl get namespaces --show-labels
hubble observe --verdict DROPPED
```

## 10. Validate a Cilium CVE patch before production.

Check advisory, affected versions, fixed release and compatibility. Baseline connectivity, policy behavior, throughput, latency and loss. Upgrade in lab via GitOps, repeat tests, compare results and approve only if acceptance criteria pass. Validate the security fix with scanning or an appropriate regression test. Verify supported rollback; Git revert alone is not a guaranteed safe downgrade.

```bash
cilium status --wait
cilium connectivity test
iperf3 -s
iperf3 -c SERVER_IP -t 30
ping -c 20 SERVER_IP
kubectl -n kube-system rollout status daemonset/cilium
```

## 11. How would you test BGP/router convergence?

Generate continuous measured traffic over redundant paths, fail one router/link in a lab, measure packet loss, outage duration, route changes and recovery. Verify stable traffic through the remaining path. Repeat and compare against agreed thresholds. At 1,000 packets/sec, 2,000 consecutive lost packets represent roughly two seconds of interruption. IXIA/Spirent generate controlled traffic and measure performance; I understand the methodology but have not used these platforms directly.

## 12. How does Cilium replace kube-proxy?

Agent watches Services and EndpointSlices and programs BPF service/backend maps. eBPF selects a backend and translates the destination IP/port, potentially at socket or packet hooks depending on configuration. Native routing or VXLAN then delivers the packet. VXLAN is not load balancing. Other iptables rules may still exist.

```bash
kubectl get svc -A
kubectl get endpointslice -A
kubectl -n kube-system exec CILIUM_POD -- cilium-dbg service list
kubectl -n kube-system exec CILIUM_POD -- cilium-dbg bpf lb list
```

## 13. Pod IP works but Service DNS name fails.

Resolve the full service name, check resolv.conf, CoreDNS health, DNS policy, Service and EndpointSlices. Test ClusterIP directly to separate DNS from load balancing. Normal ClusterIP DNS can resolve even with no backends.

```bash
kubectl exec -n NS POD -- nslookup myservice.default.svc.cluster.local
kubectl exec -n NS POD -- cat /etc/resolv.conf
kubectl -n kube-system get pods -l k8s-app=kube-dns
kubectl -n kube-system logs deployment/coredns
kubectl -n kube-system get svc kube-dns
kubectl -n NS describe svc SERVICE
kubectl -n NS get endpointslice -l kubernetes.io/service-name=SERVICE
hubble observe --verdict DROPPED
```

## 14. Cilium agent, operator, Hubble Relay and UI?

Agent: DaemonSet, local endpoint networking, eBPF, policy, load balancing. Operator: Deployment, cluster-wide IPAM (mode dependent) and garbage collection. Hubble: integrated agent observability. Relay: aggregates flows across nodes. UI: visualizes flows.

## 15. Operator crashes: what breaks?

Existing traffic generally continues. New pods may still get locally available IPs; replenishing pools may fail depending on IPAM. Cluster-wide garbage collection and other operator tasks may be affected.

## 16. Agent crashes on one node: what breaks?

Existing pinned eBPF programs/maps can continue forwarding and enforcing existing policy. New pod networking, policy/backend updates and Hubble may fail until recovery. The agent programs the datapath; the kernel executes it. Existing traffic is not guaranteed indefinitely as state becomes stale.

## 17. How does Linux choose a route with two NICs?

Policy rules select routing tables; within the relevant table longest prefix match wins, then applicable metrics/preferences. Equal-cost multipath is possible. A default route matches if no more specific route exists.

```bash
ip addr
ip route
ip route get 10.20.5.10
ip rule
ip route show table all
```

## 18. What is ARP?

Maps IPv4 to MAC on a local link. For an on-link destination resolve its MAC; for a remote destination resolve the next-hop router MAC. IPv6 uses Neighbor Discovery.

```bash
ip neigh
arping -I eth0 DEST_IP
tcpdump -ni eth0 arp
```

## 19. Unicast, broadcast, multicast, IGMP and PIM?

Unicast is one-to-one; broadcast is one-to-all in a local broadcast domain; multicast is one-to-interested-group. IGMP manages IPv4 multicast membership; PIM establishes multicast distribution paths between routers.

```bash
ip maddr
tcpdump -ni eth0 igmp
```

## 20. MTU and large uploads failing while small requests work.

MTU is maximum IP packet size on an interface without fragmentation. Typical Ethernet MTU is 1500; IPv4 VXLAN overhead is about 50, so pod MTU may be 1450. Oversized packets can fragment or drop. Blocked ICMP fragmentation-needed messages can cause a PMTU black hole. Also consider proxy upload limits and timeouts.

```bash
ip link show
ping -M do -s 1422 DEST_IP
tracepath DEST_IP
tcpdump -ni any icmp
```

1422 bytes of ICMP payload plus 28 bytes of IPv4/ICMP headers equals 1450.

## 21. Automate connectivity tests for 50 applications.

Run cilium connectivity test; maintain a YAML matrix of source identity, destination, port and expected allow/deny. Use Python or Robot Framework to execute curl/nc from representative pods, assert results, verify policy drops in Hubble, and generate reports. Include critical application dependencies, not only representative groups. Run after rollout in GitHub Actions and gate promotion. I would design this; I have not deployed this full framework in production.

```bash
cilium connectivity test
kubectl exec -n NS TEST_POD -- curl --connect-timeout 5 http://SERVICE:PORT/health
kubectl exec -n NS TEST_POD -- nc -vz -w 5 SERVICE PORT
hubble observe --verdict DROPPED
robot --outputdir results tests/
```

## 22. After Cilium upgrade 20% of production requests time out.

Declare incident immediately, notify stakeholders, halt rollout. Correlate failures with node, version, namespace and backend. Compare direct pod IP vs ClusterIP and same-node vs cross-node. Inspect agent logs, drops and service maps. Roll back promptly if safe and strongly correlated; do not wait for complete root cause. Verify error rate and latency recovery.

```bash
kubectl -n kube-system get pods -l k8s-app=cilium -o wide
kubectl -n kube-system rollout status ds/cilium
cilium status
hubble observe --verdict DROPPED
kubectl -n kube-system exec CILIUM_POD -- cilium-dbg bpf lb list
```

## 23. Upgrade Kubernetes one minor version without downtime.

The approach I've used in production: active/passive data centers, upgrade non-serving cluster, validate deployments and connectivity, shift traffic via GSLB, retain previous cluster as fallback, then upgrade the other cluster. Check state synchronization, capacity, deprecated APIs, version skew, CNI compatibility and etcd backup. For kubeadm, upgrade control plane first, then workers in batches with cordon/drain and PDB checks. Validate between stages.

```bash
kubectl get nodes
kubectl get pdb -A
kubeadm upgrade plan
# First control plane, after installing target kubeadm version:
kubeadm upgrade apply vTARGET
# Additional control planes and workers, as applicable:
kubeadm upgrade node
kubectl cordon NODE
kubectl drain NODE --ignore-daemonsets
# Upgrade kubelet packages per supported procedure, then:
systemctl daemon-reload
systemctl restart kubelet
kubectl uncordon NODE
```

These are illustrative steps, not a complete executable upgrade runbook; drain and package sequencing must follow the version-specific procedure. Do not bypass PDBs casually.

## 24. Two of three control plane nodes fail.

Assuming stacked three-member etcd, quorum requires two. Existing pods and datapath generally continue, but API writes, scheduling, scaling and reconciliation fail. Kubelet can restart existing containers locally. Investigate network, disk, certificates and static pods; restore one member first. If impossible, use verified snapshot disaster recovery.

```bash
etcdctl endpoint status --cluster -w table
etcdctl endpoint health --cluster
journalctl -u kubelet
crictl ps -a
crictl logs CONTAINER_ID
df -h
kubeadm certs check-expiration
```

etcdctl requires appropriate endpoints and TLS credentials.

## 25. OOMKilled pod but node has free memory.

Memory requests guide scheduling; limits are enforced by cgroups. Exceeding a limit can trigger OOM even with node memory free. CPU limits normally throttle. Confirm termination reason, inspect historical memory and investigate leaks/JVM heap/workload growth before adjusting limits.

```bash
kubectl describe pod -n NS POD
kubectl logs -n NS POD --previous
kubectl top pod -n NS POD
kubectl top node
```

Prometheus: container_memory_working_set_bytes, container_memory_rss, container_oom_events_total (where available).

## 26. External hostname returns 502/503 but ClusterIP works.

Trace client → DNS → external LB → ingress/gateway → service → endpoints → pod. Identify which component generated the error. Check target health, listener/TLS, ingress logs and host/path/port mappings. Test from ingress network identity; inspect Cilium drops. 502 generally indicates upstream response/communication failure; 503 generally indicates unavailable service.

```bash
dig HOSTNAME
curl -vk https://HOSTNAME/
kubectl describe ingress -n NS INGRESS
kubectl get gateway,httproute -A
kubectl logs -n INGRESS_NS INGRESS_POD
kubectl describe svc -n NS SERVICE
kubectl get endpointslice -n NS -l kubernetes.io/service-name=SERVICE
hubble observe --verdict DROPPED
```

## Interview tips

- **Lead with real experience.** Concrete numbers (clusters, applications, policies rolled out) land better than definitions.
- **Separate what you did from what you would design.** "I ran native routing in production; I'd approach BGP convergence testing like this…" is stronger than a vague claim, and interviewers notice the difference.
- **Answer troubleshooting questions in layers.** Say what you'd check, the command you'd run, and what each result would tell you.
- **Report tests like an engineer.** Topology, versions, baseline, expected vs. actual results, evidence, impact, recommendation and retest.
