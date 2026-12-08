# nginx-basics — hands-on manifests
- `web.yaml` — Deployment (nginx) mounting PVC `db` at the nginx html folder.
- `pvc.yaml` — PersistentVolumeClaim `db`, 1Gi RWO, default StorageClass.
- `sts.yaml` — Postgres StatefulSet `pg` with `volumeClaimTemplates` (PVC per pod).
  Password is a throwaway local value for kind; real setups use a Secret.
Concepts: see ../README.md (YAML anatomy, Rollouts, Volumes, StatefulSet, Debugging).
