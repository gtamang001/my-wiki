---
date: 2026-12-07
authors:
  - ganga
categories:
  - Learning Log
tags:
  - Kubernetes
  - Networking
description: Follow a network packet through Kubernetes, from the Linux kernel to the internet and back, covering namespaces, kubelet, CNI, kube-proxy, DNS, veth pairs, NAT, conntrack, Services, Ingress and network policies, with commands to observe each step.
---

# The Journey of a Network Packet in the Kubernetes Ecosystem

*Understanding Kubernetes networking from the Linux kernel to the outside world.*

Kubernetes networking can initially appear complicated because there are so many components involved: Pods, Services, CNI, kube-proxy, Ingress, Gateways, load balancers, DNS, and network policies.

However, when we start looking at what happens at the operating system level, we realize that many of these components are built upon networking concepts that have existed for decades.

In this blog, we will follow the journey of a network packet from a Pod running inside a Kubernetes cluster to the internet and then explore how traffic travels in the opposite direction.

<!-- more -->

!!! tip "How to use the commands in this post"
    Each section ends with a collapsible **Try it** box showing how to observe that step on a real cluster. Use a test cluster. `kubectl` commands run from your laptop; commands marked **on the node** need a shell on the worker node (SSH, or `kubectl debug node/NODE -it --image=nicolaka/netshoot`, which mounts the host filesystem at `/host`).

    Most application images don't ship `ip`, `ss`, `dig` or `tcpdump`. Attach a debug container that shares the Pod's network namespace instead:

    ```bash
    kubectl debug -it POD --image=nicolaka/netshoot --target=CONTAINER
    ```

## 1. Building the Foundation: A Kubernetes Worker Node

Let's start with a Pod deployed inside Kubernetes.

From an infrastructure perspective, this Pod is running inside a machine, which could be a virtual machine or a physical server. In Kubernetes terminology, this machine is called a worker node.

For a machine to function as a Kubernetes worker node, it needs several components working together.

### Container Runtime

First, we need a container runtime such as containerd or CRI-O.

When we install a container runtime, we are essentially introducing software that makes use of existing Linux kernel capabilities to create and manage isolated processes.

Two fundamental Linux kernel features make containerization possible:

- **Linux namespaces:** Provide processes with isolated views of system resources, such as networking, process IDs, mount points, and hostnames.
- **Control groups (cgroups):** Allow the kernel to account for, control, and limit resources such as CPU and memory consumed by processes.

These are the same underlying technologies used when we install Docker and run containers on a Linux machine. On macOS, Docker Desktop provides a Linux virtual machine in which these mechanisms operate.

A container is not necessarily another virtual machine. It is fundamentally a process, or a group of processes, running on the host operating system with isolation and resource controls.

From a networking perspective, the most important namespace for our discussion is the **network namespace**.

A network namespace provides an isolated view of networking resources, including:

- Network interfaces
- IP addresses
- Routing tables
- ARP and neighbor tables
- Network sockets
- Firewall rules

This is how a Kubernetes Pod can have its own IP address and routing table even though it is running on the same Linux kernel as other Pods.

### Kubelet

Now that we have a machine and a container runtime, we need something that allows the machine to participate in the Kubernetes ecosystem.

This is where kubelet comes into the picture.

Kubelet is an agent running on every Kubernetes node. It communicates with the Kubernetes API server, observes the desired state of Pods assigned to its node, and works with the container runtime to ensure those Pods are running.

It also reports Pod and node status back to the control plane.

Kubelet communicates with the container runtime through an interface called the Container Runtime Interface, or CRI.

### Container Network Interface (CNI)

Although the container runtime can create an isolated network namespace, that namespace still needs network connectivity.

An isolated process with its own networking environment does not automatically know how to communicate with the host, other Pods, or the internet.

This is where the Container Network Interface, commonly known as CNI, comes into play.

CNI is a specification that allows container runtimes to invoke networking plugins to configure container networking.

Popular implementations include:

- Cilium
- Calico
- Flannel
- AWS VPC CNI

Depending on the implementation, the CNI plugin is responsible for tasks such as allocating Pod IP addresses, creating virtual network interfaces, configuring routes, enabling cross-node communication, and implementing network policies.

### Kube-proxy

Another important component in a traditional Kubernetes networking setup is kube-proxy.

Kube-proxy watches Kubernetes Services and EndpointSlices through the API server and programs the node's networking dataplane so that traffic destined for a Service can reach one of its backend Pods.

Depending on the configuration, kube-proxy can use technologies such as iptables, IPVS, or nftables.

One important distinction is that kube-proxy is not responsible for all Kubernetes networking. Ordinary Pod-to-Pod communication and internet connectivity do not necessarily involve kube-proxy.

There are also alternative implementations, such as Cilium with eBPF-based kube-proxy replacement, that accomplish Service networking differently.

That is a topic for another day.

??? example "Try it: identify the building blocks on your cluster"
    ```bash
    # Nodes, their IPs, OS image and container runtime version
    kubectl get nodes -o wide

    # The node agents: kube-proxy, the CNI (cilium/calico/flannel/aws-node) and CoreDNS
    kubectl get pods -n kube-system -o wide

    # Which mode kube-proxy is using (iptables, ipvs or nftables)
    kubectl get cm -n kube-system kube-proxy -o yaml | grep -i mode
    ```

    On the node:

    ```bash
    systemctl status kubelet containerd   # are the agents running?
    sudo crictl pods                       # Pod sandboxes the runtime knows about
    sudo crictl ps                         # running containers
    ls /etc/cni/net.d/                     # which CNI is configured
    curl -s localhost:10249/proxyMode      # kube-proxy mode, straight from kube-proxy
    lsns -t net                            # every network namespace on the node
    ```

## 2. What Happens When a Pod Is Created?

Before following the packet, let's understand what networking infrastructure is created when a Pod starts.

Suppose we have a worker node with the following configuration:

| Component | IP address |
|---|---|
| Worker node | 192.168.1.10 |
| Application Pod | 10.244.1.5 |
| Pod gateway | 10.244.1.1 |
| CoreDNS Service | 10.96.0.10 |

These are illustrative IP addresses for a traditional Linux-based Kubernetes networking setup.

When Kubernetes creates a Pod, the following operations typically take place:

1. Kubelet requests the container runtime to create a Pod sandbox.
2. The runtime creates or prepares a network namespace for the Pod.
3. The runtime invokes the configured CNI plugin.
4. The CNI plugin allocates an IP address for the Pod.
5. The plugin creates and configures network interfaces.
6. Routes are configured to enable network connectivity.
7. Application containers are started within the Pod's networking environment.

Containers belonging to the same Pod normally share the same network namespace.

This is why two containers within the same Pod can communicate using localhost.

If one container is running a web application on port 8080, another container within that Pod can access it using:

`http://localhost:8080`

Both containers are using the same network stack.

### The Virtual Ethernet Pair

In many Kubernetes networking implementations, the CNI plugin creates a virtual Ethernet pair, commonly called a veth pair.

Think of a veth pair as a virtual network cable with two ends.

One end is placed inside the Pod's network namespace and is typically named eth0. The other end remains in the host's network namespace.

Any Ethernet frame sent through one end becomes available at the other end.

Depending on the CNI implementation, the host-side interface may be connected to a Linux bridge, configured for direct routing, or processed through an eBPF-based dataplane.

At this point, the Pod has a mechanism to communicate with the host networking environment.

??? example "Try it: find a Pod's network namespace and its veth pair"
    ```bash
    # Pod IP and node
    kubectl get pod POD -o wide

    # The Pod's side of the cable
    kubectl exec POD -- ip addr show eth0

    # The interface index of the *other* end of eth0's veth pair
    kubectl exec POD -- cat /sys/class/net/eth0/iflink
    ```

    On the node, match that index to the host-side interface:

    ```bash
    ip -o link | grep "^IFLINK:"     # replace IFLINK with the number from above
    ip link show type veth            # all host-side veth ends
    bridge link                       # which veths are attached to a bridge (e.g. cni0)
    ```

    Enter the Pod's network namespace from the node, even if the image has no tools:

    ```bash
    POD_ID=$(sudo crictl pods --name POD -q)
    PID=$(sudo crictl inspectp "$POD_ID" | grep -m1 '"pid"' | tr -dc '0-9')
    sudo nsenter -t "$PID" -n ip addr
    sudo nsenter -t "$PID" -n ip route
    ```

## 3. Journey One: From a Pod to the Internet

Now that our networking infrastructure is ready, let's follow a packet.

Imagine an application running inside a Pod executes:

`curl https://example.com`

What actually happens?

### Step 1: The Application Performs DNS Resolution

The application knows the destination hostname but does not necessarily know its IP address.

Before establishing a connection, it typically needs to resolve the hostname through DNS.

The application uses the operating system's name-resolution mechanism, which commonly reads the DNS configuration from:

`/etc/resolv.conf`

Inside a Kubernetes Pod, this file might look like:

```text
nameserver 10.96.0.10
search default.svc.cluster.local svc.cluster.local cluster.local
options ndots:5
```

The nameserver IP is generally the Kubernetes Service IP associated with CoreDNS.

The application generates a DNS query, which is itself network traffic that must travel through the Pod's networking stack.

In a traditional kube-proxy implementation, traffic destined for the CoreDNS Service IP is translated to the IP address of one of the CoreDNS Pods.

CoreDNS determines whether the request is for a Kubernetes internal resource or an external domain.

For an external domain, CoreDNS typically forwards the request to an upstream DNS resolver.

Let's assume the DNS response returns the following illustrative IP address:

`203.0.113.20`

The application now knows the destination IP address.

DNS has completed its job. It does not establish the application's connection or determine the complete network path.

??? example "Try it: follow the DNS lookup"
    ```bash
    # The Pod's DNS configuration
    kubectl exec POD -- cat /etc/resolv.conf

    # The CoreDNS Service (named kube-dns for historical reasons) and the Pods behind it
    kubectl get svc -n kube-system kube-dns
    kubectl get endpointslices -n kube-system -l kubernetes.io/service-name=kube-dns
    kubectl get pods -n kube-system -l k8s-app=kube-dns -o wide

    # Resolve from inside the Pod (netshoot debug container)
    nslookup example.com
    dig +search example.com
    dig backend-service.default.svc.cluster.local

    # How CoreDNS forwards external names, and what it is complaining about
    kubectl get cm -n kube-system coredns -o yaml
    kubectl logs -n kube-system -l k8s-app=kube-dns --tail=50
    ```

    Because of `ndots:5`, a name like `example.com` is first tried with every search suffix (`example.com.default.svc.cluster.local`, …) before the real name. A trailing dot (`example.com.`) skips that. More in [Kubernetes DNS troubleshooting](../../troubleshooting/kubernetes-dns.md).

### Step 2: The Application Creates a Socket

The application requests the Linux kernel to create a network socket.

Because we are accessing an HTTPS endpoint, the application typically establishes a TCP connection to destination port 443.

The kernel selects an available ephemeral source port, for example, 49152.

The connection information now looks like this:

| Field | Value |
|---|---|
| Source IP | 10.244.1.5 |
| Source port | 49152 |
| Destination IP | 203.0.113.20 |
| Destination port | 443 |
| Protocol | TCP |

These five values are commonly referred to as the network five-tuple.

The Linux kernel prepares a TCP SYN segment to initiate the TCP three-way handshake.

??? example "Try it: see the socket and its five-tuple"
    From inside the Pod's network namespace:

    ```bash
    ss -tnp                               # established TCP connections and their owning process
    ss -tn state syn-sent                 # connections stuck waiting for a SYN-ACK
    sysctl net.ipv4.ip_local_port_range   # range ephemeral source ports come from
    ```

### Step 3: The Pod's Routing Table Is Consulted

The Linux kernel needs to determine where to send the packet.

Remember that the Pod has its own network namespace and therefore its own routing table.

If we execute the following command inside the Pod:

`ip route`

We might see something similar to:

```text
default via 10.244.1.1 dev eth0
10.244.1.0/24 dev eth0 scope link
```

The kernel compares the destination IP address against the available routes.

Since 203.0.113.20 does not belong to the directly connected subnet, the kernel selects the default route.

The next hop is the Pod's gateway, 10.244.1.1, through interface eth0.

In an Ethernet-based setup, the kernel may use ARP to determine the MAC address of the next hop if it is not already available in the neighbor table.

The important distinction here is that the destination IP address remains 203.0.113.20, even though the Ethernet frame is being delivered to the next hop.

Routing determines where the packet should go next, not necessarily its final destination.

??? example "Try it: ask the kernel which route it would pick"
    Inside the Pod's network namespace:

    ```bash
    ip route
    ip route get 203.0.113.20   # the exact route, next hop and interface chosen
    ip neigh                    # ARP/neighbor table: the gateway's MAC address
    ```

    Some CNIs (Calico, Cilium) use a link-local gateway such as `169.254.1.1` with proxy ARP, so the "gateway" you see may not look like a normal subnet address. That's expected.

### Step 4: The Packet Leaves the Pod Through the Veth Pair

The packet is encapsulated in an Ethernet frame and transmitted through the Pod's eth0 interface.

Because eth0 is one end of a veth pair, the frame appears at the corresponding host-side virtual interface.

The packet has now moved from the Pod's network namespace into the host's networking environment.

It has not physically left the worker node.

No physical network cable was involved in this part of the journey. Everything happened inside the Linux kernel.

??? example "Try it: watch the packet come out of the cable"
    On the node, capture on the host end of the Pod's veth (found in section 2):

    ```bash
    sudo tcpdump -ni vethXXXX host 203.0.113.20
    ```

    Then run `curl https://example.com` in the Pod. You'll see the SYN with source `10.244.1.5`, still unchanged.

### Step 5: The Host Processes the Packet

The worker node now receives the packet through its virtual networking infrastructure.

Depending on the CNI implementation, the packet may encounter:

- A Linux bridge
- Host routing tables
- Network policy enforcement
- Netfilter hooks
- Connection tracking
- eBPF programs
- Traffic control mechanisms

The host determines whether the packet should be delivered locally, forwarded to another worker node, or sent outside the cluster.

In our example, the destination is an external IP address.

The host's routing table determines the appropriate outgoing interface and next hop.

A simplified host routing table might look like:

```text
default via 192.168.1.1 dev ens192
192.168.1.0/24 dev ens192 scope link
10.244.1.0/24 dev cni0 scope link
```

The packet is selected for forwarding through ens192, the worker node's primary network interface.

??? example "Try it: the node's forwarding decision"
    On the node:

    ```bash
    ip route
    ip route get 203.0.113.20 from 10.244.1.5 iif vethXXXX   # route for a packet arriving from the Pod
    sysctl net.ipv4.ip_forward                                # must be 1, or the node won't forward Pod traffic
    sudo tc filter show dev vethXXXX ingress                  # eBPF programs attached (Cilium, Calico eBPF)
    ```

### Step 6: Source Network Address Translation

Our Pod has the IP address 10.244.1.5.

This address is private and may not be routable outside the Kubernetes networking environment.

Even if the packet successfully reaches an external destination, the destination needs a valid route to send a response back.

In many traditional Kubernetes setups, this problem is addressed using Source Network Address Translation, or SNAT.

Before the packet leaves the worker node, its source IP address may be translated from the Pod IP to the worker node's IP.

Before SNAT:

```text
10.244.1.5:49152 → 203.0.113.20:443
```

After SNAT:

```text
192.168.1.10:49152 → 203.0.113.20:443
```

The source port may also be translated if necessary.

This is commonly implemented through iptables masquerading rules or an equivalent mechanism provided by the CNI.

However, SNAT is not mandatory in every Kubernetes environment. If Pod IP addresses are directly routable through the underlying infrastructure, the original source IP may be preserved.

??? example "Try it: find the masquerade rule"
    On the node:

    ```bash
    sudo iptables -t nat -S POSTROUTING                 # look for MASQUERADE / CNI-specific chains
    sudo iptables -t nat -L POSTROUTING -n -v           # packet counters show which rule is matching
    sudo nft list ruleset | grep -i -B2 masquerade      # nftables-based setups
    ```

    !!! note "On AWS EKS"
        With the AWS VPC CNI, Pods get real VPC IPs, but traffic leaving the VPC is still SNAT'd to the node's primary IP by default (`AWS_VPC_K8S_CNI_EXTERNALSNAT=false`). Check it with `kubectl -n kube-system get ds aws-node -o yaml | grep -A1 EXTERNALSNAT`.

### Step 7: Connection Tracking Records the Translation

An important question arises here.

If the source IP address has been changed from the Pod's IP to the worker node's IP, how does the worker node know which Pod should receive the response?

This is where connection tracking comes into play.

In a traditional Linux networking setup, the kernel's connection tracking subsystem maintains information about network flows and their associated NAT mappings.

Conceptually, it records a relationship such as:

```text
Original source:
10.244.1.5:49152

Translated source:
192.168.1.10:49152

Remote destination:
203.0.113.20:443
```

When a response arrives, the kernel can use this information to reverse the translation and deliver the packet to the original Pod.

Connection tracking is not the same as the application's TCP socket state, although both maintain information about network connections for different purposes.

??? example "Try it: see the NAT mapping in conntrack"
    On the node, while the connection is open:

    ```bash
    sudo conntrack -L -d 203.0.113.20          # entries for our destination
    sudo conntrack -L -s 10.244.1.5 -p tcp     # everything our Pod has open
    sudo conntrack -E -p tcp --dport 443       # live stream of new/updated/destroyed flows
    sudo conntrack -S                          # stats: look for insert_failed and drop
    cat /proc/sys/net/netfilter/nf_conntrack_count /proc/sys/net/netfilter/nf_conntrack_max
    ```

    Each entry shows two directions: the original (`src=10.244.1.5`) and the expected reply (`dst=192.168.1.10`). That pair *is* the NAT mapping. If `nf_conntrack_count` approaches `nf_conntrack_max`, new connections get dropped.

### Step 8: The Packet Leaves the Worker Node

The packet is transmitted through the worker node's primary network interface.

If the worker node is a virtual machine, the packet typically travels through a virtual NIC and the hypervisor's networking infrastructure before reaching the underlying network.

Depending on the environment, it may then pass through:

- Physical or virtual switches
- Routers
- Firewalls
- Cloud networking infrastructure
- NAT gateways
- Internet service providers

If the worker node itself uses a private IP address, another layer of NAT may translate the source to a publicly routable IP address.

For example:

```text
Pod IP:
10.244.1.5

Worker node IP:
192.168.1.10

Public egress IP:
198.51.100.50
```

The external server sees the public egress IP, not necessarily the original Pod IP.

??? example "Try it: compare what each hop sees"
    ```bash
    # On the node: the packet leaving the physical/virtual NIC, now with the node IP as source
    sudo tcpdump -ni ens192 host 203.0.113.20

    # From the Pod: the public IP the internet actually sees
    kubectl exec POD -- curl -s https://ifconfig.me

    # From the Pod: where along the path the packet stops (needs mtr in the image or netshoot)
    mtr -rwc 5 -T -P 443 203.0.113.20
    ```

## 4. Journey Two: The Response Returns to the Pod

The external server receives the TCP SYN packet and generates a SYN-ACK response.

The response is addressed to the source IP and port observed by the external server.

If multiple layers of NAT were involved, the reverse translations take place as the packet travels back.

When the response reaches the worker node, the Linux connection tracking subsystem identifies the existing flow and reverses the worker node's source NAT operation.

Before reverse translation:

```text
203.0.113.20:443 → 192.168.1.10:49152
```

After reverse translation:

```text
203.0.113.20:443 → 10.244.1.5:49152
```

The host consults its routing information and forwards the packet toward the virtual interface associated with the Pod.

The packet travels through the veth pair and enters the Pod's network namespace.

The Pod's TCP stack identifies the socket associated with the connection and processes the SYN-ACK.

The Pod sends an ACK to complete the TCP three-way handshake.

Once the TCP connection is established, the TLS handshake takes place, followed by the encrypted HTTP request and response.

From the application's perspective, it is simply communicating with an external HTTPS server.

The application does not need to know how many virtual interfaces, routing decisions, or NAT translations were involved.

??? example "Try it: watch the round trip end to end"
    Run two captures on the node at the same time, then `curl` from the Pod:

    ```bash
    sudo tcpdump -ni ens192   host 203.0.113.20 and tcp port 443   # outside: node IP
    sudo tcpdump -ni vethXXXX host 203.0.113.20 and tcp port 443   # inside: Pod IP
    ```

    You'll see the same SYN, SYN-ACK, ACK on both, with only the Pod/node address swapped.

    To see the TCP and TLS phases from the application's point of view:

    ```bash
    kubectl exec POD -- curl -sv -o /dev/null \
      -w 'dns=%{time_namelookup} tcp=%{time_connect} tls=%{time_appconnect} total=%{time_total}\n' \
      https://example.com
    ```

## 5. Journey Three: Communication Between Pods on the Same Node

Let's introduce another Pod.

```text
Worker Node 1: 192.168.1.10

Pod A: 10.244.1.5
Pod B: 10.244.1.6
```

Suppose Pod A wants to communicate directly with Pod B.

The packet leaves Pod A through its eth0 interface and enters the host networking environment through its veth pair.

The host's networking dataplane determines that the destination belongs to another Pod running on the same node.

In a bridge-based implementation, the Linux bridge can forward the Ethernet frame toward Pod B's virtual interface.

In a routed or eBPF-based implementation, the forwarding mechanism may be different.

The packet then enters Pod B's network namespace.

The packet never needs to leave the worker node.

Normally, the original Pod IP addresses are preserved:

```text
10.244.1.5 → 10.244.1.6
```

This is one of the fundamental principles of the Kubernetes networking model: Pods should be able to communicate with other Pods without requiring network address translation between them, subject to applicable network policies.

??? example "Try it: same-node Pod to Pod"
    ```bash
    kubectl exec POD_A -- ping -c 3 10.244.1.6
    kubectl exec POD_A -- curl -s 10.244.1.6:8080
    ```

    On the node:

    ```bash
    bridge fdb show br cni0 | grep -v permanent   # MAC addresses the bridge has learned
    ip route | grep 10.244.1.6                    # routed CNIs use a per-Pod /32 route instead
    sudo tcpdump -ni any host 10.244.1.6          # source stays 10.244.1.5: no NAT
    ```

## 6. Journey Four: Communication Between Pods on Different Nodes

Now let's introduce a second worker node.

```text
Worker Node 1: 192.168.1.10
Pod A: 10.244.1.5

Worker Node 2: 192.168.1.11
Pod C: 10.244.2.5
```

Pod A wants to communicate with Pod C.

The packet leaves Pod A and enters Worker Node 1.

Worker Node 1 needs to know how to reach the network containing Pod C.

There are two common approaches to accomplishing this.

### Overlay Networking

In an overlay network, the original packet is encapsulated inside another network packet.

Technologies such as VXLAN and Geneve can be used for this purpose.

The original packet contains:

```text
Source:      10.244.1.5
Destination: 10.244.2.5
```

An outer packet is added:

```text
Source:      192.168.1.10
Destination: 192.168.1.11
```

The underlying infrastructure only needs to know how to route traffic between the worker nodes.

When Worker Node 2 receives the encapsulated packet, it removes the outer encapsulation and forwards the original packet to Pod C.

The destination Pod sees the original source Pod IP.

### Native Routing

In a native routing implementation, the underlying network knows how to reach Pod IP addresses or Pod subnets.

Worker Node 1 forwards the original packet toward Worker Node 2 without requiring overlay encapsulation.

This can be accomplished using static routes, dynamic routing protocols such as BGP, or cloud-native networking mechanisms.

AWS VPC CNI, for example, integrates Pod networking with the underlying VPC networking infrastructure.

Both overlay networking and native routing accomplish the same fundamental objective: making Pods on different worker nodes reachable.

They differ in how the underlying infrastructure delivers the packets.

??? example "Try it: overlay or native routing?"
    On Worker Node 1:

    ```bash
    ip route | grep 10.244.2.         # which interface/next hop leads to Node 2's Pod subnet
    ip -d link show type vxlan        # VXLAN devices, e.g. flannel.1, vxlan.calico, cilium_vxlan
    ip -d link show type geneve       # Geneve devices (e.g. cilium_geneve)

    # Overlay: Pod IPs are hidden inside UDP between the node IPs
    sudo tcpdump -ni ens192 udp port 4789    # VXLAN (Flannel uses 8472)
    sudo tcpdump -ni ens192 udp port 6081    # Geneve

    # Native routing: Pod IPs appear directly on the wire
    sudo tcpdump -ni ens192 host 10.244.2.5
    ```

    For Calico with BGP, `sudo calicoctl node status` shows the BGP peers that exchange Pod routes.

    !!! warning "Overlay MTU"
        Encapsulation adds about 50 bytes. If the Pod MTU isn't reduced to match, small requests work but large responses hang. Compare `kubectl exec POD -- ip link show eth0` with the node's `ip link show ens192`, and test with `ping -M do -s 1400 10.244.2.5`.

## 7. Journey Five: Communication Through a Kubernetes Service

Pods are temporary resources.

A Pod can be terminated, recreated, or scheduled onto another worker node. When this happens, its IP address may change.

Applications cannot reliably depend on individual Pod IP addresses.

Kubernetes addresses this problem through Services.

Suppose we have the following Service:

```text
Service: backend-service
ClusterIP: 10.96.20.100
Port: 80

Backend Pod A: 10.244.1.6:8080
Backend Pod B: 10.244.2.5:8080
```

An application executes:

`curl http://backend-service`

CoreDNS resolves backend-service to the Service's ClusterIP, 10.96.20.100.

The application generates a packet destined for:

```text
10.96.20.100:80
```

But where does this IP address actually exist?

In a traditional iptables-based kube-proxy implementation, the ClusterIP is a virtual IP implemented through networking rules rather than a conventional interface with a listening application.

Kube-proxy has already programmed the Linux networking dataplane with rules describing the Service and its backend endpoints.

When the packet encounters these rules, a backend Pod is selected.

Destination Network Address Translation, or DNAT, changes the destination:

Before DNAT:

```text
10.244.1.5:49152 → 10.96.20.100:80
```

After DNAT:

```text
10.244.1.5:49152 → 10.244.2.5:8080
```

The packet is then forwarded toward the selected backend Pod.

Connection tracking maintains the translation so that subsequent packets in the same connection continue to reach the appropriate backend and response packets are translated consistently.

The client application continues to believe that it is communicating with the Service IP.

This is how Kubernetes provides a stable network identity for a dynamically changing collection of Pods.

Notice that kube-proxy itself does not need to receive and forward every application packet. In this implementation, it programs the kernel, and the kernel handles the actual packet forwarding.

??? example "Try it: trace a Service IP to a Pod"
    ```bash
    kubectl get svc backend-service -o wide
    kubectl get endpointslices -l kubernetes.io/service-name=backend-service -o wide
    kubectl describe svc backend-service   # empty Endpoints = selector doesn't match any ready Pod
    ```

    On the node, iptables mode: follow the chain from Service to backend.

    ```bash
    sudo iptables -t nat -L KUBE-SERVICES -n | grep 10.96.20.100    # → KUBE-SVC-XXXX
    sudo iptables -t nat -L KUBE-SVC-XXXX -n                         # → one KUBE-SEP-YYYY per Pod, with probabilities
    sudo iptables -t nat -L KUBE-SEP-YYYY -n                         # → the DNAT to 10.244.2.5:8080
    sudo conntrack -L -d 10.96.20.100                                # live DNAT mappings
    ```

    Other dataplanes:

    ```bash
    sudo ipvsadm -Ln -t 10.96.20.100:80                                  # IPVS mode
    sudo nft list table ip kube-proxy                                    # nftables mode
    kubectl -n kube-system exec ds/cilium -- cilium-dbg service list     # Cilium kube-proxy replacement
    ```

    You won't find `10.96.20.100` with `ip addr` in iptables mode, and `ping` to a ClusterIP usually fails. That's normal: only the Service's TCP/UDP ports are translated. Test with `curl` or `nc -zv` instead.

## 8. Journey Six: From the Internet to a Kubernetes Pod

So far, we have discussed traffic originating inside the cluster.

Now let's reverse the scenario.

Suppose a user opens a browser and accesses:

`https://myapplication.example.com`

The application is hosted inside a Kubernetes cluster.

A common architecture looks like this:

```text
Internet Client
      |
External DNS
      |
External Load Balancer
      |
Ingress Controller / Gateway
      |
Kubernetes Service
      |
Application Pod
```

### Step 1: External DNS Resolution

The user's browser resolves myapplication.example.com.

The DNS response points to a publicly reachable load balancer, gateway, or another externally accessible endpoint.

Unlike Kubernetes internal DNS, this resolution normally happens through public or enterprise DNS infrastructure.

### Step 2: The External Load Balancer Receives the Traffic

The browser establishes a connection to the load balancer.

Depending on its implementation, the load balancer may forward packets, proxy TCP connections, terminate TLS, or process HTTP requests.

In some Kubernetes environments, the load balancer forwards traffic to a NodePort on one of the worker nodes.

In others, it can communicate directly with Pod IP addresses.

!!! tip "Seeing the user's real IP: `externalTrafficPolicy: Local`"
    With the default `externalTrafficPolicy: Cluster`, traffic that arrives on a NodePort may be forwarded to a Pod on *another* node, and is SNAT'd on the way, so the Pod sees a node IP instead of the client's. Setting `externalTrafficPolicy: Local` only sends traffic to nodes that run a backend Pod and **preserves the client IP**.

### Step 3: Traffic Reaches the Ingress Controller or Gateway

The Ingress controller or Gateway implementation examines the incoming traffic.

For HTTP-based routing, it can make decisions based on:

- Hostname
- URL path
- HTTP headers
- Other configured routing conditions

For example:

```text
myapplication.example.com/api
    → backend-service

myapplication.example.com/web
    → frontend-service
```

The controller or Gateway dataplane selects the appropriate backend.

Depending on the implementation, it may send traffic through a Kubernetes Service or directly to one of its backend Pod endpoints.

### Step 4: Traffic Reaches the Application Pod

The worker node's networking dataplane forwards the traffic toward the selected application Pod.

Network policies may be evaluated along the way.

Eventually, the packet enters the Pod's network namespace and reaches the socket on which the application is listening.

The application processes the request and generates a response.

### An Important Distinction About Proxies

When a Layer 7 reverse proxy is involved, the connection from the client to the proxy and the connection from the proxy to the backend application are generally separate TCP connections.

For example:

```text
Connection 1:
Client → Gateway

Connection 2:
Gateway → Application Pod
```

Each connection has its own TCP state, source and destination ports, and lifecycle.

Therefore, what we describe as the journey of a request is not always the journey of one unchanged network packet.

A proxy may consume the original packet, process the application data, and generate entirely new packets for the backend connection.

This distinction is particularly important when troubleshooting load balancers, service meshes, Ingress controllers, and API gateways.

??? example "Try it: walk inbound traffic hop by hop"
    Work from the outside in. The first hop that fails is where to look.

    ```bash
    # 1. External DNS: does the name point at the load balancer?
    dig +short myapplication.example.com
    kubectl get svc -A --field-selector spec.type=LoadBalancer   # EXTERNAL-IP column

    # 2. Load balancer → NodePort: does the node answer on the NodePort?
    kubectl get svc -n INGRESS_NS INGRESS_SVC -o wide
    curl -sv http://NODE_IP:NODE_PORT

    # 3. Ingress / Gateway routing: is the host/path rule accepted and pointing at the right Service?
    kubectl get ingress -A
    kubectl get gateway,httproute -A
    kubectl describe httproute ROUTE      # check the Accepted and ResolvedRefs conditions
    kubectl logs -n INGRESS_NS deploy/INGRESS_CONTROLLER --tail=50

    # Bypass DNS and hit the load balancer directly with the right Host header
    curl -sv -H 'Host: myapplication.example.com' http://LB_IP/api
    curl -sv --resolve myapplication.example.com:443:LB_IP https://myapplication.example.com/api

    # 4. Service → Pod: are there ready endpoints, and does the app answer when you skip the proxy?
    kubectl get endpointslices -l kubernetes.io/service-name=backend-service
    kubectl port-forward svc/backend-service 8080:80   # then curl localhost:8080
    kubectl exec POD -- ss -tlnp                        # is the app listening on the port you expect?
    ```

    Because the proxy opens a new connection, capture on both sides of it separately: client → gateway Pod, then gateway Pod → backend Pod.

## 9. Where Do Network Policies Fit Into This Journey?

So far, we have assumed that communication is permitted.

However, Kubernetes also provides NetworkPolicy resources to control which workloads can communicate with each other.

For example, we might want:

- Frontend Pods to communicate with backend Pods.
- Backend Pods to communicate with database Pods.
- Database Pods to reject traffic from unrelated namespaces.
- Application Pods to access DNS but restrict other outbound traffic.

The Kubernetes API server stores the desired network policy configuration.

A compatible networking implementation, such as Cilium or Calico, translates that configuration into actual enforcement mechanisms.

Depending on the implementation, enforcement may happen through iptables rules, eBPF programs, or other networking mechanisms.

When a packet travels through the networking dataplane, it can be evaluated against these policies.

If the traffic is not permitted, it may be dropped or rejected.

This means that having a valid IP address, a working DNS resolution, and a correct routing table does not necessarily guarantee successful connectivity.

??? example "Try it: is a policy dropping the packet?"
    ```bash
    kubectl get networkpolicy -A
    kubectl describe networkpolicy -n NAMESPACE POLICY
    kubectl get pod POD --show-labels                  # policies select Pods by label
    kubectl get ciliumnetworkpolicy,ciliumclusterwidenetworkpolicy -A
    kubectl get globalnetworkpolicy                     # Calico (with the Calico API server)
    ```

    Watch drops as they happen:

    ```bash
    hubble observe --verdict DROPPED --pod NAMESPACE/POD                        # Cilium + Hubble
    kubectl -n kube-system exec ds/cilium -- cilium-dbg monitor --type drop     # Cilium without Hubble
    ```

    A common gotcha: a default-deny egress policy also blocks DNS. If names stop resolving after adding a policy, allow UDP and TCP port 53 to the `kube-dns` Pods. For a real-world rollout, see the [Cilium network isolation case study](../../case-studies/cilium-isolation.md).

## 10. Observing the Packet Journey in a Real Cluster

One of the best ways to understand these concepts is to observe them directly.

Here are some useful commands for exploring a traditional Linux-based Kubernetes cluster.

### Inspect the Pod and Its Location

```bash
kubectl get pods -A -o wide
kubectl get nodes -o wide
```

These commands show Pod IP addresses, worker node assignments, and node IP addresses.

### Inspect the Pod's Network Namespace

From a Pod containing the necessary networking utilities:

```bash
ip addr
ip route
ip neigh
cat /etc/resolv.conf
ss -nt
```

These commands reveal the Pod's interfaces, routing table, neighbor information, DNS configuration, and TCP sockets.

If the image doesn't include these tools, run them from outside the Pod:

```bash
kubectl exec -it POD -- ip addr                                    # if the image has iproute2
kubectl debug -it POD --image=nicolaka/netshoot --target=CONTAINER # shares the Pod's network namespace
sudo nsenter -t PID -n ip addr                                     # on the node (see section 2 for PID)
```

### Inspect the Worker Node

```bash
ip addr
ip route
ip link
bridge link
lsns -t net
```

These commands help identify the host's network interfaces, virtual interfaces, bridges, routes, and network namespaces.

A few more that help:

```bash
ip link show type veth              # only the host ends of Pod veth pairs
ip -d link show type vxlan          # overlay tunnel devices
sudo crictl pods                    # Pod sandboxes, to map namespaces back to Pods
kubectl debug node/NODE -it --image=nicolaka/netshoot   # a shell on the node without SSH
```

### Inspect NAT and Connection Tracking

For a traditional netfilter-based implementation:

```bash
sudo iptables -t nat -L -n -v
sudo nft list ruleset
sudo conntrack -L
```

These commands help reveal NAT rules, firewall configuration, and tracked network flows.

Narrow them down to what you're chasing:

```bash
sudo iptables -t nat -L KUBE-SERVICES -n | head      # Service IP → KUBE-SVC chains
sudo iptables -t nat -S POSTROUTING                  # SNAT / masquerade rules
sudo conntrack -L -s 10.244.1.5                      # flows from one Pod
sudo conntrack -S                                    # drops and insert failures
```

### Capture Packets

```bash
sudo tcpdump -ni any host 10.244.1.5
```

To inspect traffic at a specific interface:

```bash
sudo tcpdump -ni eth0
sudo tcpdump -ni ens192
```

By capturing traffic at different points, we can observe how source and destination addresses change as packets move through the networking stack.

Handy variations:

```bash
sudo tcpdump -ni vethXXXX port 53                         # DNS queries leaving one Pod
sudo tcpdump -ni any 'tcp[tcpflags] & (tcp-syn|tcp-rst) != 0'   # only connection attempts and resets
sudo tcpdump -ni any host 10.244.1.5 -w /tmp/pod.pcap     # save to open in Wireshark
```

### Inspect Kubernetes Services and Endpoints

```bash
kubectl get svc -A
kubectl get endpointslices -A
```

These commands help establish the relationship between virtual Service IP addresses and actual backend Pod IP addresses.

The exact commands and observable interfaces depend on the CNI implementation, kube-proxy mode, installed utilities, and available privileges.

### Debug Checklist: Follow the Packet

When something breaks, turn each question from the next section into a command:

| Question | Where to look | Command |
|---|---|---|
| Where was it generated? | Pod | `ss -tnp`, `kubectl logs POD` |
| Did the name resolve? | Pod → CoreDNS | `cat /etc/resolv.conf`, `dig +search NAME`, CoreDNS logs |
| Which interface did it leave through? | Pod | `ip route get DEST_IP` |
| Did it reach the host? | Node, veth | `tcpdump -ni vethXXXX host DEST_IP` |
| Which routing decision was made? | Node | `ip route get DEST_IP from POD_IP iif vethXXXX` |
| Was its source or destination translated? | Node | `iptables -t nat -L -n -v`, `conntrack -L -d DEST_IP` |
| Was a network policy applied? | CNI | `kubectl get networkpolicy -A`, `hubble observe --verdict DROPPED` |
| Did it reach the destination socket? | Destination Pod | `ss -tlnp`, `tcpdump` on the destination veth |
| Did the response make it back? | Both nodes | Paired `tcpdump` on the node NIC and the Pod veth |

More general commands are in [Networking commands](../../notes/networking/commands.md) and the [Kubernetes operational checklist](../../notes/kubernetes/operational-checklist.md).

## 11. Kubernetes Networking Is Ultimately Linux Networking

When we look at Kubernetes networking from the outside, it can appear to be an entirely new networking ecosystem.

But underneath the abstractions, we repeatedly encounter familiar concepts:

- Processes and sockets
- Network namespaces
- Virtual network interfaces
- Ethernet frames
- IP addresses
- Routing tables
- DNS resolution
- Packet forwarding
- Network address translation
- Connection tracking
- Firewalls
- Encapsulation
- Reverse proxies

Kubernetes introduces orchestration and automation around these technologies.

Instead of manually creating network namespaces, assigning IP addresses, configuring interfaces, maintaining routes, and updating firewall rules every time an application starts or stops, Kubernetes and its networking components automate these operations based on the desired state of the cluster.

The underlying networking principles remain largely the same.

Once we understand how a packet moves through the Linux kernel, many Kubernetes networking abstractions become much easier to understand.

And when something breaks, instead of randomly restarting Pods or changing Kubernetes configurations, we can follow the packet.

Where was it generated?

Which interface did it leave through?

Which routing decision was made?

Was its source or destination translated?

Was a network policy applied?

Did it reach the destination socket?

Did the response make it back?

Ultimately, understanding Kubernetes networking is about understanding the journey of a packet, one network namespace, one interface, and one routing decision at a time.
