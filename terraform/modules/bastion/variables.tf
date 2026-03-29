variable "vpc_id" {
  type = string
}

variable "public_subnet_id" {
  type = string
}

variable "my_ip" {
  type        = string
  description = "Your public IP in CIDR notation (e.g. 1.2.3.4/32)"
}

variable "key_pair_name" {
  type = string
}

variable "instance_type" {
  type    = string
  default = "t2.micro"
}
