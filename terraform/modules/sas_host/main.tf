locals {
  tags = merge(var.tags, { Name = var.name, managed_by = "terraform" })
}

data "aws_iam_policy_document" "assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

# Session Manager and Patch Manager need this and nothing else. No SSH key, no inbound 22.
resource "aws_iam_role" "host" {
  name               = "${var.name}-ssm"
  assume_role_policy = data.aws_iam_policy_document.assume.json
  tags               = local.tags
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.host.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "host" {
  name = "${var.name}-ssm"
  role = aws_iam_role.host.name
}

resource "aws_launch_template" "host" {
  name_prefix   = "${var.name}-"
  image_id      = var.ami_id
  instance_type = var.instance_type

  iam_instance_profile {
    name = aws_iam_instance_profile.host.name
  }

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required" # IMDSv2 only
  }

  block_device_mappings {
    device_name = "/dev/sda1"
    ebs {
      volume_size = var.root_volume_gb
      volume_type = "gp3"
      encrypted   = true
    }
  }

  tag_specifications {
    resource_type = "instance"
    tags          = local.tags
  }

}

resource "aws_instance" "host" {
  subnet_id              = var.subnet_id
  vpc_security_group_ids = var.security_group_ids

  launch_template {
    id      = aws_launch_template.host.id
    version = aws_launch_template.host.latest_version
  }

  tags = local.tags
}

data "aws_subnet" "this" {
  id = var.subnet_id
}

# /sasdata: permanent data. Backed up (backup=true). Kept apart from the OS so a rebuild keeps it.
resource "aws_ebs_volume" "data" {
  availability_zone = data.aws_subnet.this.availability_zone
  size              = var.data_volume_gb
  type              = "gp3"
  encrypted         = true
  tags              = merge(local.tags, { Name = "${var.name}-sasdata", backup = "true" })
}

# /saswork: SAS scratch space. It is rebuilt every session and is heavy on I/O, so it gets its
# own volume with provisioned throughput and is left out of the backup plan.
resource "aws_ebs_volume" "work" {
  availability_zone = data.aws_subnet.this.availability_zone
  size              = var.work_volume_gb
  type              = "gp3"
  throughput        = var.work_throughput_mibps
  iops              = var.work_iops
  encrypted         = true
  tags              = merge(local.tags, { Name = "${var.name}-saswork", backup = "false" })
}

resource "aws_volume_attachment" "data" {
  device_name = "/dev/sdf"
  volume_id   = aws_ebs_volume.data.id
  instance_id = aws_instance.host.id
}

resource "aws_volume_attachment" "work" {
  device_name = "/dev/sdg"
  volume_id   = aws_ebs_volume.work.id
  instance_id = aws_instance.host.id
}
