output "instance_ids" {
  value = aws_instance.private[*].id
}

output "private_ips" {
  value = aws_instance.private[*].private_ip
}

output "private_security_group_id" {
  value = aws_security_group.private_sg.id
}
