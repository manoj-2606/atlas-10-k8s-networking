# Atlas-10: Architecture Diagram Prompt

Use this prompt with draw.io, Excalidraw, or any diagram tool to generate the architecture PNG.

## Title
**Atlas-10: Kubernetes Networking — Architecture**

## Components (left to right, top to bottom)

### External Layer
- **User/Browser** — icon: person/globe
- **Azure DevOps Pipeline** — purple box, 17 stages listed

### Azure Layer (blue boundary)
- **Resource Group** — rg-atlas-10-dev
- **VNet** — atlas-10-vnet (10.0.0.0/16)
- **ACR** — Basic tier, stores atlas-frontend + atlas-backend images

### AKS Cluster (green boundary)
- **ingress-nginx namespace** — NGINX Ingress Controller (LoadBalancer)
- **atlas namespace** — Frontend Pod + Backend Pod + ClusterIP Services
- **kube-system namespace** — CoreDNS (10.0.0.10)

### NetworkPolicy Layer (orange/red boundary)
- **deny-all** — red border around atlas namespace (blocks everything)
- **allow-frontend→backend** — green arrow, TCP 8000
- **allow-ingress→frontend** — green arrow, TCP 80
- **allow-dns** — blue arrow, UDP/TCP 53 to kube-system

## Arrows
- ✅ Green solid: allowed traffic (frontend→backend, ingress→frontend)
- ❌ Red dashed: blocked traffic (backend→frontend, any→external)
- 🔵 Blue dashed: DNS resolution (all pods→CoreDNS)
- ⬜ Gray dashed: image pull from ACR

## Color Coding
- Azure resources: #0078D4 (blue)
- Kubernetes resources: #326CE5 (k8s blue)
- Allowed traffic: #238636 (green)
- Blocked traffic: #DA3633 (red)
- NetworkPolicy: #F0883E (orange)
- DNS: #1F6FEB (lighter blue)

## Layout
1. User at top
2. NGINX Ingress Controller below
3. Frontend Pod → Backend Pod (left to right)
4. NetworkPolicy annotations on arrows
5. CoreDNS at bottom-right
6. ACR at far right
