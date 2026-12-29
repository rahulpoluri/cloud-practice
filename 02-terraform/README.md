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

## Pitfalls I hit
- **No rollback.** What succeeded stays done, what failed is only reported
- **Renaming a label** = destroy + create, unrelated jobs. The create failed and my running container was gone. Use a `moved` block
- **`create_before_destroy`** only works if old and new can exist side by side; a fixed name or port clashes
- **tainted** = created but failed, gets replaced. **deposed** = old one set aside until the new one works
- **Typo in `-replace`** shows "No changes" without a warning. Check with `state list`
- `docker_image` is owned by Terraform: `destroy` deletes the image too, unless `keep_locally = true`

## Docs
- [lifecycle](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle) · [plan](https://developer.hashicorp.com/terraform/cli/commands/plan) · [Docker provider](https://registry.terraform.io/providers/kreuzwerker/docker/latest/docs)
