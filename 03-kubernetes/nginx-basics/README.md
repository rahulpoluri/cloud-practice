# nginx-basics — hands-on manifests
- `web.yaml` — Deployment (nginx, 4 replicas) written from blank, mounting PVC `data` at `/usr/db/data`. Note: 4 replicas on one ReadWriteOnce PVC only works while all pods sit on the same node.
- `pvc.yaml` — PersistentVolumeClaim `data`, 1Gi RWO, default StorageClass (written from blank). A PVC can grow, never shrink.
- `sts.yaml` — Postgres StatefulSet `pg` with `volumeClaimTemplates` (PVC per pod).
  Password is a throwaway local value for kind; real setups use a Secret.
- `pg-svc.yaml` — headless Service `pg` (`clusterIP: None`) that gives `pg-0` the DNS name `pg-0.pg`.
- `test_deployment.yaml` — Deployment written from blank (rep) with the volumes/volumeMounts pair. + readinessProbe (httpGet `/`, port 80).
- `test_pvc.yaml` — PVC `data`, ReadWriteOnce, 1Gi (claimed by test_deployment.yaml).
- `svc.yaml` — Service `web` (ClusterIP), selector `app: web`, port 80 → targetPort 80.
- `job.yaml` — Job running a short shell script once (`restartPolicy: Never`, `backoffLimit`).
- `cronjob.yaml` — CronJob running every minute (CronJob → Job → Pod).
- `ingress.yaml` — Ingress sending `/` to Service `web` (needs an ingress controller).
Concepts: see ../README.md (YAML anatomy, Rollouts, Volumes, StatefulSet, Debugging).
