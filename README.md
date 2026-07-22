# rke2-platform

GCP üzerinde Terraform + Ansible ile HA RKE2 cluster.
Çok geliştiricili, iyi yönetilen bir platform repo'sunun yapısını taklit eder.

## Yapı

```
bootstrap/          State bucket'ı (tek seferlik, lokal state)
modules/            Yeniden kullanılabilir kod — kaynak tanımları burada
  network/          VPC, subnet, NAT, flow logs
  firewall/         Tag bazlı kurallar + guardrail validation
  rke2-cluster/     VM'ler, LB, service account, secret kabı
environments/       Ortam başına ince bir katman — SADECE modül çağırır
  dev/              1 master + 1 worker, ucuz
  prod/             3 master + 3 worker, 3 zone
ansible/            Dinamik envanter (GCP etiketlerine göre) + roller
docs/adr/           Mimari kararlar ve gerekçeleri
docs/scenarios.md   >>> 15 senaryo: bilerek boz, mekanizmayı gör <<<
policy/             Aşama 4: OPA kuralları
```

**Kritik nokta:** `environments/dev/main.tf` ile `environments/prod/main.tf`
**birebir aynıdır**. `diff` ile doğrulayabilirsin. Fark yalnızca `terraform.tfvars`
ve backend prefix'indedir. "Dev'de çalıştı prod'da patladı" sınıfı hataların
büyük kısmı bu kuralla ortadan kalkar.

## Kurulum

**GCP tarafı sıfırdan:** `docs/gcp-setup.md` — proje, faturalandırma, API'ler,
bütçe alarmı, kota, state bucket. Adım adım, her adımda doğrulama komutuyla.

Otomatik yapmak istersen:

```bash
export PROJECT_ID="rke2-lab-$(openssl rand -hex 2)"
export BILLING_ACCOUNT="01ABCD-234567-89EFGH"
./scripts/00-gcp-bootstrap.sh
```

**Sonrasında:**

```bash
make init ENV=dev
make plan ENV=dev
make apply ENV=dev
make seed-token ENV=dev      # Terraform bu değeri hiç görmez
make playbook ENV=dev

export KUBECONFIG=$PWD/ansible/kubeconfig-dev.yaml
kubectl get nodes -o wide
```

Prod için aynısı, `ENV=prod` ile. `make help` tüm komutları listeler.

## Bu repo'da neyin neden öyle yapıldığı

| Karar | Gerekçe |
|---|---|
| Token Secret Manager'da, state'te değil | State açık metin tutar — ADR-0002 |
| Dinamik envanter, `inventory.ini` yok | Terraform node ekleyince envanter kendiliğinden güncel |
| `serial: 1` master kurulumunda | Eşzamanlı etcd üyesi ekleme quorum'u bozar |
| `master_count` tek sayı validation'ı | 4 master, 3 master'dan fazla arızaya dayanmaz |
| Ortam başına ayrı state prefix'i | Dev'deki bir hata prod state'ine dokunamaz |
| Sürümler pinli (RKE2, collection'lar) | Reproducibility — Senaryo 15 |
| `prevent_destroy` state bucket'ında | Senaryo 1'i yaşamamak için |

## Sonraki adım

`docs/scenarios.md` — 15 senaryo. Cluster ayağa kalkar kalkmaz 1, 2, 4, 5 ve 14 ile başla.

Aşama 3 (CI/CD) henüz burada değil: PR'da plan yorumu, merge'de apply,
Workload Identity Federation. GitHub Actions mı GitLab CI mı seçtiğinde eklenecek.

## Maliyet

prod (6 × e2-standard-2 + LB + NAT) ≈ 300+ USD/ay.
dev (2 × e2-medium) ≈ 60 USD/ay.

Öğrenirken dev'i kullan, prod'u sadece senaryo çalışırken ayağa kaldır.
`make destroy ENV=prod` demeyi alışkanlık haline getir.
