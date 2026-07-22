resource "google_compute_firewall" "internal" {
  name        = "${var.cluster_name}-allow-internal"
  network     = var.network_name
  description = "Cluster ici trafik (etcd 2379-2380, kubelet 10250, canal vxlan 8472/udp)"

  allow { protocol = "tcp" }
  allow { protocol = "udp" }
  allow { protocol = "icmp" }

  source_ranges = [var.subnet_cidr]
  target_tags   = ["rke2-node"]
}

resource "google_compute_firewall" "admin" {
  name    = "${var.cluster_name}-allow-admin"
  network = var.network_name

  allow {
    protocol = "tcp"
    ports    = ["22", "6443"]
  }

  source_ranges = var.admin_cidrs
  target_tags   = ["rke2-node"]
}

resource "google_compute_firewall" "health_check" {
  name        = "${var.cluster_name}-allow-hc"
  network     = var.network_name
  description = "GCP LB health check IP araliklari - sabittir, degistirilemez"

  allow {
    protocol = "tcp"
    ports    = ["6443", "9345"]
  }

  source_ranges = ["35.191.0.0/16", "130.211.0.0/22"]
  target_tags   = ["rke2-master"]
}

resource "google_compute_firewall" "nodeport" {
  name    = "${var.cluster_name}-allow-nodeport"
  network = var.network_name

  allow {
    protocol = "tcp"
    ports    = ["30000-32767", "80", "443"]
  }

  source_ranges = var.admin_cidrs
  target_tags   = ["rke2-worker"]
}
