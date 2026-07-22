# Internal passthrough LB: kube-api (6443) + RKE2 registration (9345).
# Node'lar tek bir master'a degil, bu sabit IP'ye join olur.

resource "google_compute_instance_group" "masters" {
  for_each = toset(var.zones)

  name      = "${var.cluster_name}-masters-${each.value}"
  zone      = each.value
  network   = var.network_id
  instances = [for m in google_compute_instance.master : m.self_link if m.zone == each.value]
}

resource "google_compute_health_check" "kube_api" {
  name = "${var.cluster_name}-kubeapi-hc"

  tcp_health_check { port = 6443 }

  check_interval_sec  = 5
  timeout_sec         = 5
  healthy_threshold   = 2
  unhealthy_threshold = 3
}

resource "google_compute_region_backend_service" "control_plane" {
  name                  = "${var.cluster_name}-cp-backend"
  region                = var.region
  protocol              = "TCP"
  load_balancing_scheme = "INTERNAL"
  health_checks         = [google_compute_health_check.kube_api.id]

  dynamic "backend" {
    for_each = google_compute_instance_group.masters
    content {
      group          = backend.value.self_link
      balancing_mode = "CONNECTION"
    }
  }
}

resource "google_compute_address" "cp_lb" {
  name         = "${var.cluster_name}-cp-lb-ip"
  region       = var.region
  subnetwork   = var.subnet_id
  address_type = "INTERNAL"
}

resource "google_compute_forwarding_rule" "control_plane" {
  name                  = "${var.cluster_name}-cp-fr"
  region                = var.region
  load_balancing_scheme = "INTERNAL"
  backend_service       = google_compute_region_backend_service.control_plane.id
  ip_address            = google_compute_address.cp_lb.address
  ip_protocol           = "TCP"
  ports                 = ["6443", "9345"]
  network               = var.network_id
  subnetwork            = var.subnet_id
}
