output "ansible_controller_public_ip" {
  description = "Public IP of the Ansible Controller - SSH to this"
  value       = module.ansible_controller.public_ip
}

output "ubuntu_instance_private_ips" {
  description = "Private IPs of the 3 Ubuntu EC2 instances"
  value       = [for k, v in module.ubuntu_instances : v.private_ip]
}

output "amazon_instance_private_ips" {
  description = "Private IPs of the 3 Amazon Linux EC2 instances"
  value       = [for k, v in module.amazon_instances : v.private_ip]
}

output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "ubuntu_ami_id" {
  description = "Ubuntu 22.04 LTS AMI ID (auto-discovered)"
  value       = data.aws_ami.ubuntu_2204.id
}

output "my_detected_ip" {
  description = "Your public IP detected automatically"
  value       = local.my_ip_cidr
}
