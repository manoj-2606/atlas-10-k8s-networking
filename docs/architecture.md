# Atlas-10: Architecture — Mermaid Diagram Source

> Render at [mermaid.live](https://mermaid.live) or paste into GitHub README for auto-rendering.

```mermaid
graph TB
    subgraph Internet
        USER[👤 User / Browser]
    end

    subgraph Azure["☁️ Azure (centralindia)"]
        subgraph VNet["VNet — atlas-10-vnet"]
            subgraph AKS["AKS Cluster — atlas-10-aks"]

                subgraph IngressNS["ingress-nginx namespace"]
                    IC[NGINX Ingress Controller
LoadBalancer IP]
                end

                subgraph AtlasNS["atlas namespace"]
                    FE_SVC[frontend-svc
ClusterIP :80]
                    FE_POD[atlas-frontend
NGINX Proxy]
                    BE_SVC[backend-svc
ClusterIP :8000]
                    BE_POD[atlas-backend
FastAPI]

                    NP1[🔒 deny-all
Block ALL]
                    NP2[🔓 allow-fe→be
TCP 8000]
                    NP3[🔓 allow-ingress→fe
TCP 80]
                    NP4[🔓 allow-dns
UDP/TCP 53]
                end

                subgraph KubeSystem["kube-system namespace"]
                    DNS[CoreDNS
10.0.0.10:53]
                end
            end
        end
        ACR[Azure Container Registry
atlas10acr]
    end

    USER -->|HTTP| IC
    IC -->|"✅ Allowed (NP3)"| FE_SVC
    FE_SVC --> FE_POD
    FE_POD -->|"✅ Allowed (NP2)"| BE_SVC
    BE_SVC --> BE_POD
    BE_POD -.->|"❌ Blocked (NP1)"| FE_SVC
    FE_POD -.->|"DNS Query (NP4)"| DNS
    BE_POD -.->|"DNS Query (NP4)"| DNS
    ACR -.->|"Image Pull"| FE_POD
    ACR -.->|"Image Pull"| BE_POD

    classDef allowed fill:#238636,stroke:#2ea043,color:#fff
    classDef blocked fill:#da3633,stroke:#f85149,color:#fff
    classDef service fill:#1f6feb,stroke:#388bfd,color:#fff
    classDef policy fill:#f0883e,stroke:#d29922,color:#fff

    class FE_SVC,BE_SVC service
    class NP1 blocked
    class NP2,NP3,NP4 allowed
    class IC,DNS policy
```
