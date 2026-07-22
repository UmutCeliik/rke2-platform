# RKE2 join token'i.
#
# ONEMLI TASARIM KARARI: Terraform bu secret'in DEGERINI hic gormez.
# Sadece "kabi" olusturur. Degeri sen tek seferlik gcloud ile yazarsin
# (bkz. Makefile: make seed-token). Node'lar da calisma aninda kendi
# service account'lariyla metadata server uzerinden okur.
#
# Neden? random_password kullansaydik token, tfstate icinde ACIK METIN
# dururdu. State'i okuyabilen herkes cluster'a node ekleyebilirdi.

resource "google_secret_manager_secret" "rke2_token" {
  secret_id = "${var.cluster_name}-rke2-token"

  replication {
    auto {}
  }

  labels = var.labels
}

# En dar yetki: node SA'si SADECE bu secret'i okuyabilir, digerlerini degil.
resource "google_secret_manager_secret_iam_member" "node_access" {
  secret_id = google_secret_manager_secret.rke2_token.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.node.email}"
}
