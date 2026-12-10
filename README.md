# sas-fleet-ops

**Live page: https://gerardrecinto.github.io/sas-fleet-ops/**

Server-level automation for Linux hosts on AWS that run SAS: a golden image, host prep, patching, backups and a self-service way to ask for a server. Everything is code, so a build is the same every time and a broken host is rebuilt instead of repaired by hand.

Not affiliated with SAS Institute. No SAS software is in this repo. It automates what sits around a SAS install.

## What it does

| Need | Where |
|---|---|
| Standardize server builds | `ansible/roles/sas_host_prep`: sas user and group, directories, limits, kernel settings |
| Automate image creation | `packer/golden-ami.pkr.hcl`: RHEL 9 base, runs the same Ansible role, then the preflight |
| Automate patching | `terraform/modules/recovery`: SSM patch baseline for security updates, weekly window, one host at a time, stops on the first failure. Pre and post hooks run `sas.servers stop` and `sas.servers start`; no automatic reboot |
| SAS service health | `scripts/sas-health.sh`: checks the server tiers in start order (metadata first, web tier last) and names the first one that is down |
| Repeatability and recoverability | `/sasdata` and `/saswork` on separate volumes, daily AWS Backup of the data volume only (scratch is `backup=false`), `docs/RECOVERY.md`, `scripts/sas-preflight.sh` as the gate before an install |
| Terraform and IaC | `terraform/modules/sas_host` (launch template, IMDSv2, encrypted volumes, SSM role, no SSH), `terraform/live/rd` |
| Cloud governance | Required tags (owner, cost_center, environment, patch_group) enforced by variable validation, so a host without them fails at plan |
| Self-service platform | Add `requests/<name>.json`, or run the `request-server` workflow, which opens the PR. The plan runs on the PR |
| GitHub Actions and CI/CD | `.github/workflows`: fmt, validate, lint, host-prep test, plan, Pages |
| Configuration management, Puppet | The same host state in Ansible and in Puppet (`puppet/modules/sas_host_prep`). `scripts/parity.sh` diffs the two |
| Linux administration | Users, limits, sysctl, packages, FQDN and disk checks |

## Run the tests

Needs Docker.

```bash
scripts/test.sh
```

It builds a Rocky Linux 9 container, applies the Ansible role twice and fails if the second run changes anything, runs the preflight and the SAS health check (passing and failing cases, with real listeners), applies the Puppet module twice, then diffs what the two tools produced.

```bash
cd terraform/live/rd && terraform init -backend=false && terraform validate
```

## Ask for a server

```bash
cat requests/rd-sas-01.json
```

One JSON file per host: owner, cost_center, environment, patch_group, and optionally instance_type and data_volume_gb. A missing or empty governance tag fails validation.

## Verified

- `scripts/test.sh` passes on Apple silicon Docker: the Ansible role converges, the second run reports `changed=0`, the preflight passes and fails when it should, Puppet's second run exits 0, and the Ansible and Puppet host state is identical.
- `terraform validate` passes for both modules and `live/rd`. `packer validate -syntax-only` passes.
- `shellcheck` is clean.

## Not verified

- Nothing was applied to a real AWS account. No instance, patch window, backup or restore has run. The `plan` workflow is skipped until you set `AWS_ROLE_ARN`, `AMI_ID`, `SUBNET_ID` and `SG_IDS`.
- The Packer build was not run, only the syntax check locally. The full `packer validate` runs in CI.
- Package names, limits and kernel values in `defaults/main.yml` are my defaults. Check them against the requirements for the SAS release you install. SAS itself is licensed, so no install was tested.
- The Rocky container stands in for RHEL 9. The kernel settings are written but not applied there.
- The patch hooks call `sas.servers` as documented, but never ran against a live SAS deployment. Health-check ports are inputs; use the ones from your configuration directory.
- The restore steps in `docs/RECOVERY.md` come from the AWS docs and have not been drilled.

MIT license.
