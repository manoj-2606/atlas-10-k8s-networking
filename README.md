# Atlas-10: Kubernetes Networking Deep Dive

> **Progressive NetworkPolicy enforcement, CoreDNS resolution, NGINX Ingress routing, and Calico CNI — proving network-level security and observability on AKS.**

[![Azure](https://img.shields.io/badge/Azure-centralindia-0078D4?logo=microsoftazure)](https://portal.azure.com)
[![Terraform](https://img.shields.io/badge/Terraform-v1.9.8-844FBA?logo=terraform)](https://www.terraform.io)
[![AKS](https://img.shields.io/badge/AKS-Calico_CNI-326CE5?logo=kubernetes)](https://learn.microsoft.com/en-us/azure/aks)
[![Pipeline](https://img.shields.io/badge/Azure_DevOps-15_Stages-0078D4?logo=azuredevops)](https://dev.azure.com)
[![OIDC](https://img.shields.io/badge/Auth-OIDC%2FWIF-238636?logo=openid)](https://learn.microsoft.com/en-us/entra/workload-id)
[![License](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

---

## Architecture

![Atlas-10 Architecture](docs/architecture.png)

### Network Topology

```
Internet
    │
    ▼ HTTP :80
┌──────────────────────────────────────────────────┐
│  Azure (centralindia) · VNet 10.1.0.0/16         │
│  ┌────────────────────────────────────────────┐   │
│  │  AKS Cluster · Calico CNI · B2s nodes      │   │
│  │  Subnet: 10.1.1.0/24                       │   │
│  │                                             │   │
│  │  ┌─ ingress-nginx namespace ─────────────┐  │   │
│  │  │  NGINX Ingress Controller             │  │   │
│  │  │  LoadBalancer · Path-based routing    │  │   │
│  │  │  / → frontend:80                      │  │   │
│  │  │  /api → backend:8000                  │  │   │
│  │  └───────────────────────────────────────┘  │   │
│  │          │                    │              │   │
│  │  ┌─ atlas namespace ─────────────────────┐  │   │
│  │  │  ┌─────────────────────────────────┐  │  │   │
│  │  │  │  🛡️ deny-all (Deny ALL traffic) │  │  │   │
│  │  │  └─────────────────────────────────┘  │  │   │
│  │  │  ┌──────────┐  ALLOWED  ┌──────────┐  │  │   │
│  │  │  │ Frontend │ ───────► │ Backend  │  │  │   │
│  │  │  │ NGINX    │          │ FastAPI  │  │  │   │
│  │  │  │ :80      │          │ :8000    │  │  │   │
│  │  │  └──────────┘          └──────────┘  │  │   │
│  │  └───────────────────────────────────────┘  │   │
│  │          │                    │              │   │
│  │  ┌─ kube-system namespace ───────────────┐  │   │
│  │  │  CoreDNS (10.0.0.10) · UDP/TCP :53   │  │   │
│  │  └───────────────────────────────────────┘  │   │
│  └────────────────────────────────────────────┘   │
└──────────────────────────────────────────────────┘
```

---

## What This Project Demonstrates

| Capability | Implementation |
|---|---|
| **Multi-service networking** | Frontend (NGINX reverse proxy) → Backend (FastAPI) via ClusterIP |
| **NetworkPolicy progressive enforcement** | deny-all → allow-frontend-to-backend → allow-dns → allow-ingress-to-frontend |
| **Ingress routing** | NGINX Ingress Controller with path-based routing and rewrite-target |
| **DNS resolution** | CoreDNS flow: Pod → /etc/resolv.conf → 10.0.0.10 → FQDN → ClusterIP |
| **Calico CNI** | Required for NetworkPolicy enforcement on AKS |
| **Connectivity verification** | Structured pass/fail test matrix at every stage |
| **Troubleshooting methodology** | 6-step "Service not reachable" debug runbook |

---

## Tech Stack

| Component | Technology | Purpose |
|---|---|---|
| Infrastructure | Terraform v1.9.8 (azurerm ~> 4.14) | AKS + ACR + VNet provisioning |
| Container Runtime | Docker | Frontend (NGINX) + Backend (FastAPI) images |
| CNI Plugin | Calico | NetworkPolicy enforcement |
| Ingress | NGINX Ingress Controller | External traffic → ClusterIP services |
| DNS | CoreDNS | Service discovery within cluster |
| Network Security | Kubernetes NetworkPolicy | deny-all baseline + selective allow rules |
| CI/CD | Azure DevOps (15-stage pipeline) | Progressive staged verification |
| Auth | OIDC / Workload Identity Federation | Zero stored credentials |
| Security Scanning | Trivy | Image CVE scanning + SBOM generation |
| State Backend | Azure Storage (atlastfstate2606) | Remote Terraform state |

---

## Infrastructure

| Resource | SKU / Config | Justification |
|---|---|---|
| AKS Cluster | Standard_B2s × 1 node | Minimum viable for 2 services + ingress controller |
| ACR | Basic | Sufficient for portfolio builds, lowest cost |
| VNet | 10.1.0.0/16 | Standard address space |
| AKS Subnet | 10.1.1.0/24 | 251 usable IPs — fits ephemeral demo |
| OS Disk | 30 GB | Minimum AKS node disk |
| K8s Version | Latest stable (checked via `az aks get-versions`) | Region-specific |
| Network Plugin | Azure CNI | Required for Calico NetworkPolicy |
| Network Policy | Calico | Only option that enforces NetworkPolicy on AKS |

**Estimated cost:** ~₹50 ($0.60) per execution day. All resources tagged with `destroy-by: end-of-day`.

---

## NetworkPolicy: Progressive Enforcement

This is the core concept of P10. NetworkPolicies are **additive** — multiple policies are OR'd, never AND'd. The deny-all sets a zero-trust baseline, then each subsequent policy opens exactly one hole.

### Policy Stack

| Order | File | What It Does | Effect |
|---|---|---|---|
| 1 | `01-deny-all.yaml` | Deny ALL ingress + egress for all pods in `atlas` namespace | Everything blocked — including DNS |
| 2 | `02-allow-frontend-to-backend.yaml` | Allow frontend → backend on port 8000 (requires BOTH ingress on backend AND egress on frontend) | Frontend can reach backend |
| 3 | `04-allow-dns.yaml` | Allow ALL pods → kube-system namespace on UDP/TCP port 53 | DNS resolution restored |
| 4 | `03-allow-ingress-to-frontend.yaml` | Allow ingress-nginx namespace → frontend on port 80 | External traffic reaches frontend |

### Why Two Rules for Frontend→Backend

This is the detail that trips people up. With deny-all blocking both ingress AND egress:

```
Rule 1 (Ingress on backend):  "backend accepts traffic from frontend on :8000"
Rule 2 (Egress on frontend):  "frontend can send traffic to backend on :8000"
```

**Without BOTH rules, the connection fails.** Ingress-only means the backend accepts it but the frontend's egress is still blocked. Both are in `02-allow-frontend-to-backend.yaml`.

### Verification Matrix

The pipeline verifies connectivity at every stage:

| Stage | Frontend→Backend | Backend→Frontend | External→Frontend | DNS |
|---|---|---|---|---|
| After deploy (open) | ✅ PASS | ✅ PASS | ✅ PASS | ✅ PASS |
| After deny-all | ❌ BLOCKED | ❌ BLOCKED | ❌ BLOCKED | ❌ BLOCKED |
| After allow-frontend-backend | ✅ PASS | ❌ BLOCKED | ❌ BLOCKED | ❌ BLOCKED |
| After allow-dns + allow-ingress | ✅ PASS | ❌ BLOCKED | ✅ PASS | ✅ PASS |

---

## CoreDNS Resolution Flow

```
Pod makes request to "backend-svc"
    │
    ▼
/etc/resolv.conf
    nameserver 10.0.0.10        ← CoreDNS ClusterIP
    search atlas.svc.cluster.local svc.cluster.local cluster.local
    ndots:5
    │
    ▼
"backend-svc" has fewer than 5 dots
    → append search domains first
    → query: backend-svc.atlas.svc.cluster.local
    │
    ▼
CoreDNS (10.0.0.10)
    → resolves to ClusterIP of backend-svc
    → returns A record
    │
    ▼
Pod connects to ClusterIP → kube-proxy → Backend Pod IP
```

**Key insight:** `ndots:5` means any name with fewer than 5 dots tries search domains before the raw name. This is why `backend-svc` works without the FQDN — it auto-expands to `backend-svc.atlas.svc.cluster.local`.

---

## Pipeline Flow (15 Stages)

```
                    ┌─────────────┐
                    │  Bootstrap  │  Create TF state backend
                    └──────┬──────┘
                           │
                    ┌──────▼──────┐
                    │Infrastructure│  Terraform init/plan/apply
                    └──────┬──────┘
                           │
              ┌────────────┼────────────┐
              ▼            ▼            ▼
        ┌──────────┐ ┌──────────┐ ┌──────────────┐
        │Build     │ │Build     │ │Install       │
        │Backend   │ │Frontend  │ │Ingress Ctrl  │  ← PARALLEL
        │(Trivy)   │ │(Trivy)   │ │(Helm)        │
        └────┬─────┘ └────┬─────┘ └──────┬───────┘
             └─────────────┼──────────────┘
                           │
                    ┌──────▼──────┐
                    │Deploy Svcs  │  kubectl apply (namespace + deployments + services)
                    └──────┬──────┘
                           │
     ╔═════════════════════╧═══════════════════════╗
     ║     PROGRESSIVE STAGED VERIFICATION         ║
     ╠════════════════════════════════════════════╣
     ║                                             ║
     ║  ┌────────────────┐  ┌──────────────────┐   ║
     ║  │Test Open       │→│Apply deny-all     │   ║
     ║  │(all pass)      │  │                  │   ║
     ║  └────────────────┘  └────────┬─────────┘   ║
     ║                               │              ║
     ║  ┌────────────────┐  ┌────────▼─────────┐   ║
     ║  │Apply allow-    │←│Test All Blocked   │   ║
     ║  │frontend-backend│  │(all fail)        │   ║
     ║  └───────┬────────┘  └──────────────────┘   ║
     ║          │                                   ║
     ║  ┌───────▼────────┐  ┌──────────────────┐   ║
     ║  │Test Frontend→  │→│Apply allow-dns +  │   ║
     ║  │Backend (pass)  │  │allow-ingress     │   ║
     ║  └────────────────┘  └────────┬─────────┘   ║
     ║                               │              ║
     ║  ┌────────────────┐  ┌────────▼─────────┐   ║
     ║  │Deploy Ingress  │→│Test Ingress       │   ║
     ║  │Resource        │  │(external access) │   ║
     ║  └────────────────┘  └────────┬─────────┘   ║
     ║                               │              ║
     ║  ┌────────────────┐  ┌────────▼─────────┐   ║
     ║  │Full Conn Test  │→│DNS Debug Report   │   ║
     ║  │(all scenarios) │  │(resolution proof) │   ║
     ║  └────────────────┘  └──────────────────┘   ║
     ╚═════════════════════════════════════════════╝
                           │
                    ┌──────▼──────┐
                    │  Verify     │  Final state summary
                    └─────────────┘
```

---

## Execution Pattern: Progressive Staged Verification

**What makes P10 different:** No Helm charts. No ArgoCD. Raw `kubectl apply` with YAML manifests, deploying networking layers one at a time with connectivity verification between each step.

This proves you understand what each layer does — not just that you can deploy a stack.

```
1. Deploy all services (open network — no policies)
2. Test: everything connects → ✅
3. Apply deny-all
4. Test: nothing connects → ✅ (proves deny-all works)
5. Apply allow-frontend-to-backend
6. Test: only frontend→backend works → ✅ (proves selective policy)
7. Apply allow-dns + allow-ingress-to-frontend
8. Deploy Ingress resource
9. Test: external access works, backend still isolated → ✅
10. Full connectivity matrix + DNS debug report
```

---

## Project Structure

```
atlas-10-k8s-networking/
├── terraform/
│   ├── main.tf                              # AKS + ACR + VNet (via atlas-infra-base module)
│   ├── variables.tf                         # Input variables
│   ├── outputs.tf                           # AKS + ACR outputs
│   └── dev.tfvars                           # Environment values
├── app/
│   └── frontend/
│       ├── Dockerfile                       # NGINX reverse proxy image
│       ├── nginx.conf                       # Upstream backend + proxy config
│       └── index.html                       # Static frontend page
├── k8s/
│   ├── namespace.yaml                       # atlas namespace
│   ├── backend/
│   │   ├── deployment.yaml                  # atlas-platform-app (FastAPI)
│   │   └── service.yaml                     # backend-svc (ClusterIP :8000)
│   ├── frontend/
│   │   ├── deployment.yaml                  # atlas-frontend (NGINX)
│   │   └── service.yaml                     # frontend-svc (ClusterIP :80)
│   ├── ingress/
│   │   └── ingress.yaml                     # Path-based: / → frontend, /api → backend
│   └── network-policies/
│       ├── 01-deny-all.yaml                 # Default deny ingress + egress
│       ├── 02-allow-frontend-to-backend.yaml # Ingress on backend + Egress on frontend
│       ├── 03-allow-ingress-to-frontend.yaml # From ingress-nginx namespace
│       └── 04-allow-dns.yaml                # All pods → kube-system:53
├── troubleshooting/
│   └── NETWORK_DEBUG.md                     # 6-step debug runbook
├── scripts/
│   ├── infra.sh                             # Terraform init/plan/apply
│   ├── build-backend.sh                     # Build + scan + push backend image
│   ├── build-frontend.sh                    # Build + scan + push frontend image
│   ├── install-ingress.sh                   # Helm install NGINX Ingress Controller
│   ├── deploy-services.sh                   # kubectl apply namespace + deployments + services
│   ├── test-connectivity.sh                 # Structured pass/fail test (4 modes)
│   ├── apply-deny-all.sh                    # Apply deny-all NetworkPolicy
│   ├── apply-allow-frontend-backend.sh      # Apply frontend→backend allow rule
│   ├── apply-allow-ingress.sh               # Apply DNS + ingress allow rules
│   ├── deploy-ingress-resource.sh           # Apply Ingress YAML
│   ├── full-connectivity-test.sh            # Complete test matrix
│   ├── dns-debug.sh                         # CoreDNS resolution report
│   └── destroy.sh                           # Full teardown
├── pipelines/
│   ├── azure-pipelines.yml                  # 15-stage deploy pipeline
│   └── azure-pipelines-destroy.yml          # 2-stage destroy pipeline
├── docs/
│   ├── architecture.md                      # Mermaid diagram source
│   ├── architecture.png                     # Architecture diagram
│   ├── architecture-prompt.md               # Diagram generation prompt
│   ├── screenshots-guide.md                 # What to capture for README
│   └── dns-resolution.md                    # CoreDNS deep-dive
├── .pre-commit-config.yaml                  # gitleaks + terraform_fmt + terraform_validate
├── .gitignore                               # Terraform state + local files
└── README.md                                # This file
```

---

## Troubleshooting Runbook: "Service Not Reachable"

When a service can't be reached inside the cluster, follow this 6-step methodology:

### Step 1: Verify Service Exists
```bash
kubectl get svc -n atlas
# Check: ClusterIP assigned? Ports correct? Type = ClusterIP?
```

### Step 2: Verify Endpoints
```bash
kubectl get endpoints -n atlas
# Check: Pod IPs populated? If empty → labels don't match selector
```

### Step 3: Test DNS Resolution
```bash
kubectl exec -it debug-pod -n atlas -- nslookup backend-svc
kubectl exec -it debug-pod -n atlas -- nslookup backend-svc.atlas.svc.cluster.local
# Check: resolves to ClusterIP? If not → CoreDNS or NetworkPolicy blocking DNS
```

### Step 4: Test Direct Connectivity
```bash
kubectl exec -it debug-pod -n atlas -- wget -qO- --timeout=5 http://backend-svc:8000/health
# Check: response? timeout? connection refused?
```

### Step 5: Check NetworkPolicy
```bash
kubectl get networkpolicy -n atlas
kubectl describe networkpolicy -n atlas
# Check: deny-all exists? Allow rules match source pod labels?
# Remember: NetworkPolicies are ADDITIVE (OR'd) — check ALL policies
```

### Step 6: Verify Pod Labels Match
```bash
kubectl get pods -n atlas --show-labels
kubectl get svc -n atlas -o wide
# Check: pod labels match service selector? match NetworkPolicy podSelector?
```

---

## FinOps

| Practice | Implementation |
|---|---|
| **Cost tags** | Every resource tagged: `project`, `environment`, `team`, `cost-center`, `created-by`, `managed-by`, `destroy-by` |
| **Right-sizing** | B2s nodes (2 vCPU, 4 GB), Basic ACR, 30 GB OS disk |
| **Ephemeral infra** | `destroy-by: end-of-day` tag — resources destroyed same day |
| **Budget** | Under ₹100 (~$1) per execution |
| **State backend** | Shared `atlastfstate2606` storage — no per-project state storage cost |

---

## DevSecOps

| Practice | Tool | Implementation |
|---|---|---|
| **Pre-commit secrets scanning** | gitleaks | `.pre-commit-config.yaml` — secrets never reach Git |
| **Zero stored credentials** | OIDC/WIF | `ARM_USE_OIDC=true`, `addSpnToEnvironment: true` in every pipeline |
| **Image scanning** | Trivy | Both frontend and backend images scanned for CVEs |
| **SBOM generation** | Trivy (spdx-json) | Software Bill of Materials for each image |
| **Network segmentation** | NetworkPolicy | deny-all baseline + least-privilege allow rules |
| **Namespace isolation** | Kubernetes | Separate namespaces: `atlas`, `ingress-nginx`, `kube-system` |

---

## How to Run

### Prerequisites
- Azure subscription
- Azure DevOps project (Atlas-Platform) with MI-ADO-API service connection (OIDC)
- Variable group: `atlas-10-vars` with:
  - `ARM_SUBSCRIPTION_ID`
  - `ARM_TENANT_ID`
  - `ARM_CLIENT_ID`

### Deploy
1. Push code to ADO repo `atlas-10-k8s-networking` under Atlas-Platform project
2. Run `azure-pipelines.yml` pipeline
3. Pipeline executes 15 stages automatically with progressive verification
4. Watch connectivity tests pass/fail at each stage

### Destroy
1. Run `azure-pipelines-destroy.yml` pipeline
2. Removes all Kubernetes resources, then `terraform destroy` for infrastructure
3. Verify: `az group list --tag project=atlas-10` returns empty

---

## Screenshots Guide

Capture these for portfolio evidence:

1. **Pipeline overview** — 15 stages in Azure DevOps, all green
2. **Test Open stage** — All connectivity tests passing (before NetworkPolicy)
3. **Test All Blocked stage** — All tests failing after deny-all (proves policy works)
4. **Test Frontend→Backend stage** — Only frontend→backend passes (selective allow)
5. **Test Ingress stage** — External access via LoadBalancer IP works
6. **DNS Debug output** — CoreDNS resolution proof (nslookup + resolv.conf)
7. **NetworkPolicy list** — `kubectl get networkpolicy -n atlas` showing all 4 policies
8. **Ingress resource** — `kubectl get ingress -n atlas` showing path routing
9. **Pod labels** — `kubectl get pods -n atlas --show-labels` matching service selectors
10. **Destroy pipeline** — Clean teardown, all stages green

---

## Evidence

**Pipeline — all 15 stages passed (BuildBackend ∥ BuildFrontend ∥ InstallIngress in parallel):**

![Pipeline Stages](docs/pipeline-stages.png)

**Services Running — both pods and ClusterIP services in atlas namespace:**

![Services Running](docs/services-running.png)

**Deny-All Blocked — all traffic blocked after zero-trust baseline applied:**

![Deny All Blocked](docs/deny-all-blocked.png)

**Frontend → Backend — selective allow rule working, backend → frontend still blocked:**

![Frontend to Backend](docs/frontend-to-backend.png)

**Ingress Working — external access via LoadBalancer IP, both / and /api/health responding:**

![Ingress Working](docs/ingress-working.png)

**CoreDNS Resolution — resolv.conf, short name + FQDN nslookup, CoreDNS pod status:**

![CoreDNS Resolution](docs/coredns-resolution.png)

**NetworkPolicies — all 5 policies listed in atlas namespace:**

![Network Policies](docs/network-policies.png)

**Full Connectivity Matrix — T1–T6 pass/fail table, all tests passing:**

![Connectivity Matrix](docs/connectivity-matrix.png)

---

### Errors Encountered

| # | Stage | Error | Root Cause | Fix | Time Lost |
|---|-------|-------|------------|-----|-----------|
| 1 | Infrastructure | `Error: Unsupported argument "aks_node_vm_size"` | P10 Terraform files used variable names (`aks_node_vm_size`, `aks_os_disk_gb`, `kubernetes_version`, `acr_sku`) that don't match the `atlas-infra-base` module's actual interface (`aks_node_size`, `os_disk_size_gb`, `aks_kubernetes_version`). Module also doesn't accept `acr_sku`. | Renamed all variables to match the module: `aks_node_vm_size` → `aks_node_size`, `aks_os_disk_gb` → `os_disk_size_gb`, `kubernetes_version` → `aks_kubernetes_version`. Removed `acr_sku`. Updated `main.tf`, `variables.tf`, and `dev.tfvars`. | ~15 min |
| 2 | Infrastructure | `Error: Unsupported attribute "aks_name"` and `"aks_fqdn"` in outputs.tf | The `atlas-infra-base` module exposes `aks_cluster_name`, not `aks_name`. `aks_fqdn` doesn't exist in the module at all. | Renamed output to `aks_cluster_name`. Removed `aks_fqdn` output entirely. Updated `infra.sh` to use `terraform output -raw aks_cluster_name`. | ~5 min |
| 3 | Infrastructure | `Error building ARM Config: Authenticating using the Azure CLI is only supported as a User` | `infra.sh` was missing `export ARM_OIDC_TOKEN="$idToken"` — Terraform couldn't authenticate as a Service Principal without the OIDC token. P9 had this; P10's script missed it. | Added `export ARM_OIDC_TOKEN="$idToken"` to both `infra.sh` and `destroy.sh`. | ~5 min |
| 4 | Infrastructure | `K8sVersionNotSupported: version 1.31.2 is only available for Long-Term Support (LTS)` | K8s 1.31.2 moved to LTS-only after P9 was executed. The version was no longer available for standard AKS clusters. | Ran `az aks get-versions --location centralindia` to find supported versions. Updated `dev.tfvars` to `aks_kubernetes_version = "1.36.5"`. | ~5 min |
| 5 | BuildFrontend | `cd: /home/runner/work/1/s/atlas-10-k8s-networking/frontend: No such file or directory` | `build-frontend.sh` used `SELF_DIR="${BUILD_SOURCESDIRECTORY}/atlas-10-k8s-networking"` but the BuildFrontend stage does single-repo checkout, so the repo root IS `BUILD_SOURCESDIRECTORY` directly — no subdirectory. | Changed to `SELF_DIR="${BUILD_SOURCESDIRECTORY}"`. Same fix applied to `deploy-services.sh`, `apply-deny-all.sh`, `apply-allow-frontend-backend.sh`, `apply-allow-ingress.sh`, `deploy-ingress-resource.sh`. Only `build-backend.sh` keeps the subdirectory path (multi-repo checkout). | ~10 min |
| 6 | BuildBackend | `pip install: ERROR: No matching distribution found for fastapi==0.115.0` (ReadTimeoutError from pypi.org) | The `atlas-platform-app` Dockerfile runs `pip install` from PyPI directly inside the Docker build — it doesn't use the vendor wheels the script downloaded. P9 solved this by copying its own Dockerfile over the app's. | Created `Dockerfile.backend` in P10 root with vendor-wheels pattern (`--no-index --find-links=/tmp/wheels/`). Added `cp "${SELF_DIR}/Dockerfile.backend" "${APP_DIR}/Dockerfile"` in `build-backend.sh` before docker build. | ~10 min |
| 7 | BuildBackend + BuildFrontend | `trivy: command not found` | Trivy not pre-installed on ADO `ubuntu-latest` agent. Same issue as P9 but both build scripts missed it. | Added `curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh \| sh -s -- -b /usr/local/bin` to both `build-backend.sh` and `build-frontend.sh`. | ~5 min |
| 8 | DeployServices | `deployment "atlas-backend" exceeded its progress deadline` — ImagePullBackOff | Two issues: (1) Build pushed image as `atlas-backend:BUILD_ID` but deployment pulls `atlas-backend:latest` — tag mismatch. (2) Old failed deployment was stuck and K8s saw "nothing changed" so wouldn't retry. | Added `docker tag` + `docker push` for `:latest` tag in both build scripts. Deleted stuck deployments: `kubectl delete deployment --all -n atlas`. | ~15 min |
| 9 | TestAllBlocked | `frontend → backend: Expected BLOCKED, Got OPEN` — deny-all not enforced | The `atlas-infra-base` module didn't have `network_policy` as a variable. AKS was created without any NetworkPolicy enforcement — policies were created but had no effect. | Added `network_policy` variable to `atlas-infra-base` module (`variables.tf` + `aks.tf` network_profile block). Set `network_policy = "calico"` in P10's `main.tf`. Required cluster recreation (destroy + re-apply). | ~30 min |
| 10 | TestOpenConnectivity | `frontend → backend: Expected OPEN, Got BLOCKED` after re-run | Previous pipeline run left `deny-all` NetworkPolicy in the namespace. `kubectl apply` doesn't remove existing resources — the old deny-all was still active. | Added `kubectl delete networkpolicies --all -n atlas` cleanup step in `deploy-services.sh` before deploying workloads. Ensures clean state on each pipeline run. | ~10 min |
| 11 | TestFrontendToBackend | `frontend → backend: Expected OPEN, Got BLOCKED` | DNS egress was still blocked at the partial-access test stage. Frontend→backend allow rule was applied, but the test pod couldn't resolve `backend-svc.atlas` without DNS. DNS allow was scheduled for a later stage. | Moved DNS allow (`04-allow-dns.yaml`) into `apply-allow-frontend-backend.sh` — DNS must be available before any service-name-based connectivity test can work. | ~10 min |
| 12 | TestIngress | `/api/health returned HTTP 504` | Ingress routes `/api` directly to `backend-svc:8000`, but no NetworkPolicy allowed the `ingress-nginx` namespace to reach backend pods. Only frontend→backend and ingress→frontend were allowed. | Created `05-allow-ingress-to-backend.yaml` allowing ingress-nginx namespace → backend on port 8000. Added it to `apply-allow-ingress.sh`. | ~10 min |
| 13 | FullConnectivityTest | All 6 tests showed ❌ FAIL despite correct responses in output | The `kubectl run --rm` command outputs `pod "ft1" deleted` text which polluted the RESULT variable. String comparison `== "SUCCESS"` failed because RESULT contained `{"status":"healthy"}...pod "ft1" deleted\nSUCCESS`. | Changed exact match `== "SUCCESS"` to wildcard match `== *"SUCCESS"*` in `full-connectivity-test.sh`. Same fix for `test-connectivity.sh`: `== *"OPEN"*` and `!= *"OPEN"*`. Truncated output with `${RESULT:0:20}` for clean table display. | ~10 min |
| 14 | DNSDebug | `error: --rm should only be used for attached containers` and TTY errors | `kubectl run` used `-it` flag which requires a TTY. ADO pipeline agents don't have a TTY. `-q` flag alone doesn't attach stdin, which `--rm` requires. | Changed `-it` to `-i` (attach stdin without TTY). Removed `-q`. Added `2>&1 \|\| true` on nslookup commands to capture output and prevent non-zero exit from failing the script. | ~10 min |

**Total debugging time: ~155 minutes (~2.5 hours)**

**Key Takeaway:** The hardest error was #9 — NetworkPolicy not being enforced. The `atlas-infra-base` shared module didn't support `network_policy` as a parameter, so AKS was created without Calico CNI. NetworkPolicies were created and looked correct in `kubectl get`, but had zero effect. This is a silent failure — there's no error, no warning, nothing in logs. The only way to catch it is to test connectivity after applying deny-all, which is exactly what the progressive staged verification pattern does. Without the test-after-every-stage approach, this would have gone unnoticed. This experience reinforced why P10 exists: you must verify each networking layer independently, not just deploy and assume it works.

## Interview Angles

### "Tell me about a time you debugged a networking issue in Kubernetes"
> "In my Atlas-10 project, I built a progressive NetworkPolicy enforcement pipeline. I deploy two microservices, verify full connectivity, then apply deny-all and prove nothing connects. Each allow rule is applied and tested individually. I have a 6-step runbook for 'service not reachable' — from checking service existence and endpoints, through DNS resolution, to NetworkPolicy inspection. I can debug any K8s networking issue in under 5 minutes."

### "How do NetworkPolicies work?"
> "They're additive — multiple policies are OR'd, never AND'd. I start with deny-all blocking both ingress and egress. Then each allow policy opens exactly one hole. The key detail most people miss: when deny-all blocks both directions, you need BOTH an ingress rule on the destination AND an egress rule on the source. My P10 project demonstrates this with a two-rule file for frontend-to-backend communication."

### "Explain CoreDNS resolution in Kubernetes"
> "Every pod gets /etc/resolv.conf pointing to CoreDNS ClusterIP (10.0.0.10). With ndots:5, any name with fewer than 5 dots tries search domains first. So 'backend-svc' auto-expands to 'backend-svc.atlas.svc.cluster.local' before trying the raw name. This is why short service names work within a namespace. My dns-debug script captures the full resolution chain as proof."

### "How do you approach network security in Kubernetes?"
> "Zero-trust by default. I apply deny-all as baseline, then allow exactly what's needed — frontend to backend on port 8000, all pods to DNS on port 53, ingress controller to frontend on port 80. Each rule is verified independently before the next is applied. I use Calico CNI for enforcement because Azure NPM has limitations. Everything runs in a 15-stage pipeline with automated connectivity tests at every stage."

---

## Related Projects

| # | Project | What It Covers | Link |
|---|---|---|---|
| P1 | IaC Foundation | Terraform + Hub-spoke + AKS | [atlas-01-iac-foundation](https://github.com/manoj-2606/atlas-01-iac-foundation) |
| P2 | Container Security | Docker + Trivy + SBOM | [atlas-02-container-security](https://github.com/manoj-2606/atlas-02-container-security) |
| P3 | Helm Deployment | Helm charts + AKS deploy | [atlas-03-helm-deployment](https://github.com/manoj-2606/atlas-03-helm-deployment) |
| P4 | ADO Pipeline | Azure DevOps CI/CD | [atlas-04-ado-pipeline](https://github.com/manoj-2606/atlas-04-ado-pipeline) |
| P5 | GHA + OIDC | GitHub Actions + OIDC | [atlas-05-gha-oidc](https://github.com/manoj-2606/atlas-05-gha-oidc) |
| P6 | Observability | Prometheus + Grafana | [atlas-06-observability](https://github.com/manoj-2606/atlas-06-observability) |
| P7 | GitOps ArgoCD | ArgoCD + GitOps | [atlas-07-gitops-argocd](https://github.com/manoj-2606/atlas-07-gitops-argocd) |
| P8 | Policy Kyverno | Admission control | [atlas-08-policy-kyverno](https://github.com/manoj-2606/atlas-08-policy-kyverno) |
| P9 | Secrets Management | Key Vault + CSI Driver | [atlas-09-secrets-management](https://github.com/manoj-2606/atlas-09-secrets-management) |
| **P10** | **K8s Networking** | **NetworkPolicy + DNS + Ingress** | **This Repo** |
| P11 | Capstone Platform | Everything integrated | [atlas-11-production-platform](https://github.com/manoj-2606/atlas-11-production-platform) |

---

## Key Decisions

| Decision | Chosen | Why |
|---|---|---|
| CNI Plugin | Calico (not Azure NPM) | Only CNI that enforces both ingress AND egress NetworkPolicy on AKS |
| Execution pattern | Raw kubectl apply (not Helm) | Proves understanding of each networking layer individually |
| Policy order | deny-all first | Zero-trust baseline — proves policies are enforced before allowing anything |
| Frontend→Backend | Two-rule file | Demonstrates that deny-all requires BOTH ingress AND egress rules |
| DNS policy | Separate file | Explicitly shows DNS is a network path that must be allowed |
| Ingress controller | NGINX (Helm install) | Industry standard, path-based routing, rewrite-target support |
| Test methodology | Structured modes | 4 test modes (open, blocked, partial, ingress) with clear pass/fail output |

---

## What I Learned

1. **NetworkPolicies are additive** — policies OR, they don't AND. deny-all sets the floor, allows open holes.
2. **Both directions matter** — deny-all with both ingress+egress means you need rules on BOTH source and destination.
3. **DNS is a network path** — deny-all blocks CoreDNS too. Services resolve to nothing without an explicit DNS allow.
4. **ndots:5 is why short names work** — `backend-svc` auto-expands to FQDN via search domains before trying raw.
5. **Calico vs Azure NPM** — Azure NPM doesn't enforce egress in all scenarios. Calico is the production choice.
6. **Progressive verification proves understanding** — testing at each stage shows you know what each layer does, not just that you can deploy a stack.

---

## License

MIT

---

> *Part of the [Atlas Platform Portfolio](https://github.com/manoj-2606) — 11 production-grade Azure DevOps projects built to demonstrate platform engineering skills for Senior DevOps/Platform Engineer roles in Europe.*