# GCP Kurulumu — Sıfırdan, CLI ile

Script (`scripts/00-gcp-bootstrap.sh`) bunların hepsini yapar. Ama ilk seferinde
elle çalıştır: her komutun çıktısını görmek, script'in ne yaptığını anlamanı sağlar.

Tüm adımlar **idempotent** — takılırsan baştan başlayabilirsin.

---

## 0. Ön kontrol

```bash
gcloud version                    # yoksa: cloud.google.com/sdk
terraform version                 # >= 1.5
ansible --version                 # >= 2.14
jq --version                      # Makefile kullanıyor
```

```bash
gcloud auth login
gcloud auth list                  # hangi hesapla girdiğini doğrula
```

> **Kurumsal hesap uyarısı:** Şirket Google Workspace hesabıyla giriş yaptıysan
> proje oluşturma yetkin olmayabilir, ayrıca organizasyon politikaları public IP'yi
> veya belirli bölgeleri yasaklıyor olabilir. Öğrenme lab'ı için **kişisel hesap**
> kullanmak çok daha az sürtünme yaratır.

---

## 1. Faturalandırma hesabını bul

```bash
gcloud billing accounts list
```

```
ACCOUNT_ID            NAME                OPEN
01ABCD-234567-89EFGH  My Billing Account  True
```

`OPEN: True` olan bir hesabın yoksa devam edemezsin — konsoldan kart eklemen gerekir.
`ACCOUNT_ID`'yi not al.

---

## 2. Projeyi oluştur

Proje ID'si **tüm GCP'de tekil** olmalı, sonradan değiştirilemez. Sonuna rastgele ek koy:

```bash
export PROJECT_ID="rke2-lab-$(openssl rand -hex 2)"
export BILLING_ACCOUNT="01ABCD-234567-89EFGH"    # kendi ID'n
export REGION="europe-west1"
export STATE_BUCKET="${PROJECT_ID}-tfstate"

gcloud projects create "$PROJECT_ID" --name="RKE2 Lab"
```

---

## 3. Faturalandırmayı bağla

```bash
gcloud billing projects link "$PROJECT_ID" --billing-account="$BILLING_ACCOUNT"
```

Bu adımı atlarsan API'ler açılmaz, VM oluşmaz. En sık takılınan yer burasıdır.

---

## 4. Ayrı bir gcloud configuration kullan

```bash
gcloud config configurations create "$PROJECT_ID"
gcloud config set project "$PROJECT_ID"
gcloud config set compute/region "$REGION"
```

Neden: müşteri projeleriyle aynı makinede çalışıyorsan, `gcloud config set project`
ile sürekli oraya buraya geçmek er ya da geç yanlış projede komut çalıştırmana yol açar.
Named configuration'lar birbirinden izoledir:

```bash
gcloud config configurations list
gcloud config configurations activate diger-proje
```

---

## 5. API'leri aç

```bash
gcloud services enable \
  compute.googleapis.com \
  iam.googleapis.com \
  secretmanager.googleapis.com \
  cloudresourcemanager.googleapis.com \
  iamcredentials.googleapis.com
```

1–2 dakika sürer. Doğrula:

```bash
gcloud services list --enabled --format='value(config.name)'
```

`secretmanager` bu listede olmalı — token tasarımı (ADR-0002) ona bağlı.

---

## 6. Application Default Credentials

```bash
gcloud auth application-default login
gcloud auth application-default set-quota-project "$PROJECT_ID"
```

`gcloud auth login` ile bunun farkı: birincisi `gcloud` komutunu, ikincisi
**Terraform ve Ansible'ı** yetkilendirir. İkisi ayrı kimlik deposudur; ADC olmadan
`terraform plan` "could not find default credentials" der.

---

## 7. Bütçe alarmı (atlanmaması gereken adım)

```bash
gcloud services enable billingbudgets.googleapis.com

gcloud billing budgets create \
  --billing-account="$BILLING_ACCOUNT" \
  --display-name="rke2-lab-$PROJECT_ID" \
  --budget-amount=50USD \
  --filter-projects="projects/$PROJECT_ID" \
  --threshold-rule=percent=0.5 \
  --threshold-rule=percent=0.9 \
  --threshold-rule=percent=1.0
```

Yetki hatası alırsan (Billing Account Administrator gerekir) konsoldan kur:
*Billing → Budgets & alerts*.

Bu bir "iyi olur" adımı değil. `terraform destroy` demeyi unuttuğun bir hafta sonu,
alarm ile fatura arasındaki fark birkaç yüz dolardır.

---

## 8. Kotayı kontrol et

```bash
gcloud compute regions describe "$REGION" \
  --format="table[box](quotas.metric,quotas.limit,quotas.usage)" \
  | grep -E "METRIC|CPUS|IN_USE_ADDRESSES"
```

| Ortam | Gereken CPU | Gereken public IP |
|---|---|---|
| dev (1+1, e2-medium) | 4 | 3 |
| prod (3+3, e2-standard-2) | 12 | 7 |

Yetersizse: *IAM & Admin → Quotas* üzerinden artış talebi.
**Ücretsiz deneme hesabındaysan kota artışı talep edemezsin** — o durumda dev
ortamıyla çalış, prod senaryolarını `e2-medium` ile küçült.

---

## 9. SSH anahtarı ve kendi IP'n

```bash
[ -f ~/.ssh/id_ed25519 ] || ssh-keygen -t ed25519 -C "rke2-lab" -f ~/.ssh/id_ed25519

curl -s ifconfig.me    # admin_cidrs için
```

---

## 10. State bucket'ı oluştur

```bash
cd bootstrap
terraform init
terraform apply \
  -var "project_id=$PROJECT_ID" \
  -var "region=$REGION" \
  -var "state_bucket_name=$STATE_BUCKET"
```

Bu klasör bilerek **lokal state** kullanır — state'i tutacak bucket'ı, state'i
bucket'ta tutarak oluşturamazsın. Tavuk-yumurta problemi.

`bootstrap/terraform.tfstate` dosyasını sakla ama git'e **koyma** (`.gitignore`'da).
Kaybedersen dünyanın sonu değil: bucket'ı `terraform import` ile geri alabilirsin.

Doğrula:

```bash
gcloud storage buckets describe "gs://$STATE_BUCKET" \
  --format="value(name,versioning.enabled,uniformBucketLevelAccess.enabled)"
```

Üçü de dolu/`True` olmalı. Versioning kapalıysa Senaryo 1'den geri dönemezsin.

---

## 11. dev ortamını bağla

```bash
cd ..
echo "bucket = \"$STATE_BUCKET\"" > environments/dev/backend.hcl
echo "bucket = \"$STATE_BUCKET\"" > environments/prod/backend.hcl

sed -i "s/SENIN_PROJE_ID/$PROJECT_ID/"                     environments/dev/terraform.tfvars
sed -i "s#SENIN_PUBLIC_IP/32#$(curl -s ifconfig.me)/32#"   environments/dev/terraform.tfvars

make init ENV=dev
make plan ENV=dev
```

macOS kullanıyorsan `sed -i ''` (boş string ile) gerekir.

`plan` çıktısında **~20 kaynak** görüyorsan her şey yolunda.

---

## Kontrol listesi

| # | Doğrulama komutu | Beklenen |
|---|---|---|
| 1 | `gcloud config get-value project` | proje ID'n |
| 2 | `gcloud billing projects describe $PROJECT_ID` | `billingEnabled: true` |
| 3 | `gcloud services list --enabled \| grep secretmanager` | bir satır |
| 4 | `gcloud auth application-default print-access-token` | token basar |
| 5 | `gcloud storage buckets describe gs://$STATE_BUCKET` | versioning true |
| 6 | `make plan ENV=dev` | ~20 kaynak, hata yok |

---

## Her şeyi silmek

```bash
make destroy ENV=dev
make destroy ENV=prod

# Ya da topyekun — projeyi sil, içindeki her şey gider:
gcloud projects delete "$PROJECT_ID"
```

Proje silme 30 gün geri alınabilir durumda bekler, o süre boyunca ücret işlemez.
Lab'ı bitirdiğinde en temiz yol budur.
