# Tavuk-yumurta problemi: state'i GCS'te tutacagiz ama bucket'i da
# Terraform ile olusturmak istiyoruz. Cozum: SADECE bu klasor lokal state kullanir,
# tek seferlik calisir ve bir daha neredeyse hic dokunulmaz.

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

variable "project_id" { type = string }

variable "region" {
  type    = string
  default = "europe-west1"
}

variable "state_bucket_name" {
  description = "Global unique olmali, or. compro-rke2-tfstate"
  type        = string
}

resource "google_storage_bucket" "tfstate" {
  name     = var.state_bucket_name
  location = var.region

  # Yanlislikla silinen/bozulan state'i geri almanin tek yolu
  versioning { enabled = true }

  force_destroy               = false
  uniform_bucket_level_access = true

  lifecycle {
    prevent_destroy = true
  }

  labels = {
    managed-by = "terraform"
    purpose    = "tfstate"
  }
}

output "state_bucket" { value = google_storage_bucket.tfstate.name }
