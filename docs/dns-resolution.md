# Atlas-10: CoreDNS Resolution in Kubernetes

## How DNS Works Inside a Pod

Every pod in Kubernetes gets a `/etc/resolv.conf` file injected by the kubelet:

```
nameserver 10.0.0.10
search atlas.svc.cluster.local svc.cluster.local cluster.local
options ndots:5
```

### Key Fields

| Field | Value | Purpose |
|-------|-------|---------|
| `nameserver` | `10.0.0.10` | CoreDNS ClusterIP (kube-system) |
| `search` | `atlas.svc.cluster.local ...` | Domains appended to short names |
| `ndots` | `5` | Names with <5 dots try search domains first |

## Resolution Flow

```
Pod needs "backend-svc"
    ↓
Count dots: 0 (less than ndots=5)
    ↓
Try: backend-svc.atlas.svc.cluster.local → ✅ FOUND (ClusterIP)
    ↓
(Would also try: backend-svc.svc.cluster.local, backend-svc.cluster.local)
```

### Short Name vs FQDN

| Query | What Happens | Speed |
|-------|-------------|-------|
| `backend-svc` | Appends search domains → 1-3 DNS queries | Slower |
| `backend-svc.atlas.svc.cluster.local` | Still appends (no trailing dot, ndots=5) | Same |
| `backend-svc.atlas.svc.cluster.local.` | Absolute (trailing dot) → 1 query | Fastest |

### ndots:5 Explained

`ndots:5` means: if the name has fewer than 5 dots, treat it as relative and append search domains before trying it as absolute.

- `backend-svc` → 0 dots → relative → search domains first
- `backend-svc.atlas` → 1 dot → relative → search domains first
- `backend-svc.atlas.svc.cluster.local` → 4 dots → relative → search domains first
- `www.some.external.domain.com` → 4 dots → relative → search domains first
- `www.some.external.long.domain.com` → 5 dots → absolute → try directly first

This is why external DNS resolution is slower inside pods — Kubernetes tries 3 search domain combinations before the actual lookup.

## Debugging Commands

```bash
# Check resolv.conf
kubectl exec -n atlas <pod> -- cat /etc/resolv.conf

# Short name lookup
kubectl run dns-test --image=busybox:1.36 --rm -it --restart=Never -n atlas -- \
  nslookup backend-svc

# FQDN lookup
kubectl run dns-test --image=busybox:1.36 --rm -it --restart=Never -n atlas -- \
  nslookup backend-svc.atlas.svc.cluster.local

# Check CoreDNS pods
kubectl get pods -n kube-system -l k8s-app=kube-dns

# CoreDNS logs
kubectl logs -n kube-system -l k8s-app=kube-dns --tail=50
```

## Common DNS Issues

| Problem | Cause | Fix |
|---------|-------|-----|
| `can't resolve` after deny-all | DNS egress blocked | Apply 04-allow-dns.yaml |
| Slow resolution | ndots:5 + external names | Use FQDN with trailing dot |
| `NXDOMAIN` | Wrong namespace in name | Use `svc.namespace.svc.cluster.local` |
| CoreDNS CrashLoop | Resource limits | Check `kubectl describe pod` in kube-system |
