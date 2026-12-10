# Recovery runbook

Two failure cases. Both start from the same idea: the OS is disposable, the data volume is not.

The host is rebuilt from the golden AMI. `/sasdata` lives on its own encrypted volume tagged `backup=true`, and AWS Backup takes a daily recovery point of it (35 days by default).

## The instance is broken or compromised

1. Note the instance ID and the volume ID of the `/dev/sdf` data volume.
2. Stop the instance. Detach the data volume.
3. Delete `requests/<name>.json` in a PR, merge, and let Terraform destroy the host. Re-add the file with the newest AMI ID to build a new one. The AMI already has the user, directories, limits and kernel settings.
4. Attach the data volume to the new instance as `/dev/sdf`, mount it at `/sasdata`.
5. Run `scripts/sas-preflight.sh`. It must pass before anyone starts SAS.

## The data volume is lost or corrupted

1. In AWS Backup, open the `<name>-vault` vault and pick the latest good recovery point for the volume.
2. Restore it to a new volume in the same AZ as the host.
3. Detach the bad volume, attach the restored one as `/dev/sdf`, mount it, run the preflight.
4. Add a note to the PR or ticket with the recovery point time. Everything written after that point is gone, and the owner needs to know the gap.

## What this does not cover

- No restore has been run against a real account. The steps follow the AWS Backup and EC2 documentation, so run the first restore as a drill and fix this page with what you find.
- SAS metadata and configuration that live outside `/sasdata` need their own backup plan from whoever owns the SAS deployment.
