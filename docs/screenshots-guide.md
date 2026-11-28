# Atlas-10: Screenshots Guide

Capture these screenshots during pipeline execution for the README evidence section.

| # | Filename | What to Capture | Where in Pipeline |
|---|----------|-----------------|-------------------|
| 1 | `pipeline-stages.png` | ADO pipeline showing all 15+ stages (progressive verification flow) | Pipeline run overview |
| 2 | `services-running.png` | `kubectl get svc,pods -n atlas -o wide` showing both services | After DeployServices stage |
| 3 | `deny-all-blocked.png` | Connectivity test output: all traffic blocked after deny-all | TestAllBlocked stage logs |
| 4 | `frontend-to-backend.png` | Test showing frontend→backend succeeds | TestFrontendToBackend stage logs |
| 5 | `backend-to-frontend-blocked.png` | Test showing backend→frontend still fails | TestFrontendToBackend stage logs |
| 6 | `ingress-working.png` | Browser or curl showing app via Ingress external IP | TestIngress stage logs |
| 7 | `coredns-resolution.png` | `nslookup backend-svc.atlas.svc.cluster.local` output | DNSDebug stage logs |
| 8 | `network-policies.png` | `kubectl get networkpolicies -n atlas` listing all 5 policies | FullConnectivityTest stage logs |
| 9 | `connectivity-matrix.png` | Final pass/fail matrix table (all 6 tests) | FullConnectivityTest stage logs |

## Tips
- Use ADO pipeline logs (click stage → job → step)
- For browser screenshots, use the Ingress external IP
- Save all files in `docs/evidence/` folder
