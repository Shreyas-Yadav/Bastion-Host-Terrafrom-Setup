output "bastion_public_ip" {
  description = "Public IP of the bastion host - SSH to this"
  value       = module.bastion.bastion_public_ip
}

output "private_instance_private_ips" {
  description = "Private IPs of the 6 EC2 instances"
  value       = module.private_instances.private_ips
}

output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "packer_ami_id" {
  description = "AMI ID built by Packer that the private instances use"
  value       = data.aws_ami.packer_ami.id
}

output "my_detected_ip" {
  description = "Your public IP detected automatically (used for bastion SG)"
  value       = local.my_ip_cidr
}
