variable "project_id" { type = string }
variable "environment" { type = string }
variable "owner" { type = string }
variable "cost_center" { type = string }
variable "cluster_name" { type = string }
variable "region" { type = string }
variable "zones" { type = list(string) }
variable "subnet_cidr" { type = string }
variable "admin_cidrs" { type = list(string) }
variable "master_count" { type = number }
variable "worker_count" { type = number }
variable "master_machine_type" { type = string }
variable "worker_machine_type" { type = string }
variable "assign_public_ips" {
  type    = bool
  default = true
}
variable "ssh_user" {
  type    = string
  default = "ansible"
}
variable "ssh_public_key_path" {
  type    = string
  default = "~/.ssh/id_ed25519.pub"
}
