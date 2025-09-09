variable "cluster_name" {}
variable "cluster_version" { default = "1.29" }
variable "vpc_id" {}
variable "private_subnets" { type = list(string) }

variable "node_group_name" {}
variable "desired_capacity" { default = 2 }
variable "min_size" { default = 1 }
variable "max_size" { default = 3 }
variable "instance_types" { type = list(string) }
