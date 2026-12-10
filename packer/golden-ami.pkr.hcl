packer {
  required_plugins {
    amazon = {
      source  = "github.com/hashicorp/amazon"
      version = ">= 1.3.0"
    }
    ansible = {
      source  = "github.com/hashicorp/ansible"
      version = ">= 1.1.0"
    }
  }
}

variable "region" {
  type    = string
  default = "us-west-2"
}

variable "build_id" {
  description = "Git SHA or run number, so every AMI traces back to a commit."
  type        = string
  default     = "local"
}

source "amazon-ebs" "rhel9" {
  region        = var.region
  instance_type = "m6i.large"
  ssh_username  = "ec2-user"
  ami_name      = "sas-golden-rhel9-${var.build_id}-{{timestamp}}"

  source_ami_filter {
    filters = {
      name                = "RHEL-9*_HVM-*-x86_64-*"
      root-device-type    = "ebs"
      virtualization-type = "hvm"
    }
    owners      = ["309956199498"] # Red Hat
    most_recent = true
  }

  imds_support = "v2.0"

  tags = {
    managed_by = "packer"
    build_id   = var.build_id
    base_os    = "rhel9"
  }
}

build {
  sources = ["source.amazon-ebs.rhel9"]

  provisioner "ansible" {
    playbook_file = "${path.root}/../ansible/playbooks/site.yml"
  }

  provisioner "shell" {
    script           = "${path.root}/../scripts/sas-preflight.sh"
    environment_vars = ["PREFLIGHT_MODE=image"]
  }
}
