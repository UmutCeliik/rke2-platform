# PROD: 3 master (etcd quorum) + 3 worker, 3 zone'a dagitik.
project_id   = "SENIN_PROJE_ID"
environment  = "prod"
owner        = "compro"
cost_center  = "learning"
cluster_name = "rke2-prod"

region      = "europe-west1"
zones       = ["europe-west1-b", "europe-west1-c", "europe-west1-d"]
subnet_cidr = "10.20.0.0/24"
admin_cidrs = ["SENIN_PUBLIC_IP/32"]

master_count        = 3
worker_count        = 3
master_machine_type = "e2-standard-2"
worker_machine_type = "e2-standard-2"

# Prod'da bunu false yapmak hedef. O zaman Ansible'i bastion/IAP uzerinden
# calistirman gerekir - Senaryo 11'e bak.
assign_public_ips = true
