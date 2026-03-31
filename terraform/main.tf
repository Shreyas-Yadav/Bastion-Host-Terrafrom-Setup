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

# Auto-detect your current public IP for the bastion security group
data "http" "my_ip" {
  url = "https://checkip.amazonaws.com"
}

locals {
  my_ip_cidr = "${chomp(data.http.my_ip.response_body)}/32"
}

# Register your SSH public key with AWS
resource "aws_key_pair" "assignment8" {
  key_name   = var.key_pair_name
  public_key = file(var.ssh_public_key_path)
}

# Find the AMI that Packer built (run packer build first!)
data "aws_ami" "packer_ami" {
  most_recent = true
  owners      = ["self"]

  filter {
    name   = "name"
    values = ["amazon-linux-docker-*"]
  }

  filter {
    name   = "tag:Environment"
    values = ["assignment8"]
  }
}

module "vpc" {
  source = "./modules/vpc"

  vpc_cidr            = var.vpc_cidr
  public_subnet_cidr  = var.public_subnet_cidr
  private_subnet_cidr = var.private_subnet_cidr
  availability_zone   = var.availability_zone
}

module "bastion" {
  source = "./modules/bastion"

  vpc_id           = module.vpc.vpc_id
  public_subnet_id = module.vpc.public_subnet_id
  my_ip            = local.my_ip_cidr
  key_pair_name    = var.key_pair_name
  instance_type    = var.bastion_instance_type

  depends_on = [aws_key_pair.assignment8]
}

module "private_instances" {
  source = "./modules/private_instances"

  vpc_id                       = module.vpc.vpc_id
  private_subnet_id            = module.vpc.private_subnet_id
  ami_id                       = data.aws_ami.packer_ami.id
  instance_count               = var.private_instance_count
  instance_type                = var.private_instance_type
  key_pair_name                = var.key_pair_name
  bastion_security_group_id    = module.bastion.bastion_security_group_id
  monitoring_security_group_id = aws_security_group.monitoring_sg.id

  depends_on = [aws_key_pair.assignment8]
}
