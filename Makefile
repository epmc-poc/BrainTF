# BrainTF instance deployment — thin wrappers around scripts/deploy.sh and
# scripts/destroy.sh (the same steps deploy-braintf.yml / destroy-braintf.yml run).
#
#   make plan                 # dry run for the CURRENT BRANCH's instance
#   make deploy               # deploy the current branch's instance
#   make destroy              # tear it down (owner-marker checked)
#   make deploy INSTANCE_ID=dev    # explicit instance ID (operator run)
#
# INSTANCE_ID defaults to the ID derived from the current branch via
# .github/scripts/instance-id.sh. See scripts/deploy.sh for all env toggles
# (CONFIG_SOURCE, TARGET_BRANCH, OWNER_FILTER, PLAN_ONLY, AUTO_APPROVE, ...).

export INSTANCE_ID TARGET_BRANCH OWNER_GITHUB OWNER_FILTER CONFIG_SOURCE VCS_PROVIDER STATE_BUCKET STATE_REGION AUTO_APPROVE FORCE ALLOW_PROD_ANY_REF

.PHONY: deploy plan destroy

plan:
	@PLAN_ONLY=1 ./scripts/deploy.sh

deploy:
	@./scripts/deploy.sh

destroy:
	@./scripts/destroy.sh
