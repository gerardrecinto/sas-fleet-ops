# Self-service: every JSON file in requests/ becomes one host. Add a file, open a PR, read the plan, merge.

terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.region
}

variable "region" {
  type    = string
  default = "us-west-2"
}

variable "ami_id" {
  description = "Latest golden AMI from the packer build."
  type        = string
}

variable "subnet_id" {
  type = string
}

variable "security_group_ids" {
  type = list(string)
}

locals {
  requests = {
    for f in fileset("${path.module}/../../../requests", "*.json") :
    trimsuffix(f, ".json") => jsondecode(file("${path.module}/../../../requests/${f}"))
  }
  patch_groups = toset([for r in local.requests : r.patch_group])
}

module "host" {
  source   = "../../modules/sas_host"
  for_each = local.requests

  name               = each.key
  ami_id             = var.ami_id
  instance_type      = lookup(each.value, "instance_type", "m6i.2xlarge")
  data_volume_gb     = lookup(each.value, "data_volume_gb", 500)
  subnet_id          = var.subnet_id
  security_group_ids = var.security_group_ids

  tags = {
    owner       = each.value.owner
    cost_center = each.value.cost_center
    environment = each.value.environment
    patch_group = each.value.patch_group
  }
}

module "recovery" {
  source   = "../../modules/recovery"
  for_each = local.patch_groups

  name        = "sas-${each.key}"
  patch_group = each.key
}
