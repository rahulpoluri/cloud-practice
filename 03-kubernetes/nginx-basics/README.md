# nginx-basics — hands-on manifests
- `web.yaml` — Deployment (nginx) mounting PVC `db` at the nginx html folder.
- `pvc.yaml` — PersistentVolumeClaim `db`, 1Gi RWO, default StorageClass.
- `sts.yaml` — Postgres StatefulSet `pg` with `volumeClaimTemplates` (PVC per pod).
  Password is a throwaway local value for kind; real setups use a Secret.
- `pg-svc.yaml` — headless Service `pg` (`clusterIP: None`) that gives `pg-0` the DNS name `pg-0.pg`.
- `test_deployment.yaml` — Deployment written from blank (rep) with the volumes/volumeMounts pair. + readinessProbe (httpGet `/`, port 80).
- `test_pvc.yaml` — PVC `data`, ReadWriteOnce, 1Gi (claimed by test_deployment.yaml).
Concepts: see ../README.md (YAML anatomy, Rollouts, Volumes, StatefulSet, Debugging).
