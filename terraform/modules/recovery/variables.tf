variable "name" {
  type    = string
  default = "sas-fleet"
}

variable "patch_group" {
  description = "Hosts with this Patch Group tag get patched in the window."
  type        = string
}

variable "os" {
  type    = string
  default = "REDHAT_ENTERPRISE_LINUX"
}

variable "patch_approve_after_days" {
  description = "Days after release before a security patch is approved."
  type        = number
  default     = 2
}

variable "patch_schedule" {
  description = "Cron for the patch window. Default is Sundays 03:00 UTC."
  type        = string
  default     = "cron(0 3 ? * SUN *)"
}

variable "backup_retention_days" {
  type    = number
  default = 35
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "sas_config_dir" {
  description = "SAS configuration directory that holds sas.servers, for example /opt/sas/config/Lev1."
  type        = string
  default     = "/opt/sas/config/Lev1"
}

variable "sas_user" {
  type    = string
  default = "sas"
}
