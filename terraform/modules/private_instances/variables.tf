variable "vpc_id" {
  type = string
}

variable "private_subnet_id" {
  type = string
}

variable "ami_id" {
  type        = string
  description = "AMI ID built by Packer"
}

variable "instance_count" {
  type    = number
  default = 6
}

variable "instance_type" {
  type    = string
  default = "t2.micro"
}

variable "key_pair_name" {
  type = string
}

variable "bastion_security_group_id" {
  type        = string
  description = "Security group ID of the bastion host (used to allow SSH from bastion)"
}

variable "monitoring_security_group_id" {
  type        = string
  description = "Security group ID of the monitoring instance (allowed to scrape node_exporter on port 9100)"
}
