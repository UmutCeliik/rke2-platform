resource "google_service_account" "node" {
  account_id   = "${var.cluster_name}-node"
  display_name = "RKE2 node SA (${var.environment})"
}

locals {
  ssh_key_metadata = "${var.ssh_user}:${file(pathexpand(var.ssh_public_key_path))}"

  common_metadata = {
    ssh-keys               = local.ssh_key_metadata
    block-project-ssh-keys = "TRUE" # proje geneli anahtarlar bu node'lara gecmesin
    enable-oslogin         = "FALSE"
  }
}

resource "google_compute_instance" "master" {
  count        = var.master_count
  name         = "${var.cluster_name}-master-${count.index + 1}"
  machine_type = var.master_machine_type
  zone         = var.zones[count.index % length(var.zones)]
  tags         = ["rke2-node", "rke2-master"]

  boot_disk {
    initialize_params {
      image = var.image
      size  = var.master_disk_size_gb
      type  = "pd-ssd" # etcd fsync latency'ye cok hassas
    }
  }

  network_interface {
    subnetwork = var.subnet_id

    dynamic "access_config" {
      for_each = var.assign_public_ips ? [1] : []
      content {}
    }
  }

  metadata = local.common_metadata

  service_account {
    email  = google_service_account.node.email
    scopes = ["cloud-platform"]
  }

  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }

  # Ansible'in dinamik envanteri bu etiketlere gore node bulur
  labels = merge(var.labels, {
    role         = "master"
    cluster-name = var.cluster_name
  })

  lifecycle {
    ignore_changes = [metadata["ssh-keys"]]
  }
}

resource "google_compute_instance" "worker" {
  count        = var.worker_count
  name         = "${var.cluster_name}-worker-${count.index + 1}"
  machine_type = var.worker_machine_type
  zone         = var.zones[count.index % length(var.zones)]
  tags         = ["rke2-node", "rke2-worker"]

  boot_disk {
    initialize_params {
      image = var.image
      size  = var.worker_disk_size_gb
      type  = "pd-balanced"
    }
  }

  network_interface {
    subnetwork = var.subnet_id

    dynamic "access_config" {
      for_each = var.assign_public_ips ? [1] : []
      content {}
    }
  }

  metadata = local.common_metadata

  service_account {
    email  = google_service_account.node.email
    scopes = ["cloud-platform"]
  }

  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }

  labels = merge(var.labels, {
    role         = "worker"
    cluster-name = var.cluster_name
  })

  lifecycle {
    ignore_changes = [metadata["ssh-keys"]]
  }
}
