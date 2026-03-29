packer {
  required_plugins {
    amazon = {
      source  = "github.com/hashicorp/amazon"
      version = "~> 1"
    }
  }
}

variable "aws_region" {
  type    = string
  default = "us-west-2"
}

variable "ssh_public_key_path" {
  type    = string
  default = "../ssh_keys/assignment8.pub"
}

source "amazon-ebs" "amazon_linux_docker" {
  region        = var.aws_region
  ami_name      = "amazon-linux-docker-{{timestamp}}"
  instance_type = "t2.micro"

  source_ami_filter {
    filters = {
      name                = "amzn2-ami-hvm-*-x86_64-gp2"
      root-device-type    = "ebs"
      virtualization-type = "hvm"
    }
    owners      = ["137112412989"]
    most_recent = true
  }

  ssh_username = "ec2-user"

  tags = {
    Name        = "amazon-linux-docker"
    Environment = "assignment8"
    BuildDate   = "{{timestamp}}"
  }
}

build {
  sources = ["source.amazon-ebs.amazon_linux_docker"]

  # Step 1: Update system and install Docker
  provisioner "shell" {
    inline = [
      "sudo yum update -y",
      "sudo amazon-linux-extras install docker -y",
      "sudo systemctl start docker",
      "sudo systemctl enable docker",
      "sudo usermod -aG docker ec2-user",
    ]
  }

  # Step 2: Upload SSH public key
  provisioner "file" {
    source      = var.ssh_public_key_path
    destination = "/tmp/assignment8.pub"
  }

  # Step 3: Add SSH public key to authorized_keys
  provisioner "shell" {
    inline = [
      "mkdir -p /home/ec2-user/.ssh",
      "chmod 700 /home/ec2-user/.ssh",
      "cat /tmp/assignment8.pub >> /home/ec2-user/.ssh/authorized_keys",
      "chmod 600 /home/ec2-user/.ssh/authorized_keys",
      "chown -R ec2-user:ec2-user /home/ec2-user/.ssh",
    ]
  }
}
