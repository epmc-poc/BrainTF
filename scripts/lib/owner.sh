#!/usr/bin/env bash
# lib/owner.sh — instance ownership marker next to the state object.
# Sourced after common.sh; expects STATE_BUCKET, STATE_KEY, TARGET_BRANCH,
# INSTANCE_ID, ID_EXPLICIT.
#
# Two branches can derive the same instance ID (same ticket key). A marker
# object next to the state records the branch an instance belongs to, so a
# deploy or destroy from any other branch refuses instead of clobbering it.

_owner_key() { printf '%s' "${STATE_KEY%/*}/owner"; }

# Prints the marker content, or nothing when absent. Any failure other than
# "not found" (e.g. AccessDenied) is an error, not "no owner".
owner_read() {
  local out
  if out="$(aws s3 cp "s3://${STATE_BUCKET}/$(_owner_key)" - 2>&1)"; then
    printf '%s' "$out"
    return 0
  fi
  if grep -qE "Not Found|NoSuchKey|404" <<<"$out"; then
    return 0
  fi
  printf '%s\n' "$out" >&2
  return 1
}

# The unit of ownership is the served branch, exactly like the pipeline claim.
owner_expected() { printf '%s' "${TARGET_BRANCH}"; }

owner_claim() {
  local owner expected
  owner="$(owner_read)" || die "cannot read the ownership marker"
  expected="$(owner_expected)"
  [[ -n "$expected" ]] || { warn "no target branch — instance '${INSTANCE_ID}' left unclaimed"; return 0; }
  if [[ -n "$owner" && "$owner" != "$expected" ]]; then
    die "instance '${INSTANCE_ID}' belongs to branch '${owner}', not '${expected}'. Destroy it first, or rename this branch so it derives a different ID."
  fi
  if [[ -z "$owner" ]]; then
    printf '%s' "$expected" | aws s3 cp - "s3://${STATE_BUCKET}/$(_owner_key)" --content-type text/plain \
      || die "cannot write the ownership marker"
    log "Instance '${INSTANCE_ID}' claimed for branch '${expected}'"
  fi
}

# Same rule as the destroy pipeline: an explicit instance ID is an operator
# naming the instance — proceed without a check. A branch-derived run must match
# the marker; a missing marker still proceeds (manual run path).
owner_check_destroy() {
  if [[ "${ID_EXPLICIT:-}" == "1" ]]; then
    log "explicit INSTANCE_ID — operator destroy, owner check skipped"
    return 0
  fi
  local owner expected
  owner="$(owner_read)" || die "cannot read the ownership marker"
  expected="$(owner_expected)"
  if [[ -n "$owner" && "$owner" != "$expected" && "${FORCE:-}" != "1" ]]; then
    die "instance '${INSTANCE_ID}' belongs to branch '${owner}', not '${expected}'. Destroy with INSTANCE_ID=${INSTANCE_ID} (operator) or FORCE=1."
  fi
}

owner_release() {
  aws s3 rm "s3://${STATE_BUCKET}/$(_owner_key)" >/dev/null 2>&1 || true
}
