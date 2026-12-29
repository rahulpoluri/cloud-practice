# Terraform basics

Describe the end state in code; Terraform works out the steps and makes the real world match.

## Three things to keep apart
- **Code** (`*.tf`): what I want
- **State** (`terraform.tfstate`): what Terraform thinks exists. Never commit it, it can hold secrets
- **Real world**: what actually exists. A difference between it and the state is **drift**; `plan` refreshes and shows it

## Commands
| Command | What it does |
|---|---|
| `terraform init` | downloads the providers (like `pip install`) |
| `terraform plan` | preview, changes nothing |
| `terraform apply` | plans again, asks, then does it |
| `terraform destroy` | deletes everything in the state |
| `terraform state list` | every address Terraform knows |
| `terraform plan -replace="TYPE.LABEL"` | preview of a forced rebuild of one resource |

`.terraform.lock.hcl` pins exact provider versions: commit it.

## References and order
- `image = docker_image.nginx.image_id` passes the value **and** creates the dependency
- Order in the file does not matter. No link = created in parallel. A loop = `Cycle` error
- `depends_on` only when there is nothing to reference

## Reading a plan
- `+` create, `-` destroy, `~` change in place, `-/+` replace (destroy first), `+/-` replace (create first)
- Look at the destroy number and `forces replacement` before typing yes

## Variables, locals, outputs
| Piece | File | Job |
|---|---|---|
| `variable` | `variables.tf` | declares an input: type, description, optional default. Use: `var.NAME` |
| values | `terraform.tfvars` | plain `name = value`, loaded automatically; no expressions allowed |
| `locals` | `locals.tf` | calculated inside, cannot be set from outside. Use: `local.NAME` |
| `output` | `outputs.tf` | result shown after apply; `terraform output NAME` reads it from the state |

- **Same code for test and production:** `terraform apply -var-file=prod.tfvars`
- **Which value wins:** default < `TF_VAR_name` < `terraform.tfvars` < `-var` / `-var-file`
- Value inside text: `"web-${var.external_port}"`. Conditional: `condition ? if_true : if_false`
- `terraform console` tests expressions without changing anything
- `sensitive = true` hides a value on screen, **not** in the state file

## Many copies, and reading what exists
| Use | When | How a copy is tracked |
|---|---|---|
| `count = 2` | identical copies | by number: `web[0]`, `web[1]` (`count.index`) |
| `for_each = { shop = 9000 }` | each copy has its own identity or settings | by key: `site["shop"]` (`each.key`, `each.value`) |
| `data "TYPE" "NAME"` | read something Terraform does not own | read on every plan, never destroyed |

- With `count` over a list, removing the first item renumbers the rest: healthy copies get replaced. `for_each` removes only that key
- `count` and `for_each` cannot be in the same block; `count.index` works only inside its own block
- Registry page of a data source: **Required** = what I give, **Read-Only** = what I get back. An `output` prints one of them
- `terraform plan -destroy` previews a destroy; `terraform state show ADDRESS` lists every field

## Import and drift
**Drift** = someone changed the real world by hand. `plan` refreshes everything in the state, so it only sees what Terraform already manages.

| What happened by hand | `plan` shows | What to do |
|---|---|---|
| changed (`docker rename site-admin admin-new`) | replace or change | mistake: undo by hand or `apply`. Meant to stay: change the code |
| deleted (`docker rm -f site-blog`) | 1 to add | `apply` brings it back, or remove it from the code |
| created, unknown to Terraform | nothing. If the code wants the same name: 1 to add, then `apply` fails with a name conflict | import it, or remove it |

**Import** = put an existing thing into the state, without recreating it:
```hcl
import {
  to = docker_container.legacy   # copy of a for_each: docker_container.site["shop"]
  id = "FULL_CONTAINER_ID"
}
```
1. `docker inspect --format '{{.Id}}' legacy` gives the full ID
2. Write the `import` block **and** a matching `resource` block
3. `plan`: look for `forces replacement` before applying. Goal: 1 to import, 0 to destroy
4. `apply`, then `plan` again until "No changes". The `import` block can then be deleted

- `lifecycle { ignore_changes = [image, env, ports] }` stops a replace caused by fields the provider reads back differently. Danger: real drift in those fields is hidden too
- After import it is fully managed: removing the resource block destroys it
- `terraform state rm ADDRESS` = the opposite of import: Terraform forgets it, the real thing keeps running. Remove the resource block too, or the next plan creates it again. Use: another team or project takes it over

## Remote state, locking, workspaces
**Why not on a laptop:** a colleague without the state file plans to create everything again. **Why not in Git:** secrets in plain text, no locking, always a pull/push behind.

**Backend** = where the state is kept. Common: S3 bucket, Postgres, HCP Terraform (HashiCorp's hosted service: stores and locks the state, can run plan/apply for the team). It must exist before Terraform can use it.
```hcl
terraform {
  backend "pg" {}   # empty: the address holds a password, keep it out of Git
}
```
```bash
docker run -d --name tfstate-db -e POSTGRES_PASSWORD=learn -p 5433:5432 postgres:16-alpine
export PG_CONN_STR="postgres://postgres:learn@localhost:5433/postgres?sslmode=disable"   # needed in every new terminal
terraform init -migrate-state
docker exec -it tfstate-db psql -U postgres -c "select id, name from terraform_remote_state.states;"
```
- Backend changed = run `init` again. `-migrate-state` copies the state over; `-reconfigure` switches without copying it
- The secrets are still in the remote state: encrypt it and limit who can read it
- **Locking:** one run at a time. A second one gets `Error acquiring the state lock`. Not the same as `.terraform.lock.hcl` (provider versions)

**Workspace** = a second, separate state for the same code. It starts empty, so `plan` wants to create everything.

| Command | What it does |
|---|---|
| `terraform workspace new dev` | creates it and switches to it |
| `terraform workspace show` / `list` | current one / all |
| `terraform workspace select default` | switches |
| `terraform workspace delete dev` | deletes it (switch away first) |

- Good for short-lived copies. For test / staging / production: one folder per environment, each with its own backend and values, because it is easy to apply in the wrong workspace
- Shared (module): resources, `variables.tf`, `locals.tf`, `outputs.tf`. Per environment: `backend.tf`, `terraform.tfvars`, `import.tf`, the lock file, a small `main.tf` that calls the module

## Pitfalls I hit
- **No rollback.** What succeeded stays done, what failed is only reported
- **Renaming a label** = destroy + create, unrelated jobs. The create failed and my running container was gone. Use a `moved` block
- **`create_before_destroy`** only works if old and new can exist side by side; a fixed name or port clashes
- **tainted** = created but failed, gets replaced. **deposed** = old one set aside until the new one works
- **Typo in `-replace`** shows "No changes" without a warning. Check with `state list`
- **Changed a default and nothing happened?** A `.tfvars` file is overriding it
- **`A reference to a resource type must be followed by...`**: a text value without quotes, e.g. `image = nginx`
- **`Argument or block definition required`** in `locals`: the name is missing, every line is `name = value`
- `docker_image` is owned by Terraform: `destroy` deletes the image too, unless `keep_locally = true`

## Docs
- [remote state](https://developer.hashicorp.com/terraform/language/state/remote) · [pg backend](https://developer.hashicorp.com/terraform/language/backend/pg) · [workspaces](https://developer.hashicorp.com/terraform/language/state/workspaces)
- [import](https://developer.hashicorp.com/terraform/language/import) · [state rm](https://developer.hashicorp.com/terraform/cli/commands/state/rm)
- [input variables](https://developer.hashicorp.com/terraform/language/values/variables) · [outputs](https://developer.hashicorp.com/terraform/language/values/outputs) · [locals](https://developer.hashicorp.com/terraform/language/values/locals)
- [lifecycle](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle) · [plan](https://developer.hashicorp.com/terraform/cli/commands/plan) · [Docker provider](https://registry.terraform.io/providers/kreuzwerker/docker/latest/docs)
