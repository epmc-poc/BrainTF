#!/usr/bin/env bash
# deploy.sh — deploy one BrainTF instance (prod or per-branch).
#
# Same steps as the deploy job in .github/workflows/deploy-braintf.yml, runnable
# locally under your own AWS login ('aws login' / exported credentials) or from
# CI. All per-instance values arrive as env vars -var flags; the shared config
# (tfvars + secrets) comes from SSM by default.
#
# Env:
#   INSTANCE_ID=<id>   instance suffix ("prod" for the PROD instance).
#                      Default: derived from the current branch via
#                      .github/scripts/instance-id.sh.
#   TARGET_BRANCH=<b>  branch this instance serves (default: current branch;
#                      "" only for prod / detached HEAD).
#   OWNER_GITHUB=<l>   deployer's GitHub login — OwnerGithub tag only (default:
#                      GITHUB_ACTOR / `gh api user`).
#   OWNER_FILTER=<l>   optional comment-lambda author filter (-var owner_filter;
#                      default "" = answer every PR the branch filter admits).
#   CONFIG_SOURCE=ssm|local   pull tfvars+secrets from SSM (default) or use the
#                             files already in terraform/main_module.
#   VCS_PROVIDER=github|gitlab (default: github — selects the SSM path)
#   STATE_BUCKET / STATE_REGION  state backend (defaults match the workflows)
#   PLAN_ONLY=1        plan only, create nothing
#   AUTO_APPROVE=1     apply the saved plan without a prompt (CI sets this;
#                      locally the script asks before applying)
#   ALLOW_PROD_ANY_REF=1  deploy prod from a branch other than main (the CI
#                      gate only deploys prod from refs/heads/main)
#
# Usage:
#   ./scripts/deploy.sh                     # deploy the current branch's instance
#   ./scripts/deploy.sh INSTANCE_ID=dev     # explicit instance ID (operator run)
#   PLAN_ONLY=1 ./scripts/deploy.sh         # dry run
#
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MAIN_DIR="${REPO_ROOT}/terraform/main_module"
BOOTSTRAP_DIR="${REPO_ROOT}/terraform/bootstrap"
STATE_BUCKET="${STATE_BUCKET:-backend-state-bucket-braintf-eu-central-1}"
STATE_REGION="${STATE_REGION:-eu-central-1}"

# shellcheck source=lib/common.sh
source "${REPO_ROOT}/scripts/lib/common.sh"
# shellcheck source=lib/instance.sh
source "${REPO_ROOT}/scripts/lib/instance.sh"
# shellcheck source=lib/config.sh
source "${REPO_ROOT}/scripts/lib/config.sh"
# shellcheck source=lib/backend.sh
source "${REPO_ROOT}/scripts/lib/backend.sh"
# shellcheck source=lib/owner.sh
source "${REPO_ROOT}/scripts/lib/owner.sh"
# shellcheck source=lib/preflight.sh
source "${REPO_ROOT}/scripts/lib/preflight.sh"

# NAME=value args are also accepted (./scripts/deploy.sh INSTANCE_ID=x)
for arg in "$@"; do
  case "$arg" in
    *=*) export "$arg" ;;
    *) die "unexpected argument '$arg' (use NAME=value)" ;;
  esac
done

resolve_instance

# The CI gate only deploys prod from refs/heads/main; a local apply enforces the
# same (plan stays free on any branch — safe preview of what a merge would do).
if [[ -z "$INSTANCE_ID" && "${PLAN_ONLY:-}" != "1" && "${ALLOW_PROD_ANY_REF:-}" != "1" && "$DEPLOY_BRANCH" != "main" ]]; then
  die "prod deploys only from 'main' (current: '${DEPLOY_BRANCH:-none}'), like the CI gate. For a dry run use PLAN_ONLY=1; to override use ALLOW_PROD_ANY_REF=1."
fi

config_pull

log "Preflight check"
preflight

backend_init

# Claim the instance before the first apply, so a half-built instance is owned
# too (prod never claims; it is the primary singleton owner).
if [[ -n "$INSTANCE_ID" ]]; then
  owner_claim
fi

# -var outranks the tfvars files. Prod keeps its own Environment tag from
# tfvars; a suffixed instance is tagged with its ID.
log "Planning terraform/main_module"
ARGS=()
# Optional temporary settings of a branch instance (e.g. its own stage toggles
# or an owner_filter), see .github/instances/README.md. Listed before the -var
# flags so it can never override the instance identity below.
OVERRIDES="${REPO_ROOT}/.github/instances/${INSTANCE_ID}.tfvars"
if [[ -n "$INSTANCE_ID" && -f "$OVERRIDES" ]]; then
  log "Applying instance overrides from .github/instances/${INSTANCE_ID}.tfvars"
  ARGS+=(-var-file="$OVERRIDES")
fi
ARGS+=(
  -var="instance_id=${INSTANCE_ID}"
  -var="target_branch=${TARGET_BRANCH}"
  -var="owner_github=${OWNER_GITHUB}"
  -var="owner_filter=${OWNER_FILTER}"
)
[[ -n "$INSTANCE_ID" ]] && ARGS+=(-var="environment=${INSTANCE_ID}")

terraform -chdir="$MAIN_DIR" plan -input=false "${ARGS[@]}" -out=tfplan

if [[ "${PLAN_ONLY:-}" == "1" ]]; then
  log "PLAN_ONLY=1 — plan saved at $MAIN_DIR/tfplan, nothing applied."
  exit 0
fi

if [[ "${AUTO_APPROVE:-}" != "1" ]]; then
  read -r -p "Apply this plan to instance '${INSTANCE_ID:-prod}'? [y/N] " answer
  [[ "$answer" =~ ^[Yy]([Ee][Ss])?$ ]] || { log "Aborted — nothing applied."; exit 0; }
fi

log "Applying terraform/main_module"
terraform -chdir="$MAIN_DIR" apply -input=false tfplan

log "Done. Instance '${INSTANCE_ID:-prod}' deployed (state: s3://${STATE_BUCKET}/${STATE_KEY})."
