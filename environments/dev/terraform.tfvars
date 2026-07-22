# DEV: ucuz ve kucuk. Amac kodu dogrulamak, HA'yi degil.
project_id   = "servicedesk-aa2b7"
environment  = "dev"
owner        = "compro"
cost_center  = "learning"
cluster_name = "rke2-dev"

region      = "europe-west1"
zones       = ["europe-west1-b", "europe-west1-c", "europe-west1-d"]
subnet_cidr = "10.10.0.0/24"
admin_cidrs = ["92.45.30.227/32"]

master_count        = 1
worker_count        = 1
master_machine_type = "e2-medium"
worker_machine_type = "e2-medium"
assign_public_ips   = true
