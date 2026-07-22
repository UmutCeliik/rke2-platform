variable "project_id" { type = string }
variable "cluster_name" { type = string }
variable "environment" { type = string }
variable "region" { type = string }
variable "zones" { type = list(string) }

variable "network_id" { type = string }
variable "subnet_id" { type = string }

variable "master_count" {
  type = number
  validation {
    condition     = var.master_count % 2 == 1
    error_message = "etcd quorum icin master sayisi TEK olmali (1, 3, 5)."
  }
}

variable "worker_count" { type = number }
variable "master_machine_type" { type = string }
variable "worker_machine_type" { type = string }
variable "master_disk_size_gb" {
  type    = number
  default = 60
}
variable "worker_disk_size_gb" {
  type    = number
  default = 60
}

variable "image" {
  type    = string
  default = "ubuntu-os-cloud/ubuntu-2204-lts"
}

variable "assign_public_ips" {
  description = "Lab'da true. Prod'da false yapip IAP/bastion kullan."
  type        = bool
  default     = true
}

variable "ssh_user" { type = string }
variable "ssh_public_key_path" { type = string }

variable "labels" {
  description = "Maliyet dagitimi ve sahiplik icin zorunlu etiketler"
  type        = map(string)
}
