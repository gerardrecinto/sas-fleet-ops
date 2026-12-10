variable "name" {
  description = "Host name, used for the Name tag and resource names."
  type        = string
}

variable "ami_id" {
  description = "Golden AMI built by packer/golden-ami.pkr.hcl."
  type        = string
}

variable "instance_type" {
  type    = string
  default = "m6i.2xlarge"
}

variable "subnet_id" {
  type = string
}

variable "security_group_ids" {
  type = list(string)
}

variable "root_volume_gb" {
  type    = number
  default = 100
}

variable "data_volume_gb" {
  description = "Volume for /sasdata. Tagged backup=true so the recovery module picks it up."
  type        = number
  default     = 500
}

variable "work_volume_gb" {
  description = "Volume for /saswork (scratch). Not backed up."
  type        = number
  default     = 200
}

variable "work_throughput_mibps" {
  description = "gp3 throughput for /saswork. Raise it if SAS jobs wait on disk."
  type        = number
  default     = 500
}

variable "work_iops" {
  type    = number
  default = 6000
}

variable "tags" {
  description = "Governance tags. owner, cost_center, environment and patch_group are required."
  type        = map(string)

  validation {
    condition = alltrue([
      for k in ["owner", "cost_center", "environment", "patch_group"] :
      contains(keys(var.tags), k) && length(var.tags[k]) > 0
    ])
    error_message = "tags must include non-empty owner, cost_center, environment and patch_group."
  }

  validation {
    condition     = contains(["dev", "test", "prod"], lookup(var.tags, "environment", ""))
    error_message = "environment must be dev, test or prod."
  }
}
