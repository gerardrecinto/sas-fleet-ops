output "vault_name" {
  value = aws_backup_vault.this.name
}

output "patch_baseline_id" {
  value = aws_ssm_patch_baseline.security.id
}
