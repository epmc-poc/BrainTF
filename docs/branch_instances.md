# Per-Branch BrainTF Instances

A **branch instance** is a long-lived copy of BrainTF that a branch deploys to
the shared AWS account to test the AI handler and the bot on its own resources,
without touching the PROD instance or any other branch's.

Every instance is namespaced by an **instance ID** (`var.instance_id`), derived
from the branch name by `.github/scripts/instance-id.sh` (a Jira ticket key if
present, otherwise a slug + hash, lowercase `[a-z0-9-]`, max 14 chars). All
instance-scoped resources get the `-<instance_id>` suffix; the PROD instance
keeps the un-suffixed names and owns the account singletons (OIDC provider,
shared role, repo-level CI variables), which branch instances reuse.

| Resource | PROD (`instance_id=""`) | Branch `feature/EPMCACMAWS-504-x` (`instance_id=epmcacmaws-504`) |
|---|---|---|
| Artifacts bucket | `ai-handler-artifacts-bucket-braintf-eu-central-1` | `...-braintf-eu-central-1-epmcacmaws-504` |
| DynamoDB table | `ai-chat-history-braintf-eu-central-1` | `...-braintf-eu-central-1-epmcacmaws-504` |
| Comment lambda | `AI_Handler_Comment_braintf` | `AI_Handler_Comment_braintf-epmcacmaws-504` |
| SSM prefix | `/braintf/...` | `/braintf/epmcacmaws-504/...` |
| State key | `main-module/terraform.tfstate` | `main-module/epmcacmaws-504/terraform.tfstate` |
| OIDC provider / role | created & owned by PROD | reused (not recreated) |

The comment bot on a branch instance only answers pull requests **from its own
branch** (`TARGET_BRANCH`). The instance also registers that branch as an SSM
parameter under `/<repo>/_instances/` — the PROD bot consults this registry and
leaves those branches' PRs to their instances, so there is no duplicate answer.
The unit of ownership is the branch: the deploy writes an owner marker
(`s3://<state bucket>/main-module/<id>/owner`) naming the branch, and a deploy
or destroy from any other branch that maps to the same ID is refused until the
instance is destroyed.

## Safe test: deploy a branch instance without touching PROD

Deploying a suffixed branch instance is **non-destructive to PROD**: it uses a
different state key and different resource names, and it only *reads* the shared
OIDC provider that PROD created. The two operations that WOULD affect PROD —
applying this model to PROD's own state (`instance_id=""`) and migrating the
shared OIDC provider/role out of PROD — are never part of a branch deploy.

Prerequisite: an AWS session with write access to the account (e.g. `aws login`
or exported credentials) — the same identity you would use for any terraform
apply. Config (tfvars + secrets) is pulled from SSM exactly like the deploy
workflow does; set `CONFIG_SOURCE=local` to use local tfvars files instead.

1. Check out the branch and verify the plan touches only `-<id>` resources and
   nothing of PROD's:

   ```bash
   git checkout feature/<your-branch>
   make plan
   ```

   The plan must show only creations of `...-<instance-id>` resources. If any
   un-suffixed PROD resource (e.g. `...-braintf-eu-central-1` with no suffix, the
   shared OIDC provider, or `/braintf/vcs_token`) appears as change/replace/destroy,
   stop — the ID is wrong or you are pointed at PROD's state key.

2. Apply once the plan is clean:

   ```bash
   make deploy
   ```

3. Tear it down when done (PROD and shared singletons are left intact):

   ```bash
   make destroy
   ```

`INSTANCE_ID` defaults to the ID derived from the current branch; an explicit
`INSTANCE_ID=<id>` is an operator run (like a manual workflow dispatch): the
instance still serves the current branch (`TARGET_BRANCH`), and destroy skips
the owner-marker check. Prod deploys only from `main` (like the CI gate —
`PLAN_ONLY=1` stays allowed on any branch; `ALLOW_PROD_ANY_REF=1` overrides).

## Optional instance overrides

`.github/instances/<instance_id>.tfvars` is applied at plan time (before the
`-var` flags, so it can never override the instance identity) — e.g. temporary
settings of a branch instance. The file must be deleted before the branch
merges to `main`; a pipeline guard job fails otherwise.

## What is shared and not isolated

- **OIDC provider and role** — one shared set per account; a branch instance
  reuses them (fine for testing; it does not create or delete them).
- **Repo-level CI variables** (`ARTIFACTS_BUCKET`, `OIDC_ROLE_ARN`, ...) — owned by
  PROD. The comment bot (webhook) path is isolated; the automatic
  "AI on Terraform errors" path driven by the CI pipeline uploads logs to PROD's
  artifacts bucket, so that specific path is not isolated per branch instance.
- **KMS key** — shared, un-suffixed (does not break isolation of data).
