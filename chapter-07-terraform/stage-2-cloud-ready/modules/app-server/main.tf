###############################################################################
# Module: app-server
# One Linux server in AWS that runs the fraud API in a container.
#
# Secure by default:
#   - No SSH port. You get a shell through AWS Systems Manager (SSM) instead.
#   - IMDSv2 required (blocks a common credential-theft trick).
#   - Encrypted disk.
#   - HTTP open only to the addresses you list.
###############################################################################

# Newest official Amazon Linux 2023 image, looked up at plan time.
data "aws_ami" "this" {
  most_recent = true
  owners      = var.ami_owners

  filter {
    name   = "name"
    values = [var.ami_name_filter]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}

# ----------------------------------------------------------------------------
# Identity: the server's own badge. It may talk to SSM (for a shell) and
# nothing else. No access keys live on the server.
# ----------------------------------------------------------------------------
data "aws_iam_policy_document" "assume_ec2" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "this" {
  name               = "${var.name}-role"
  assume_role_policy = data.aws_iam_policy_document.assume_ec2.json
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.this.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "this" {
  name = "${var.name}-profile"
  role = aws_iam_role.this.name
}

data "aws_partition" "current" {}

# ----------------------------------------------------------------------------
# Firewall: HTTP in from the addresses you allow; everything out.
# ----------------------------------------------------------------------------
resource "aws_security_group" "this" {
  name        = "${var.name}-sg"
  description = "HTTP to the fraud API from allowed addresses only"
  vpc_id      = var.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  for_each = toset(var.allowed_http_cidrs)

  security_group_id = aws_security_group.this.id
  description       = "HTTP from ${each.value}"
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.this.id
  description       = "Outbound for package installs and image builds"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# ----------------------------------------------------------------------------
# The server.
# ----------------------------------------------------------------------------
resource "aws_instance" "this" {
  #checkov:skip=CKV_AWS_126:Detailed monitoring costs extra; it is a variable and Stage 4 (prod.tfvars) turns it on.
  ami                    = data.aws_ami.this.id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [aws_security_group.this.id]
  iam_instance_profile   = aws_iam_instance_profile.this.name

  # First-boot script: install Docker, fetch the app, run it on port 80.
  user_data = templatefile("${path.module}/templates/user_data.sh.tftpl", {
    repo_url    = var.app_repo_url
    repo_ref    = var.app_repo_ref
    app_dir     = var.app_dir
    app_version = var.app_version
  })
  user_data_replace_on_change = true

  monitoring              = var.detailed_monitoring
  disable_api_termination = var.termination_protection
  ebs_optimized           = true

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_size_gb
    encrypted             = true
    delete_on_termination = true
  }

  tags = {
    Name = var.name
  }

  lifecycle {
    precondition {
      condition     = length(var.allowed_http_cidrs) > 0
      error_message = "allowed_http_cidrs is empty, so nobody could reach the API. Add your IP as \"x.x.x.x/32\" (make ship does this for you)."
    }
  }
}
