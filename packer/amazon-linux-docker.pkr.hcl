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

  # Step 4: Install and enable Node Exporter (exposes host metrics on port 9100 for Prometheus)
  provisioner "shell" {
    inline = [
      "cd /tmp",
      "curl -LO https://github.com/prometheus/node_exporter/releases/download/v1.8.2/node_exporter-1.8.2.linux-amd64.tar.gz",
      "tar xzf node_exporter-1.8.2.linux-amd64.tar.gz",
      "sudo mv node_exporter-1.8.2.linux-amd64/node_exporter /usr/local/bin/node_exporter",
      "sudo useradd -rs /bin/false node_exporter || true",
      "sudo bash -c 'cat > /etc/systemd/system/node_exporter.service << EOF\n[Unit]\nDescription=Prometheus Node Exporter\nAfter=network.target\n\n[Service]\nUser=node_exporter\nExecStart=/usr/local/bin/node_exporter\nRestart=always\n\n[Install]\nWantedBy=multi-user.target\nEOF'",
      "sudo systemctl daemon-reload",
      "sudo systemctl enable node_exporter",
      "sudo systemctl start node_exporter",
    ]
  }

  # Step 5: Pre-pull Docker images so user_data never needs internet access at boot
  provisioner "shell" {
    inline = [
      "sudo docker pull prom/prometheus:latest",
      "sudo docker pull grafana/grafana:latest",
      "sudo docker pull quay.io/prometheus/node-exporter:latest",
    ]
  }
}
