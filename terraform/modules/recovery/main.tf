# Patching: baseline, patch group, weekly window. Recovery: daily EBS backups of volumes tagged backup=true.

resource "aws_ssm_patch_baseline" "security" {
  name             = "${var.name}-security"
  operating_system = var.os

  approval_rule {
    approve_after_days = var.patch_approve_after_days
    compliance_level   = "CRITICAL"

    patch_filter {
      key    = "CLASSIFICATION"
      values = ["Security"]
    }
    patch_filter {
      key    = "SEVERITY"
      values = ["Critical", "Important"]
    }
  }

  tags = var.tags
}

resource "aws_ssm_patch_group" "this" {
  baseline_id = aws_ssm_patch_baseline.security.id
  patch_group = var.patch_group
}

resource "aws_ssm_maintenance_window" "patch" {
  name     = "${var.name}-patch"
  schedule = var.patch_schedule
  duration = 3
  cutoff   = 1
  tags     = var.tags
}

resource "aws_ssm_maintenance_window_target" "patch" {
  window_id     = aws_ssm_maintenance_window.patch.id
  resource_type = "INSTANCE"

  targets {
    key    = "tag:patch_group"
    values = [var.patch_group]
  }
}

# SAS is stopped before patching and started after, in the order sas.servers uses.
resource "aws_ssm_document" "sas_stop" {
  name          = "${var.name}-sas-stop"
  document_type = "Command"
  tags          = var.tags

  content = jsonencode({
    schemaVersion = "2.2"
    description   = "Stop SAS servers (metadata last) before patching."
    mainSteps = [{
      action = "aws:runShellScript"
      name   = "stop"
      inputs = { runCommand = ["sudo -u ${var.sas_user} ${var.sas_config_dir}/sas.servers stop"] }
    }]
  })
}

resource "aws_ssm_document" "sas_start" {
  name          = "${var.name}-sas-start"
  document_type = "Command"
  tags          = var.tags

  content = jsonencode({
    schemaVersion = "2.2"
    description   = "Start SAS servers (metadata first, web application server last)."
    mainSteps = [{
      action = "aws:runShellScript"
      name   = "start"
      inputs = { runCommand = ["sudo -u ${var.sas_user} ${var.sas_config_dir}/sas.servers start"] }
    }]
  })
}

resource "aws_ssm_maintenance_window_task" "patch" {
  window_id       = aws_ssm_maintenance_window.patch.id
  task_type       = "RUN_COMMAND"
  task_arn        = "AWS-RunPatchBaselineWithHooks"
  priority        = 1
  max_concurrency = "1" # one host at a time
  max_errors      = "1" # stop after the first failure

  targets {
    key    = "WindowTargetIds"
    values = [aws_ssm_maintenance_window_target.patch.id]
  }

  task_invocation_parameters {
    run_command_parameters {
      parameter {
        name   = "Operation"
        values = ["Install"]
      }
      parameter {
        name   = "PreInstallHookDocName"
        values = [aws_ssm_document.sas_stop.name]
      }
      parameter {
        name   = "PostInstallHookDocName"
        values = [aws_ssm_document.sas_start.name]
      }
      # No automatic reboot. A reboot in the middle of a SAS session is a decision for the owner.
      # Kernel updates arrive by rebuilding the AMI.
      parameter {
        name   = "RebootOption"
        values = ["NoReboot"]
      }
    }
  }
}

resource "aws_backup_vault" "this" {
  name = "${var.name}-vault"
  tags = var.tags
}

resource "aws_backup_plan" "daily" {
  name = "${var.name}-daily"

  rule {
    rule_name         = "daily"
    target_vault_name = aws_backup_vault.this.name
    schedule          = "cron(0 8 * * ? *)"

    lifecycle {
      delete_after = var.backup_retention_days
    }
  }

  tags = var.tags
}

data "aws_iam_policy_document" "backup_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["backup.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "backup" {
  name               = "${var.name}-backup"
  assume_role_policy = data.aws_iam_policy_document.backup_assume.json
  tags               = var.tags
}

resource "aws_iam_role_policy_attachment" "backup" {
  role       = aws_iam_role.backup.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup"
}

resource "aws_backup_selection" "tagged" {
  name         = "${var.name}-tagged"
  plan_id      = aws_backup_plan.daily.id
  iam_role_arn = aws_iam_role.backup.arn

  selection_tag {
    type  = "STRINGEQUALS"
    key   = "backup"
    value = "true"
  }
}
