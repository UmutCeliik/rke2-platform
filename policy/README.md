# Policy as Code (Aşama 4)

Bu klasör şimdilik boş — Aşama 4'te doldurulacak.

Planlanan kontroller (Conftest/OPA ile, `terraform show -json tfplan` üzerinde):

| Kural | Neden |
|---|---|
| Zorunlu label: owner, cost-center, environment | Sahipsiz kaynak ve dağıtılamayan maliyet |
| Firewall'da 0.0.0.0/0 yasak | Terraform validation'ın PR seviyesine taşınması |
| Onaylı makine tipleri dışına çıkılamaz | Yanlışlıkla n2-standard-64 açmayı engeller |
| Public IP yalnızca dev'de | Prod'da bastion zorunluluğu |
| Disk türü prod'da pd-ssd olmalı | etcd latency gereksinimi |

Terraform `validation` blokları ile OPA arasındaki fark:
validation tek bir değişkeni kontrol eder, OPA **plan çıktısının tamamını**
görür — yani "bu PR kaç kaynak siliyor" gibi kuralları da yazabilirsin.
