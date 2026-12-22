# Kubernetes — the big picture

## Why it exists
Docker = package an app so it runs anywhere — but on **one machine**, started by hand.
Real systems = hundreds of containers on dozens of machines. Someone must answer, all day:
- which machine has room for this container?
- a container crashed → who restarts it?
- a machine died → who moves its containers?
- traffic doubled → who starts more copies?
- new version → who swaps containers one by one, without downtime?
- copies keep moving → how does service A find service B?

Kubernetes (K8s) automates all of that.

## The one idea: desired state + reconciliation
You don't give commands ("start X on machine 3"). You **declare the state you want**
("3 copies of my-app v2, 512 MB each"). Kubernetes loops forever:

> observe what's running → compare with what was asked → fix the difference → repeat

Pod crashed (2 of 3) → starts one. Machine died → reschedules its pods. v2 → v3 → replaces gradually.
Every component either **stores** the desired state or **works to make reality match it**.

**Analogy:** a thermostat — set 21 °C, it keeps checking and correcting. K8s = thermostat for containers.
**Already known:** AWS Auto Scaling Group ("keep 3 EC2 healthy") is the same loop for VMs; K8s generalises it
to containers, networking, config, storage, rollouts.

## How we got here (physical → VM → container)
| Era | How apps ran | Problem it left |
|---|---|---|
| Physical | 1 server, many apps, no boundaries | one greedy app starves the others; 1 app/server = expensive, idle |
| VM | many VMs on one server, each with its **own full OS** | isolated + better use, but every VM carries a whole OS (heavy, slow to boot) |
| Container | apps **share the host OS kernel**, each has own filesystem/CPU/RAM share | light + portable — but now there are *hundreds* of them → need a manager → **K8s** |

Container image = immutable → same image laptop → test → prod; rollback = run the previous image.

## What it gives you (the loop applied to everything)
| Feature | In plain words |
|---|---|
| Self-healing | restart crashed containers, replace them, kill ones failing their health check, no traffic until *ready* |
| Rollouts / rollbacks | change v2 → v3 at a controlled rate; go back if it breaks (canary too) |
| Service discovery + load balancing | stable DNS name/IP in front of changing copies, traffic spread across them |
| Bin packing | you state CPU/RAM per container → it fits them onto nodes |
| Horizontal scaling | more/fewer copies by command or automatically on CPU |
| Secrets + config | passwords/config injected at runtime — no rebuild of the image |
| Storage | mounts disks (local, cloud) into containers |
| Batch | run-to-completion jobs, retried on failure |
| Extensible | add your own resource types without changing K8s itself |

## What it is NOT
- **Not a build/CI tool** — doesn't build images or deploy source code (that's GitHub Actions etc.).
- **Not a database/queue/cache provider** — Postgres, Redis, Kafka can *run on* it, but it doesn't ship them.
- **Not opinionated about logging/monitoring** — you plug in Prometheus, Grafana, etc.
- **Not "orchestration" in the strict sense** — no fixed script "do A, then B, then C". Many **independent control loops**,
  each pushing current state → desired state. No central conductor → more robust (one loop failing doesn't stop the others).

## Why it's everywhere
1. Open-source version of **Borg**, what runs Google internally.
2. **Portable** — same YAML on EKS (AWS), GKE (Google), AKS (Azure), or kind on a laptop.
3. **Ecosystem** — monitoring, CI/CD, service meshes all plug into it → it's the standard.

**Downside:** complex. For a small app it's overkill — one EC2 or ECS/Fargate is simpler. Knowing *when not to* use it shows understanding.

## Local cluster: kind
**kind = Kubernetes IN Docker.** Each "node" (machine) is a Docker container on the laptop, running a real Kubernetes inside.
Flight simulator: real controls, not a real plane — kubectl commands work the same on EKS.

| Tool | Job |
|---|---|
| **kind** | *builds* the cluster (create / delete) — rarely used |
| **kubectl** | *talks to* the cluster (run, list, delete things) — used constantly; same on any cluster |

kind = the builder; kubectl = the remote control. On AWS, EKS replaces kind, kubectl stays.

## Topics
- [Components](components.md) — control plane vs node, who does what, request lifecycle
- [Cheatsheet](cheatsheet.md) — kind + kubectl commands

## Confused me
- *"Why several copies on one machine?"* — (1) Python uses ~1 core per process (GIL) → more processes use more cores,
  (2) one crashes, others serve, (3) rolling update without a gap, (4) different apps share leftover CPU/RAM.
  Catch: same machine dies → all copies die → in prod K8s **spreads** copies across nodes / AZs.
- *"Python only uses one core?"* — for **pure-Python CPU work**, yes: the **GIL** lets one thread run Python bytecode at a time.
  Threads still help for **I/O waits** (GIL released while waiting) and C libs (NumPy) release it.
  Use all cores = **more processes**: `multiprocessing`, gunicorn `-w 4`, or more pods. (Optional no-GIL build since 3.13, not default.)
- *"8 cores = max 8 pods?"* — no. CPU is counted in **millicores** (1 core = 1000m). Pod **request** (e.g. `250m`) = reserved,
  used by the scheduler to place it; **limit** = cap (CPU → throttled, memory → OOMKilled). Node fills up when *requests* sum to
  capacity: 8000m / 250m ≈ 32 pods (minus system pods); hard default cap 110 pods/node. Single-process Python pod requesting
  > 1000m = waste → scale with more pods instead.
- *ECS vs EKS* — **ECS** = AWS's own, simpler container service (AWS-only); **Fargate** = don't manage machines, pay per container;
  **EKS** = real Kubernetes on AWS (portable, more complex, ~$73/month control plane even idle).
- *"Didn't we install kubectl?"* — kubectl was already there (comes with Docker Desktop). kind ≠ kubectl: one builds, one talks.

## Service
- Pods get a **new IP** every time they're replaced → nobody can call a pod by IP.
- **Service** = stable name + IP in front of pods, finds them by **label** (`app=web`), load-balances. Others call `http://web`
  (CoreDNS → Service IP → kube-proxy → a live pod). Analogy: call hotel **reception**, not room 214.
- Types — they **build on each other**: LoadBalancer → NodePort → ClusterIP → pods.
  | Type | What you get | Who can reach it | When |
  |---|---|---|---|
  | **ClusterIP** (default) | stable internal IP + DNS name | only pods inside the cluster | app → DB, service → service |
  | **NodePort** | ClusterIP **+** same port (30000–32767) open on **every node** | anyone reaching a node IP | testing, kind, behind your own LB |
  | **LoadBalancer** | NodePort **+** real cloud LB (NLB on AWS) in front | the internet | expose one app publicly without Ingress |
  | **ExternalName** | only a DNS alias (CNAME) to something **outside** the cluster, no proxying | pods | `db` → `mydb.xyz.rds.amazonaws.com`, app config unchanged |
  | **Headless** (variant, `clusterIP: None`) | **no** Service IP; DNS returns the **individual pod IPs** | pods | StatefulSets / DBs — reach a *specific* pod (`postgres-0` = primary) |
- **Deployment file = what to run + how many** (replicas + pod template with labels). **Service file = how to reach them**
  (`selector` = same label, `port` → `targetPort`). They never reference each other — **the label is the link**.
  `kubectl apply -f deployment.yaml -f service.yaml`

## Ingress — the HTTP front door
- Service (ClusterIP) = **inside** the cluster only, L4 (TCP). Browser can't reach it.
- **Ingress = HTTP router at the cluster edge**: host/path routing to Services (core job) + TLS termination.
  `/api` → fastapi-svc · `/` → frontend-svc · `admin.x.com` → admin-svc. One entry point instead of one LB per Service.
- Two parts: **Ingress object** = the rules (YAML, does nothing alone) · **Ingress controller** = the program that runs them
  (Nginx pods, or the AWS Load Balancer Controller). It watches the API server and updates itself.
- Path: browser → cloud LB → ingress controller (TLS ends, route by host/path) → Service → healthy pod.
- Analogy: Service = a department's phone extension · Ingress = building reception, one front door.
- = the reverse proxy (Nginx) idea, configured the K8s way. Successor: **Gateway API** (same idea, more flexible).

## Jobs — run to completion
- Deployment = keep running forever (exits → restarted). Wrong for one-off work.
- **Job** = run the pod until it exits 0, retry on failure (`backoffLimit`), then stop. **CronJob** = a Job on a schedule.
- Examples: DB migration before a release (Helm `pre-upgrade` hook) · hourly cleanup of uploads stuck in `uploading`.
- Why not `alembic upgrade head` in the container start command: 3 replicas → 3 migrations race (locks, failed ALTER);
  during a rollout old pods still serve while the schema changes under them. Fine on one server, not with replicas.

## Confused me — Ingress vs ALB
- *"Why an LB if the Service already load-balances?"* — Service balances **inside** the cluster; something must get traffic
  **in** from outside. Service = internal switchboard, LB/Ingress = front door.
- *"Is Ingress for TLS + certificates?"* — no, its core is **routing**. TLS is a side job; certs come from helpers
  (cert-manager + Let's Encrypt, or ACM on AWS) — the Ingress just points at them.
- *"Can't the ALB terminate TLS?"* — yes. Who terminates TLS depends on the **controller**:
  - **NLB + Nginx ingress**: NLB passes TCP through, Nginx terminates TLS + routes. Portable, you manage certs/pods.
  - **AWS Load Balancer Controller**: an Ingress object creates an **ALB**; the ALB terminates TLS (ACM cert, free +
    auto-renew) and routes. No Nginx. AWS-only; group Ingresses or you get one ALB each.
- *"Can I run K8s without Ingress since the ALB does both?"* — yes, Ingress is optional:
  1. `Service type: LoadBalancer` per app → one NLB each, no path routing. OK for 1–2 services.
  2. Hand-built ALB (Terraform) → `NodePort` → routing lives **outside** K8s, every new service = Terraform change,
     ALB sees nodes not pods.
  3. Ingress + ALB controller → the ALB still does the work; Ingress = routing described **next to the app** in YAML,
     controller keeps ALB targets in sync as pods come and go.
  Rule: 1–2 services → skip Ingress · many services / deploy from Helm/Git → Ingress.
  Interview line: "On AWS I'd use the ALB controller and let the ALB terminate TLS with ACM."

## How a cluster is set up
- "Master" is now called the **control plane**.
- **Every machine** gets: container runtime (containerd) · **kubelet** (node agent) · kube-proxy.
- Roles with **kubeadm** (the standard tool):
  1. one machine: `kubeadm init` → becomes **control plane** (API server, etcd, scheduler, controller-manager run as pods there).
  2. the others: `kubeadm join <api-server> --token …` → become **workers**, register with the API server.
  3. install a **network plugin (CNI)** — Calico / Flannel — so pods on different machines can talk.
- Control plane is **tainted** by default → app pods don't land on it (reserved for cluster brains).
- Production HA: **3 control-plane nodes** behind a load balancer (etcd needs a majority vote) + as many workers as needed.
- In practice nobody does this by hand:
  - **Managed (EKS / GKE / AKS)** → cloud runs the control plane, you only add workers. What most companies use.
  - **k3s** → lightweight K8s, one command per machine; small / edge setups.
  - **kind** → each "node" is a Docker container on the laptop; learning only.
- Interview line: "Workers run kubelet + runtime + kube-proxy; the control plane runs API server, etcd, scheduler,
  controller-manager. In production I'd use EKS so AWS runs the control plane."

## Is K8s worth it on 2 big servers? (usually no)
- **No real HA with 2**: etcd needs a majority → 3 nodes to survive one failure. With 2, lose the wrong one → cluster
  can't decide anything.
- **Overhead**: run + upgrade control plane, networking, certs — just to place apps on 2 boxes you could place by hand.
- **Little gain**: K8s shines at packing many services onto many machines + auto-replacing failures.
- Better fit: **Docker Compose or systemd + Ansible** deploys, Nginx/HAProxy in front of both (= the tonies setup).
  Want K8s features on small hardware → **k3s**.
- Still worth it if: the team already runs K8s everywhere (same tooling) or you're about to grow to many services/nodes.
- Interview line: "For two servers I'd use Compose plus Ansible behind a load balancer. Kubernetes pays off with many
  services or many nodes, and real HA needs at least 3 control-plane nodes."

## YAML anatomy (Deployment = manager + Pod template)
- Every object: `apiVersion` · `kind` · `metadata` (who am I) · `spec` (desired state). `status` = actual state, K8s fills it.
- Deployment spec answers 4 questions: **how many** (`replicas`) · **which are mine** (`selector.matchLabels`) ·
  **what does each look like** (`template` = a Pod minus apiVersion/kind → metadata + spec AGAIN, Russian dolls).
- `name` = "this one" (unique, plain string) · `labels` = "all of these" (tags many objects share; selector matches them).
- Template labels must match the selector → else API server rejects (otherwise the RS would create pods forever).
- Boilerplate generator: `kubectl create deployment web --image=nginx:1.27 --replicas=3 --dry-run=client -o yaml > f.yaml`
  (works for deployment/service/job/configmap/secret — NOT pvc/statefulset). Delete the empty `{}` lines.
- Check: `--dry-run=client` = only parses YAML · `--dry-run=server` = API server validates fields, saves nothing.
- Look up any field: `kubectl explain deployment.spec.template` / `kubectl explain pvc.spec`.
- Imperative `kubectl create deployment X --image=…` (flags) vs declarative `kubectl apply -f file.yaml` (name/kind inside file).

## Rollouts
- Template change → NEW ReplicaSet scales up, old one scales to 0 (kept for rollback, `revisionHistoryLimit` 10).
- One RS = one pod version; Deployment = the manager that moves between RSes.
- `kubectl rollout history deployment/web` · `kubectl rollout undo deployment/web` (toggles last two; `--to-revision=N`).
- Delete a pod → RS controller sees want 3 / have 2 → NEW pod object (new random name) → scheduler → kubelet → containerd.
- Only a change under `spec.template` makes a new RS. `replicas` change = scale only. The pod-name middle part is the template hash.
- Change the template BACK to an old version → no new RS: same hash → the old RS is scaled up again.

## Volumes, PVC, PV
- Container filesystem dies with the pod; each pod has its own (file written in one pod is not in its siblings).
- **PVC** = request ("1Gi, ReadWriteOnce") · **PV** = actual disk · **StorageClass** decides where (kind: `standard` /
  local-path; EKS: gp3/EBS) and creates the PV automatically (dynamic provisioning).
- `WaitForFirstConsumer` → PVC stays **Pending** until a pod uses it (disk created on the node the scheduler picked).
- Reclaim `Delete` → deleting the PVC deletes the data. Real DBs: `Retain`.
- `ReadWriteOnce` = one node → don't scale such a Deployment past 1 (works on 1-node kind = production trap).
- Pod needs BOTH halves, linked by name:
  ```yaml
  containers: [{name: nginx, image: nginx:1.27,
                volumeMounts: [{name: data, mountPath: /usr/share/nginx/html}]}]   # WHERE
  volumes: [{name: data, persistentVolumeClaim: {claimName: db}}]                  # WHICH disk
  ```
- Only paths under `mountPath` survive. A mount COVERS what the image had there (nginx index.html → 403).
  Never mount over code/config folders; use dedicated data dirs.
- Other volume sources, same slot: `emptyDir` (scratch, dies with pod) · `configMap` · `secret`.
- Managed DB (RDS): no PVC at all — app connects over the network, creds from a Secret (optional `ExternalName` Service).

## StatefulSet
- Deployment pods are identical (one template → one shared claimName, random names).
- StatefulSet = **stable name** (`pg-0`) + **own disk per pod** via `volumeClaimTemplates` (PVC name =
  `<claim>-<pod>` = `pg-pg-0`) + **ordered** start/stop + `serviceName` (headless Service → DNS `pg-0.pg`).
- Stable name is what makes the disk reattach: pod `pg-0` dies → new `pg-0` → same PVC → same data (proved with a row).
- `volumeClaimTemplates` sits at StatefulSet `spec` level (same indent as `template`), NOT inside the pod spec.
- Quirk: a crash-looping STS pod can block the rollout of a fixed template → `kubectl delete pod pg-0`.
- Interview line: "StatefulSet = stable identity + its own disk per pod + ordered startup, for pods that aren't
  interchangeable (DB primary/replica, Kafka). In prod I'd still prefer RDS for Postgres."

## Headless Service
- Problem: pod IPs change on restart → clients need a stable NAME, and for a DB they need a SPECIFIC pod (write to primary).
- Normal Service = one virtual IP, load-balances across pods (any copy will do).
- Headless = same YAML + `clusterIP: None` → no virtual IP, no load balancing; DNS returns each pod's own IP.
- Name format: `<pod>.<service>.<namespace>.svc.cluster.local` → in the same namespace just `pg-0.pg`.
- StatefulSet links to it with `serviceName: pg` (must match the Service's `metadata.name`).
- Missing Service → `nslookup pg-0.pg` = NXDOMAIN; after creating it → resolves to pg-0's IP.
- A bare `pg-0` only resolves inside pg-0 itself (its own hostname); from other pods you need `pg-0.pg`.
- Not a sticky session: sticky = load balancer still picks a pod and remembers; headless = no LB, the client picks by name.
- Real charts ship BOTH: normal Service for clients (`mydb-postgresql`) + headless for identity (`mydb-postgresql-hl`).
- Test a name from inside the cluster: `kubectl exec -it <pod> -- sh` then `getent hosts pg-0.pg`
  (nginx/postgres images have no nslookup), or a throwaway pod:
  `kubectl run dns-test --rm -it --image=busybox:1.36 --restart=Never -- nslookup pg-0.pg`.

## Resources: requests vs limits
- `requests` = guaranteed minimum → used by the SCHEDULER to pick a node (placement). `limits` = ceiling → enforced by the kernel at runtime (protection).
- Why: without limits one leaking pod can fill the node → Linux kills processes at random, innocent pods die = "noisy neighbour".
- Memory = incompressible (can't take it back without losing data) → over limit = container OOMKilled, `Exit Code: 137` (128 + SIGKILL 9), restarts → CrashLoopBackOff.
- CPU = compressible (it's time) → over limit = THROTTLED (fewer CPU time slices, runs slower), never killed.
- Request bigger than any node's free capacity → pod `Pending` forever, Events: `FailedScheduling ... Insufficient memory` from `default-scheduler`. Nothing starts, so nothing restarts.
- limit must be ≥ request, or the API rejects the object.
- Setting the numbers: measure first (`kubectl top`, Grafana, CloudWatch) → request ≈ typical usage, limit ≈ peak + headroom → adjust.
- Find the proof: `kubectl describe pod <pod>` → `Last State: Terminated / Reason: OOMKilled / Exit Code: 137` (STATUS shows OOMKilled only briefly).
  ```yaml
  resources:
    requests: {memory: "50Mi", cpu: "100m"}
    limits:   {memory: "100Mi"}
  ```
- Test image: `polinux/stress` with `args: ["--vm","1","--vm-bytes","150M","--vm-hang","1"]` = eats 150 MB. args = what the APP does; resources = what K8s enforces.
- PVC uses the same shape: `resources.requests.storage: 1Gi` = "at least 1Gi"; limits rarely used there.

## Access modes
- RWO = one NODE read-write (EBS) · RWX = many nodes (EFS/NFS) · ROX = many read-only · RWOP = one POD.
- `[ReadWriteOnce]` is YAML list shorthand for `- ReadWriteOnce`.
- Deployment with replicas 3 + one RWO claim works on single-node kind but breaks in multi-node cloud → StatefulSet.

## Probes
- Crash (process exits) → kubelet restarts it automatically (RESTARTS +1, repeated = CrashLoopBackOff). No probe needed.
- `readinessProbe` = "ready for traffic?" Fail → pod removed from the Service, NOT restarted (READY 0/1, STATUS Running, 0 restarts).
- `livenessProbe` = "alive or frozen?" Fail N times → kubelet kills + restarts the container.
- Sits inside the container, same level as `ports`:
  ```yaml
  readinessProbe:
    httpGet: {path: /, port: 80}
    periodSeconds: 5
  ```
  200–399 = pass.
- Rollout + failing readiness = rollout STALLS: new RS 1 desired / 0 ready, old RS keeps serving → a broken release can't take the app down.
- Readiness keeps probing forever → a recovered pod rejoins traffic automatically. But it only HIDES a stuck pod, never repairs it → that's liveness' job.
- Liveness fail → the CONTAINER restarts (pod name, node, volumes stay; RESTARTS +1). Time to restart = `periodSeconds × failureThreshold` (5 × 3 = 15 s).
- After each restart READY is 0/1 until the first readiness pass (a fresh container starts not-ready).
- CrashLoopBackOff = restart delay grows 10 s, 20 s, 40s … max 5 min.
- ⚠️ Wrong liveness probe (e.g. path that 404s) does NOT stall the rollout if readiness passes → every pod restarts in a loop = self-inflicted outage. Liveness should check "is the process stuck", not dependencies.
  ```yaml
  livenessProbe:
    httpGet: {path: /, port: 80}
    periodSeconds: 5
    failureThreshold: 3
  ```

## Namespaces
- Problem: same name = same object → a 2nd `apply` of `web` OVERWRITES the first (silently).
- Namespace = a folder for names: `default/web` and `dev/web` are two separate objects.
- No `-n` → `default`. `kube-system` = K8s's own parts (leave alone). kind adds `local-path-storage`.
- NAMESPACED: pods, Deployments, ReplicaSets, Services, PVCs, Secrets, ConfigMaps.
- CLUSTER-WIDE: nodes, PVs, StorageClasses, namespaces themselves. (PVC = app's request → namespaced; PV = the disk → cluster-wide.)
- A pod only sees PVCs / Secrets / ConfigMaps in ITS namespace. Services are namespaced too, but reachable from other namespaces by DNS: `api.test.svc.cluster.local`.
- Can't move an object to another namespace → recreate it there (same YAML + `-n`) incl. its PVC/Secrets; PVC data does NOT come along.
- `kubectl delete namespace dev` deletes EVERYTHING inside.
- Tried: `test_deployment.yaml` (mounts PVC `data` from default) applied with `-n dev` → apply succeeds, pod Pending:
  `persistentvolumeclaim "data" not found`. K8s does not check references at apply time.
- Same exercise showed rollout maths: replicas 3, maxSurge 25% → rounds UP = 1, maxUnavailable 25% → rounds DOWN = 0
  → old RS 3 running + new RS 1 Pending = 4 pods; rollout stalls, old version keeps serving.

## Jobs and CronJobs
- A **Deployment** keeps a container running forever: if the process exits, it restarts it (CrashLoopBackOff) and never gives up.
  A one-off script (migration, backup) in a Deployment runs again on every restart.
- A **Job** runs a pod until it **succeeds once**, then stays `Completed`. Pod READY `0/1` is normal for a finished Job.
- `restartPolicy` must be `Never` or `OnFailure` (never `Always`).
  - `Never`: each retry is a **new pod** (new name suffix, RESTARTS 0); old failed pods stay so you can read their logs.
  - `OnFailure`: the container restarts **inside the same pod**.
- `backoffLimit: 3` = 1 try + 3 retries, waits grow between tries, then the Job is `Failed`. `backoffLimit` exists only on Jobs.
- A Job never scales itself. More pods only if you ask: `completions` (how many must succeed) + `parallelism` (how many at once).
  Kubernetes does not split the work; each pod must know its slice (queue, or `completionMode: Indexed`).
- A **CronJob** is a Job on a schedule: CronJob → Job → Pod, each layer with its own `spec`
  (`spec.jobTemplate.spec.template.spec`).
- `schedule` has 5 fields: minute hour day-of-month month day-of-week. `"*/1 * * * *"` = every minute, `"0 2 * * *"` = 02:00 daily.
- Defaults: keeps the last 3 successful and 1 failed Job (`successfulJobsHistoryLimit`, `failedJobsHistoryLimit`); older ones are deleted.
- Deleting the CronJob also deletes the Jobs it created.

## Ingress
- A Service of type ClusterIP is only reachable inside the cluster. An **Ingress** routes outside HTTP traffic to Services
  by host and path (`/` → web, `/api` → api).
- The Ingress object is only **rules**. An **Ingress controller** (installed separately) reads them and does the routing.
  - nginx controller: load balancer → nginx controller pods → app pod directly (the Service only tells it which pods exist).
  - AWS Load Balancer Controller (EKS): reads the Ingress and **creates an ALB** with those rules; the ALB sends traffic straight to pods.
- No controller installed → `apply` succeeds, but ADDRESS stays empty and nothing is routed. No error.
- `ingressClassName` picks which controller owns the Ingress (CLASS `<none>` = not set).
- 503 from the ingress = the backend is missing: Service not created, or no ready pods behind it.

### Who picks the pod? Outside vs inside traffic
```mermaid
flowchart TD
    B["Browser<br/>(outside traffic)"] --> IS["Ingress Service<br/>the pipe: only forwards"]
    IS --> IP["Ingress pod (nginx)<br/>the brain: reads the rules, picks a pod"]
    W["web pod<br/>(inside traffic)"] --> AS["api Service<br/>spreads traffic over pods"]
    AS -. "list of pods" .-> IP
    IP --> P["api pods<br/>(one of them answers)"]
    AS --> P
```
- **Outside**: the ingress **pod** routes and load-balances, straight to pod IPs. Its Service only forwards.
- **Inside** (pod → pod): go through the Service, because pod IPs change and the Service name does not.
- The ingress pod can use pod IPs safely because it watches the Kubernetes API for the current list (EndpointSlices of the Service).
- Default behaviour of ingress-nginx; other controllers can differ.
- See it: `kubectl get endpointslices -l kubernetes.io/service-name=api`

## HPA (Horizontal Pod Autoscaler)
- A Deployment only keeps a count. The **HPA** changes that count (`replicas`) between `minReplicas` and `maxReplicas`; the Deployment still creates/removes the pods.
- Pods needed = current pods × actual % ÷ target %, rounded up. 3 pods at 100%, target 50% → 6.
- The % is **usage ÷ CPU request**. No request → TARGETS `<unknown>` → no scaling.
- Numbers come from **metrics-server** (separate install, in `kube-system`; also powers `kubectl top`). The HPA itself is a built-in object.
- kind only: metrics-server needs `--kubelet-insecure-tls`. Never in production.
- Scale-down waits ~5 min of low load by default (`behavior.scaleDown.stabilizationWindowSeconds`).
- Leave `replicas` out of the Deployment when an HPA owns it, or every deploy resets the count (Helm charts do this with `if not autoscaling.enabled`).
- HPA = more **pods**; Cluster Autoscaler = more **nodes**.
- Tried: `hpa.yaml` (3–8 pods, 50%) + busybox load loop → 3 → 4 → 8 pods, back to 3 after the load stopped.
- `kubectl get hpa -w` · `kubectl describe hpa web` (why it scaled or didn't) · `kubectl autoscale deployment web --cpu=50% --min=3 --max=8`

## PVC Pending?
- StorageClass `volumeBindingMode: WaitForFirstConsumer` (kind's `standard`) → PVC stays Pending until a pod uses it (disk is created on the pod's node). `kubectl describe pvc <name>` → Events.

## Generate YAML instead of typing
- `kubectl create deployment web --image=nginx:1.27 --replicas=3 --dry-run=client -o yaml > web.yaml` → skeleton (no ports, no volumes).

## Logs
- App stdout/stderr → files on the node; kubelet rotates them (default 10 MB × 5 files); `kubectl logs` reads the current one; pod deleted = logs gone.
- `kubectl logs <pod> --tail=20` = last 20 lines.
- Production: ship off the node — Fluent Bit as a DaemonSet (one pod per node) tails `/var/log/containers/` → CloudWatch Logs / Loki. On EKS: CloudWatch Observability add-on, IAM via IRSA.

## Debugging order
1. `kubectl logs <pod>` → what the APP said (e.g. POSTGRES_PASSWORD missing — K8s never checks env var names).
2. `kubectl describe pod <pod>` → what K8s said (Events: scheduling, image pull, volume).
- `kubectl exec -it <pod> -- sh` (not docker: kind pods run under containerd inside the node container).
