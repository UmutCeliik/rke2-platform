output "control_plane_lb_ip" {
  description = "kube-api + registration internal LB IP"
  value       = google_compute_address.cp_lb.address
}

output "token_secret_id" {
  value = google_secret_manager_secret.rke2_token.secret_id
}

output "node_service_account" {
  value = google_service_account.node.email
}

output "master_names" {
  value = google_compute_instance.master[*].name
}

output "master_private_ips" {
  value = google_compute_instance.master[*].network_interface[0].network_ip
}

output "master_public_ips" {
  value = var.assign_public_ips ? google_compute_instance.master[*].network_interface[0].access_config[0].nat_ip : []
}

output "worker_public_ips" {
  value = var.assign_public_ips ? google_compute_instance.worker[*].network_interface[0].access_config[0].nat_ip : []
}

# Ansible'a gecirilecek degerler. Sirlar YOK - hepsi state'te zaten acik.
output "ansible_vars" {
  value = {
    cluster_name    = var.cluster_name
    env_name        = var.environment
    cp_lb_ip        = google_compute_address.cp_lb.address
    token_secret_id = google_secret_manager_secret.rke2_token.secret_id
    project_id      = var.project_id
    first_master    = google_compute_instance.master[0].name
  }
}
