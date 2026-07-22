terraform {
  backend "gcs" {
    # bucket degeri backend.hcl'den gelir (ortama gore degisir):
    #   terraform init -backend-config=backend.hcl
    prefix = "env/dev"
  }
}
