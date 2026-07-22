#!/usr/bin/env bash
# GCP tarafini sifirdan kurar. IDEMPOTENT: tekrar calistirmak zarar vermez.
# Adim adim kendin calistirmak istersen docs/gcp-setup.md'ye bak.
set -euo pipefail

# ---- DOLDUR ----
PROJECT_ID="${PROJECT_ID:?PROJECT_ID gerekli, or: export PROJECT_ID=rke2-lab-4f21}"
BILLING_ACCOUNT="${BILLING_ACCOUNT:?BILLING_ACCOUNT gerekli, or: 01ABCD-234567-89EFGH}"
STATE_BUCKET="${STATE_BUCKET:-${PROJECT_ID}-tfstate}"
REGION="${REGION:-europe-west1}"
BUDGET_AMOUNT="${BUDGET_AMOUNT:-50}"   # USD
# ----------------

say() { printf '\n\033[1;36m>>> %s\033[0m\n' "$1"; }

say "1/8  Proje olusturuluyor: $PROJECT_ID"
if gcloud projects describe "$PROJECT_ID" >/dev/null 2>&1; then
  echo "    zaten var, atlaniyor"
else
  gcloud projects create "$PROJECT_ID" --name="RKE2 Lab"
fi

say "2/8  Faturalandirma baglaniyor"
gcloud billing projects link "$PROJECT_ID" --billing-account="$BILLING_ACCOUNT"

say "3/8  gcloud configuration olusturuluyor (diger projelerle karismasin)"
if gcloud config configurations describe "$PROJECT_ID" >/dev/null 2>&1; then
  gcloud config configurations activate "$PROJECT_ID"
else
  gcloud config configurations create "$PROJECT_ID"
fi
gcloud config set project "$PROJECT_ID"
gcloud config set compute/region "$REGION"

say "4/8  API'ler aciliyor (1-2 dakika surebilir)"
gcloud services enable \
  compute.googleapis.com \
  iam.googleapis.com \
  secretmanager.googleapis.com \
  cloudresourcemanager.googleapis.com \
  iamcredentials.googleapis.com \
  --project="$PROJECT_ID"

say "5/8  Application Default Credentials"
if ! gcloud auth application-default print-access-token >/dev/null 2>&1; then
  gcloud auth application-default login
fi
gcloud auth application-default set-quota-project "$PROJECT_ID"

say "6/8  Butce alarmi ($BUDGET_AMOUNT USD)"
gcloud services enable billingbudgets.googleapis.com --project="$PROJECT_ID" || true
if gcloud billing budgets list --billing-account="$BILLING_ACCOUNT" \
     --format='value(displayName)' 2>/dev/null | grep -qx "rke2-lab-$PROJECT_ID"; then
  echo "    butce zaten var"
else
  gcloud billing budgets create \
    --billing-account="$BILLING_ACCOUNT" \
    --display-name="rke2-lab-$PROJECT_ID" \
    --budget-amount="${BUDGET_AMOUNT}USD" \
    --filter-projects="projects/$PROJECT_ID" \
    --threshold-rule=percent=0.5 \
    --threshold-rule=percent=0.9 \
    --threshold-rule=percent=1.0 \
    || echo "    !! butce olusturulamadi (Billing Account Administrator yetkisi gerekir) - konsoldan kur"
fi

say "7/8  Kota kontrolu"
gcloud compute regions describe "$REGION" \
  --format="table[box](quotas.metric,quotas.limit,quotas.usage)" \
  | grep -E "METRIC|CPUS|IN_USE_ADDRESSES" || true
echo "    prod icin gereken: CPUS >= 12, IN_USE_ADDRESSES >= 7"

say "8/8  State bucket (bootstrap/ ile)"
pushd "$(dirname "$0")/../bootstrap" >/dev/null
terraform init -input=false
terraform apply -input=false -auto-approve \
  -var "project_id=$PROJECT_ID" \
  -var "region=$REGION" \
  -var "state_bucket_name=$STATE_BUCKET"
popd >/dev/null

say "HAZIR"
cat <<SUMMARY

  Proje        : $PROJECT_ID
  Bolge        : $REGION
  State bucket : gs://$STATE_BUCKET
  Butce alarmi : ${BUDGET_AMOUNT} USD

  Sonraki adim:
    echo 'bucket = "$STATE_BUCKET"' > environments/dev/backend.hcl
    sed -i "s/SENIN_PROJE_ID/$PROJECT_ID/" environments/dev/terraform.tfvars
    sed -i "s#SENIN_PUBLIC_IP/32#\$(curl -s ifconfig.me)/32#" environments/dev/terraform.tfvars
    make init ENV=dev && make plan ENV=dev

SUMMARY
