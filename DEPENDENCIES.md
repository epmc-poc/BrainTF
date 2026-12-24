# Project Dependencies Map

This document lists all external dependencies used in the project, their locations, current versions, and where to check for updates.

> Last updated: 2026-12-24 (EPMCACMAWS-534)

## CI/CD Pipeline Tools

This table is the source of truth for CI tool versions. A version can be defined in more than one file: when you change it, update every file listed for that tool and this table in the same pull request.

| Tool | Current Version | Defined In | Variable | Check Latest |
|------|-----------------|------------|----------|--------------|
| Terraform | 1.14.8 | `.github/workflows/pipeline.yml`, `.gitlab-ci.yml` | `TERRAFORM_VERSION` | https://releases.hashicorp.com/terraform/ |
| TFLint | v0.62.0 | `.github/workflows/pipeline.yml`, `.github/workflows/pre-commit.yml`, `.gitlab-ci.yml` | `TFLINT_VERSION` | https://github.com/terraform-linters/tflint/releases |
| Checkov | 3.2.524 | `.github/workflows/pipeline.yml`, `.gitlab-ci.yml` | `CHECKOV_VERSION` | https://github.com/bridgecrewio/checkov/releases |
| TFSec | v1.28.14 | `.github/workflows/pipeline.yml`, `.gitlab-ci.yml` | `TFSEC_VERSION` | https://github.com/aquasecurity/tfsec/releases |
| Trivy | 0.70.0 | `.github/workflows/pipeline.yml`, `.gitlab-ci.yml` | `TRIVY_VERSION` | https://github.com/aquasecurity/trivy/releases |
| terraform-docs | v0.24.0 | `.github/workflows/pre-commit.yml` | `TERRAFORM_DOCS_VERSION` | https://github.com/terraform-docs/terraform-docs/releases |

> **Note:** `.github/workflows/pre-commit.yml` does not pin Terraform: it runs the minimum and maximum versions allowed by the modules' `required_version` (found by `clowdhaus/terraform-min-max`).

## TFLint Plugins

| Plugin | File | Current Version | Check Latest |
|--------|------|-----------------|--------------|
| tflint-ruleset-aws | `.tflint.hcl` | 0.47.0 | https://github.com/terraform-linters/tflint-ruleset-aws/releases |
| tflint-ruleset-terraform | `.tflint.hcl` | 0.14.1 | https://github.com/terraform-linters/tflint-ruleset-terraform/releases |

> **Note:** These plugin versions are tested with TFLint v0.62.0. After changing the TFLint version or a plugin version, check that `tflint --init` still installs the plugins and the TFLint jobs run.

## Pre-commit Hooks

| Hook | File | Current Version | Check Latest |
|------|------|-----------------|--------------|
| pre-commit-terraform | `.pre-commit-config.yaml` | v1.109.2 | https://github.com/antonbabenko/pre-commit-terraform/releases |
| pre-commit-hooks | `.pre-commit-config.yaml` | v6.0.0 | https://github.com/pre-commit/pre-commit-hooks/releases |
| gitleaks | `.pre-commit-config.yaml` | v8.30.1 | https://github.com/gitleaks/gitleaks/releases |

## Pre-commit Workflow Tools

`.github/workflows/pre-commit.yml` runs `clowdhaus/terraform-composite-actions/pre-commit@v1.14.0`. The action installs TFLint and terraform-docs with the versions from the CI/CD Pipeline Tools table, and also these tools with its own versions:

| Tool | Version Source | Current Version | Check Latest |
|------|----------------|-----------------|--------------|
| hcledit | action default (`install-hcledit: true` in `pre-commit.yml`, can be set with the `hcledit-version` input) | 0.2.17 | https://github.com/minamijoyo/hcledit/releases |
| ripgrep | hardcoded in the action (changes only with a new action version) | 15.0.0 | https://github.com/BurntSushi/ripgrep/releases |

## Semantic Release (npm)

| Package | File | Pattern | Current Version | Check Latest |
|---------|------|---------|-----------------|--------------|
| semantic-release | `.github/workflows/release.yml` | `npm install` command | 25.0.3 | https://github.com/semantic-release/semantic-release/releases |
| conventional-changelog-conventionalcommits | `.github/workflows/release.yml` | `npm install` command | 9.3.1 | https://github.com/conventional-changelog/conventional-changelog/releases |
| @semantic-release/changelog | `.github/workflows/release.yml` | `npm install` command | 6.0.3 | https://github.com/semantic-release/changelog/releases |
| @semantic-release/git | `.github/workflows/release.yml` | `npm install` command | 10.0.1 | https://github.com/semantic-release/git/releases |

## GitHub Actions

| Action | Files | Current Version | Check Latest |
|--------|-------|-----------------|--------------|
| actions/checkout | `pipeline.yml`, `release.yml` | v6 | https://github.com/actions/checkout/releases |
| actions/cache | `pipeline.yml` | v5 | https://github.com/actions/cache/releases |
| aws-actions/configure-aws-credentials | `pipeline.yml` | v6 | https://github.com/aws-actions/configure-aws-credentials/releases |
| amannn/action-semantic-pull-request | `pipeline.yml` | v6.1.1 | https://github.com/amannn/action-semantic-pull-request/releases |
| cycjimmy/semantic-release-action | `release.yml` | v6 | https://github.com/cycjimmy/semantic-release-action/releases |
| clowdhaus/terraform-composite-actions | `pipeline.yml` | v1.14.0 | https://github.com/clowdhaus/terraform-composite-actions/releases |
| clowdhaus/terraform-min-max | `pipeline.yml` | v3.0.1 | https://github.com/clowdhaus/terraform-min-max/releases |
| actions/stale | `.github/workflows/stale.yml` | v10 | https://github.com/actions/stale/releases |

## Terraform Modules (pinned by commit hash)

| Module | File | Current Hash | Version | Check Latest |
|--------|------|-------------|---------|--------------|
| terraform-aws-kms | `terraform/bootstrap/main.tf` | `407e3db3...` | v4.2.0 | https://github.com/terraform-aws-modules/terraform-aws-kms/releases |
| terraform-aws-s3-bucket | `terraform/bootstrap/main.tf` | `6c5e082b...` | v5.12.0 | https://github.com/terraform-aws-modules/terraform-aws-s3-bucket/releases |
| terraform-aws-ssm-parameter | `terraform/main_module/main.tf` | `c0456aa1...` | v2.1.0 | https://github.com/terraform-aws-modules/terraform-aws-ssm-parameter/releases |
| terraform-aws-lambda (x2) | `terraform/modules/lambdas/main.tf` | `4cfa5b42...` | v8.7.0 | https://github.com/terraform-aws-modules/terraform-aws-lambda/releases |

> **Note:** Terraform modules are pinned by commit hash, not tag. To update: find the latest release tag on GitHub, then get the full commit SHA of that tag.

## Python Packages (production)

| Package | File | Current Version | Check Latest |
|---------|------|-----------------|--------------|
| python-gitlab | `terraform/modules/lambdas/functions/requirements.txt` | 8.6.0 | https://pypi.org/project/python-gitlab/ |
| requests | `terraform/modules/lambdas/functions/requirements.txt` | 2.34.2 | https://pypi.org/project/requests/ |
| openai | `terraform/modules/lambdas/functions/requirements.txt` | 3.31.0 | https://pypi.org/project/openai/ |
| beautifulsoup4 | `terraform/modules/lambdas/functions/requirements.txt` | 4.15.0 | https://pypi.org/project/beautifulsoup4/ |
| PyGithub | `terraform/modules/lambdas/functions/requirements.txt` | 2.10.0 | https://pypi.org/project/PyGithub/ |

## Python Packages (test)

| Package | File | Current Version | Check Latest |
|---------|------|-----------------|--------------|
| boto3 | `terraform/modules/lambdas/functions/test-requirements.txt` | 1.43.114 | https://pypi.org/project/boto3/ |
| pytest | `terraform/modules/lambdas/functions/test-requirements.txt` | 9.1.1 | https://pypi.org/project/pytest/ |
| pytest-cov | `terraform/modules/lambdas/functions/test-requirements.txt` | 7.1.0 | https://pypi.org/project/pytest-cov/ |
| moto[all] | `terraform/modules/lambdas/functions/test-requirements.txt` | 5.2.4 | https://pypi.org/project/moto/ |

> **Note:** test-requirements.txt also includes the same packages as requirements.txt (production). Keep versions in sync.
