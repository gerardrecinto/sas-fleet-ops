output "instance_id" {
  value = aws_instance.host.id
}

output "patch_group" {
  value = var.tags["patch_group"]
}
