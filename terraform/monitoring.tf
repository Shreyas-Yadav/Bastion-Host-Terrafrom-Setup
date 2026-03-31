# Security group for the monitoring instance (Prometheus + Grafana)
resource "aws_security_group" "monitoring_sg" {
  name        = "assignment8-monitoring-sg"
  description = "Allow SSH, Prometheus, and Grafana access from bastion; node_exporter self-scrape"
  vpc_id      = module.vpc.vpc_id

  ingress {
    description     = "SSH from bastion"
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [module.bastion.bastion_security_group_id]
  }

  ingress {
    description     = "Prometheus UI via SSH tunnel"
    from_port       = 9090
    to_port         = 9090
    protocol        = "tcp"
    security_groups = [module.bastion.bastion_security_group_id]
  }

  ingress {
    description     = "Grafana UI via SSH tunnel"
    from_port       = 3000
    to_port         = 3000
    protocol        = "tcp"
    security_groups = [module.bastion.bastion_security_group_id]
  }

  ingress {
    description = "node_exporter self-scrape"
    from_port   = 9100
    to_port     = 9100
    protocol    = "tcp"
    self        = true
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "assignment8-monitoring-sg"
  }
}

# Monitoring EC2 instance running Prometheus and Grafana as Docker containers
resource "aws_instance" "monitoring" {
  ami                    = data.aws_ami.packer_ami.id
  instance_type          = var.private_instance_type
  subnet_id              = module.vpc.private_subnet_id
  vpc_security_group_ids = [aws_security_group.monitoring_sg.id]
  key_name               = var.key_pair_name

  user_data = templatefile("${path.module}/templates/user_data_monitoring.sh.tpl", {
    prometheus_config = templatefile("${path.module}/templates/prometheus.yml.tpl", {
      private_ips = module.private_instances.private_ips
    })
    dashboard_json = file("${path.module}/templates/grafana-dashboard.json")
  })

  tags = {
    Name = "assignment8-monitoring"
  }

  depends_on = [aws_key_pair.assignment8]
}

output "monitoring_instance_ip" {
  description = "Private IP of the Prometheus/Grafana monitoring instance"
  value       = aws_instance.monitoring.private_ip
}
