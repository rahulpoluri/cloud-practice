# Debugging problems

## App frozen, pod still Running 1/1
- **Symptom:** app stops answering after about a minute; pod is `1/1 Running` with 0 restarts
- **Where to look:** no crash, so events show nothing. Request the app from inside the pod, then read the code
- **Cause:** the same lock acquired twice in the only thread, so every later request hangs
- **Fix:** `with lock:` once, in the code. A ConfigMap edit does not restart pods: `kubectl -n NAMESPACE rollout restart deployment NAME`
- **Why it looked healthy:** without probes Kubernetes only knows that the process is alive

| Probe | When it runs | On failure |
|---|---|---|
| startup | only until the app has started | restarts the container |
| readiness | whole life of the pod | takes the pod out of traffic, never restarts |
| liveness | whole life of the pod | restarts the container |

- **Pitfall:** liveness hides a deadlock by restarting, it does not fix it
- **Docs:** [probes](https://kubernetes.io/docs/concepts/configuration/liveness-readiness-startup-probes/)
