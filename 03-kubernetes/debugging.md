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

## Service unreachable, pods all Running 1/1
- **Symptom:** a client gets `connection refused` from the Service, but the app pods are `Running` and ready
- **Where to look:** `kubectl -n NAMESPACE describe svc NAME` -> **Endpoints** is empty
- **Cause:** the Service selector (`app: payments`) does not match the pod labels (`app: payments-api`), so the Service has no pods to send to
- **Confirm:** `kubectl -n NAMESPACE get pods --show-labels` and compare with the selector
- **Fix:** change the Service selector and apply. A Deployment's own selector is immutable, so changing that side means recreating it
- **Why it looked healthy:** readiness checks the pod directly, not through the Service
- **Prevent:** call the app once through the Service after every deploy
- **Good to know:** `pod-template-hash` is added by the Deployment to keep old and new ReplicaSets apart
- **Docs:** [debug Services](https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/)
