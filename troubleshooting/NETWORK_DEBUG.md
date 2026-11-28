# Kubernetes Network Debugging Runbook
## "Service Not Reachable" — 6-Step Methodology

Use this runbook when a pod cannot reach another service inside the cluster.
Run each step IN ORDER. The first failure tells you where to dig deeper.

---

## Step 1: Does the Service Exist?

```bash
kubectl get svc -n atlas
```

✅ GOOD: Service listed with a ClusterIP (e.g., 10.0.x.x)
❌ BAD: Service not found → `kubectl apply -f k8s/backend/service.yaml`

---

## Step 2: Are Endpoints Populated?

```bash
kubectl get endpoints -n atlas
```

✅ GOOD: Endpoint shows pod IPs (e.g., `10.244.0.5:8000`)
❌ BAD: `<none>` or empty → Pod not running OR selector labels don't match service

Check: `kubectl get pods -n atlas --show-labels`
Compare labels with: `kubectl get svc backend-svc -n atlas -o yaml | grep selector -A5`

---

## Step 3: Does DNS Resolve?

```bash
kubectl run dns-test --image=busybox:1.36 --rm -it --restart=Never -n atlas -- \
  nslookup backend-svc.atlas.svc.cluster.local
```

✅ GOOD: Returns ClusterIP address
❌ BAD: `** server can't find` → CoreDNS issue or NetworkPolicy blocking DNS egress

Fix: Apply `04-allow-dns.yaml` and check CoreDNS pods: `kubectl get pods -n kube-system -l k8s-app=kube-dns`

---

## Step 4: Is the Port Reachable?

```bash
kubectl run port-test --image=busybox:1.36 --rm -it --restart=Never -n atlas -- \
  wget -qO- --timeout=3 http://backend-svc.atlas.svc.cluster.local:8000/health
```

✅ GOOD: Returns `{"status":"healthy"}`
❌ BAD: `wget: download timed out` → NetworkPolicy blocking OR app not listening

---

## Step 5: Is NetworkPolicy Blocking?

```bash
kubectl get networkpolicies -n atlas
kubectl describe networkpolicy deny-all -n atlas
```

Check:
- Is there a deny-all policy? (blocks everything by default)
- Is there an allow policy matching your source → destination?
- Are BOTH ingress (on target) AND egress (on source) allowed?

Common mistake: allowing ingress on the backend but forgetting egress on the frontend.

---

## Step 6: Do Labels Match?

```bash
# Pod labels
kubectl get pods -n atlas --show-labels

# Service selector
kubectl get svc backend-svc -n atlas -o jsonpath='{.spec.selector}'

# NetworkPolicy selector
kubectl get networkpolicy allow-frontend-to-backend-ingress -n atlas -o jsonpath='{.spec.podSelector}'
```

✅ GOOD: Pod labels match both service selector AND NetworkPolicy podSelector
❌ BAD: Mismatch → Fix labels in deployment.yaml or NetworkPolicy

---

## Quick Reference — Common Failures

| Symptom | Likely Cause | Fix |
|---------|-------------|-----|
| Connection timeout | NetworkPolicy blocking | Check deny-all + allow rules |
| DNS resolution fails | DNS egress blocked | Apply 04-allow-dns.yaml |
| Endpoints empty | Label mismatch | Compare pod labels vs svc selector |
| 502 Bad Gateway | Backend not ready | Check readiness probe + pod logs |
| Intermittent failures | Pod restarting | Check `kubectl describe pod` events |
