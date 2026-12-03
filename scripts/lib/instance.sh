#!/usr/bin/env bash
# lib/instance.sh — resolve instance identity. Sourced after common.sh; expects
# REPO_ROOT to point at the repository root.
#
# Produces these globals:
#   INSTANCE_ID    resource-name suffix and state key segment ("" only for prod)
#   STATE_KEY      S3 key of this instance's terraform state
#   TARGET_BRANCH  branch this instance serves ("" only for prod / detached HEAD)
#   DEPLOY_BRANCH  branch the script runs on (used for the prod-main gate)
#   ID_EXPLICIT    "1" when INSTANCE_ID was named explicitly (operator run)
#   OWNER_GITHUB   deployer's GitHub login — OwnerGithub tag only, not ownership
#   OWNER_FILTER   optional lambda author filter (-var owner_filter; "" = off)
#
# Resolution order for the instance ID (same as the pipeline gate):
#   1. $INSTANCE_ID already set in the environment ("prod" selects PROD)
#   2. the current git branch, via .github/scripts/instance-id.sh
#
# The unit of ownership is the branch, not the deployer: the owner marker next
# to the state records TARGET_BRANCH (see lib/owner.sh).

sanitize_instance_id() {
  local raw="$1" id
  id="$(printf '%s' "$raw" | tr '[:upper:]' '[:lower:]' \
        | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//' | cut -c1-14)"
  id="${id%-}"
  [[ "$id" =~ ^[a-z0-9]([a-z0-9-]{0,12}[a-z0-9])?$ ]] || return 1
  printf '%s' "$id"
}

# Is the branch in the CI deploy allowlist? Missing list = nothing is gated.
branch_allowlisted() {
  local cfg="$REPO_ROOT/.github/deploy-branches.txt"
  [[ -f "$cfg" ]] || return 0
  grep -qxF "$1" <(grep -vE '^[[:space:]]*#|^[[:space:]]*$' "$cfg")
}

resolve_instance() {
  # The deployer's login is only the OwnerGithub tag (set by github.actor in CI,
  # `gh api user` locally). The lambda author filter is a separate OWNER_FILTER.
  OWNER_GITHUB="${OWNER_GITHUB:-${GITHUB_ACTOR:-}}"
  if [[ -z "$OWNER_GITHUB" ]] && command -v gh >/dev/null 2>&1; then
    OWNER_GITHUB="$(gh api user --jq .login 2>/dev/null || true)"
  fi
  OWNER_FILTER="${OWNER_FILTER:-}"
  ID_EXPLICIT=0

  local branch
  branch="$(git -C "$REPO_ROOT" rev-parse --abbrev-ref HEAD 2>/dev/null || true)"
  [[ "$branch" == "HEAD" ]] && branch=""   # detached HEAD
  DEPLOY_BRANCH="$branch"

  local mode
  if [[ "${INSTANCE_ID:-}" == "prod" ]]; then
    INSTANCE_ID=""
    TARGET_BRANCH=""
    ID_EXPLICIT=1
    mode="prod"
  elif [[ -n "${INSTANCE_ID:-}" ]]; then
    INSTANCE_ID="$(sanitize_instance_id "$INSTANCE_ID")" \
      || die "invalid INSTANCE_ID (lowercase letters, digits and '-', max 14 chars)"
    # Like a manual dispatch: the ID is overridden, but the instance still
    # serves the ref it is deployed from ($TARGET_BRANCH may override).
    TARGET_BRANCH="${TARGET_BRANCH:-$branch}"
    ID_EXPLICIT=1
    mode="explicit"
  else
    [[ -n "$branch" ]] \
      || die "cannot derive an instance ID: detached HEAD; pass INSTANCE_ID=<id>"
    INSTANCE_ID="$(bash "$REPO_ROOT/.github/scripts/instance-id.sh" "$branch")" \
      || die "cannot derive an instance ID from branch '$branch'; pass INSTANCE_ID=<id>"
    [[ "$INSTANCE_ID" == "prod" ]] \
      && die "on 'main' the derived ID is prod; pass INSTANCE_ID=prod explicitly"
    TARGET_BRANCH="${TARGET_BRANCH:-$branch}"
    mode="branch"
  fi

  # Mirror the CI gate: a branch outside .github/deploy-branches.txt would not
  # auto-deploy on push. Locally the operator decides; warn only.
  if [[ -n "${TARGET_BRANCH:-}" ]] && ! branch_allowlisted "$TARGET_BRANCH"; then
    warn "branch '${TARGET_BRANCH}' is not in .github/deploy-branches.txt — CI would skip it (no auto-deploy on push). Proceeding anyway (operator deploy)."
  fi

  [[ "$INSTANCE_ID" == "prod" ]] && die "instance ID 'prod' is reserved; use INSTANCE_ID=prod"

  if [[ -z "$INSTANCE_ID" ]]; then
    STATE_KEY="main-module/terraform.tfstate"
  else
    STATE_KEY="main-module/${INSTANCE_ID}/terraform.tfstate"
  fi

  case "$mode" in
    prod)     log "Instance: PROD (state: $STATE_KEY)" ;;
    branch)   log "Instance: '${INSTANCE_ID}' — branch '${TARGET_BRANCH}'" ;;
    explicit) log "Instance: '${INSTANCE_ID}' — explicit (branch: ${TARGET_BRANCH:-none})" ;;
  esac
}
