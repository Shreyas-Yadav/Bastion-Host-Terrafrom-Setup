variable "aws_region" {
  type    = string
  default = "us-west-2"
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  type    = string
  default = "10.0.1.0/24"
}

variable "private_subnet_cidr" {
  type    = string
  default = "10.0.2.0/24"
}

variable "availability_zone" {
  type    = string
  default = "us-west-2a"
}

variable "bastion_instance_type" {
  type    = string
  default = "t2.micro"
}

variable "private_instance_type" {
  type    = string
  default = "t2.micro"
}

variable "private_instance_count" {
  type    = number
  default = 6
}

variable "key_pair_name" {
  type    = string
  default = "assignment8-key"
}

variable "ssh_public_key_path" {
  type    = string
  default = "../ssh_keys/assignment8.pub"
}
