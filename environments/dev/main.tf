terraform {
  required_version = ">= 1.5"
  required_providers {
    google = { source = "hashicorp/google", version = "~> 6.0" }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

locals {
  # Zorunlu etiket semasi. Sahipsiz kaynak ve dagitilamayan maliyet buradan onlenir.
  common_labels = {
    environment = var.environment
    owner       = var.owner
    cost-center = var.cost_center
    managed-by  = "terraform"
    repo        = "rke2-platform"
  }
}

module "network" {
  source = "../../modules/network"

  cluster_name = var.cluster_name
  region       = var.region
  subnet_cidr  = var.subnet_cidr
}

module "firewall" {
  source = "../../modules/firewall"

  cluster_name = var.cluster_name
  network_name = module.network.network_name
  subnet_cidr  = var.subnet_cidr
  admin_cidrs  = var.admin_cidrs
}

module "cluster" {
  source = "../../modules/rke2-cluster"

  project_id   = var.project_id
  cluster_name = var.cluster_name
  environment  = var.environment
  region       = var.region
  zones        = var.zones

  network_id = module.network.network_id
  subnet_id  = module.network.subnet_id

  master_count        = var.master_count
  worker_count        = var.worker_count
  master_machine_type = var.master_machine_type
  worker_machine_type = var.worker_machine_type
  assign_public_ips   = var.assign_public_ips

  ssh_user            = var.ssh_user
  ssh_public_key_path = var.ssh_public_key_path

  labels = local.common_labels
}
