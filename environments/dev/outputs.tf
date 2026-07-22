output "control_plane_lb_ip" { value = module.cluster.control_plane_lb_ip }
output "master_public_ips" { value = module.cluster.master_public_ips }
output "worker_public_ips" { value = module.cluster.worker_public_ips }
output "token_secret_id" { value = module.cluster.token_secret_id }
output "ansible_vars" { value = module.cluster.ansible_vars }
