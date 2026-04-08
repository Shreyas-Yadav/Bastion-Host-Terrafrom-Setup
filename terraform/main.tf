terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    http = {
      source  = "hashicorp/http"
      version = "~> 3.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# Auto-detect your current public IP for the controller security group
data "http" "my_ip" {
  url = "https://checkip.amazonaws.com"
}

locals {
  my_ip_cidr = "${chomp(data.http.my_ip.response_body)}/32"
}

# Register SSH public key with AWS
resource "aws_key_pair" "assignment11" {
  key_name   = var.key_pair_name
  public_key = file(var.ssh_public_key_path)
}

# AMI: Standard Amazon Linux 2 (for Ansible Controller)
data "aws_ami" "amazon_linux_2" {
  most_recent = true
  owners      = ["137112412989"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }

  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# AMI: Amazon Linux 2023 (Python 3.9+, for private Amazon Linux instances)
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["137112412989"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }

  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# AMI: Ubuntu 22.04 LTS
data "aws_ami" "ubuntu_2204" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }
}

# ── VPC ───────────────────────────────────────────────────────────────────────
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.0"

  name            = "assignment11-vpc"
  cidr            = var.vpc_cidr
  azs             = [var.availability_zone]
  public_subnets  = [var.public_subnet_cidr]
  private_subnets = [var.private_subnet_cidr]

  enable_nat_gateway = true
  single_nat_gateway = true
}

# ── Security Groups ────────────────────────────────────────────────────────────

# Controller SG: SSH from my IP only
module "controller_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "~> 5.0"

  name   = "assignment11-controller-sg"
  vpc_id = module.vpc.vpc_id

  ingress_with_cidr_blocks = [
    {
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = local.my_ip_cidr
    }
  ]
  egress_rules = ["all-all"]
}

# Private instances SG: SSH from controller SG only
module "private_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "~> 5.0"

  name   = "assignment11-private-sg"
  vpc_id = module.vpc.vpc_id

  ingress_with_source_security_group_id = [
    {
      from_port                = 22
      to_port                  = 22
      protocol                 = "tcp"
      source_security_group_id = module.controller_sg.security_group_id
    }
  ]
  egress_rules = ["all-all"]
}

# ── Ansible Controller (public subnet) ────────────────────────────────────────
module "ansible_controller" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "~> 5.0"

  name                        = "assignment11-ansible-controller"
  ami                         = data.aws_ami.amazon_linux_2.id
  instance_type               = var.bastion_instance_type
  subnet_id                   = module.vpc.public_subnets[0]
  vpc_security_group_ids      = [module.controller_sg.security_group_id]
  key_name                    = var.key_pair_name
  associate_public_ip_address = true

  user_data = <<-EOF
    #!/bin/bash
    amazon-linux-extras install ansible2 -y
  EOF

  tags = {
    Name        = "assignment11-ansible-controller"
    Role        = "ansible-controller"
    Environment = "assignment11"
  }

  depends_on = [aws_key_pair.assignment11]
}

module "ubuntu_instances" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "~> 5.0"

  for_each = toset(["ubuntu-1", "ubuntu-2", "ubuntu-3"])

  name                   = "assignment11-${each.key}"
  ami                    = data.aws_ami.ubuntu_2204.id
  instance_type          = var.private_instance_type
  subnet_id              = module.vpc.private_subnets[0]
  vpc_security_group_ids = [module.private_sg.security_group_id]
  key_name               = var.key_pair_name

  tags = {
    Name        = "assignment11-${each.key}"
    OS          = "ubuntu"
    Environment = "assignment11"
  }

  depends_on = [aws_key_pair.assignment11]
}

module "amazon_instances" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "~> 5.0"

  for_each = toset(["amazon-1", "amazon-2", "amazon-3"])

  name                   = "assignment11-${each.key}"
  ami                    = data.aws_ami.amazon_linux_2023.id
  instance_type          = var.private_instance_type
  subnet_id              = module.vpc.private_subnets[0]
  vpc_security_group_ids = [module.private_sg.security_group_id]
  key_name               = var.key_pair_name

  tags = {
    Name        = "assignment11-${each.key}"
    OS          = "amazon"
    Environment = "assignment11"
  }

  depends_on = [aws_key_pair.assignment11]
}
