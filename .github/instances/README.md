# Branch instance overrides

Temporary Terraform settings for a single per-branch BrainTF instance.

## How it works

- Create `.github/instances/<instance-id>.tfvars`, where `<instance-id>` is what
  `.github/scripts/instance-id.sh <branch>` prints (e.g. `epmcacmaws-504`).
- The deploy workflow (and `scripts/deploy.sh` locally) passes the file to
  `terraform plan` for that instance only, before the `-var` flags, so it can
  never override the instance identity (`instance_id`, `target_branch`).
  Prod never reads these files.
- Without a file the instance gets the shared defaults.

Useful contents: any `terraform/main_module` input — e.g. `owner_filter` to
restrict the comment bot to one author's PRs, or a different `ai_temperature`.

```hcl
# .github/instances/epmcacmaws-504.tfvars
owner_filter   = "some-login"
ai_temperature = 0.2
```

## Before merging

Delete the file — it holds settings meant for the branch instance only. The
pipeline-side per-instance RUN_* stage toggles and the merge guard job are part
of the upstream branch-instance work, not this stack.
