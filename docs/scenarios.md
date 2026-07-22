# Senaryo Kataloğu

Gerçek ekipte bu olayların çoğunu **yaşamayı beklersin**; burada **tetikleyebilirsin**.
Avantajın şu: prod'u bilerek bozabiliyorsun. Gerçek ekipte kimse bunu yapmana izin vermez.

Her senaryo aynı formatta: nasıl tetiklenir → ne gözlemlenir → hangi mekanizmayı öğretir.

---

## A. Altyapı katmanı

### Senaryo 1 — State dosyasını kaybet

**Tetikle:** `gsutil rm gs://BUCKET/env/dev/default.tfstate`

**Gözlemle:** `make plan ENV=dev` → Terraform 20+ kaynağı "oluşturulacak" der.
Halbuki hepsi GCP'de duruyor. Apply dersen ikinci bir kopya kurar ve faturayı ikiye katlar.

**Kurtar:** Bucket'ta versioning açık (bootstrap'te bilerek açtık):
```bash
gsutil ls -a gs://BUCKET/env/dev/default.tfstate     # eski sürümleri listele
gsutil cp gs://BUCKET/env/dev/default.tfstate#GENERATION gs://BUCKET/env/dev/default.tfstate
```

**Öğrettiği:** State neden yedeklenir, versioning neden zorunlu, `prevent_destroy` neden var.
Bu, gerçek ekiplerde yaşanmış en pahalı hatalardan biridir.

---

### Senaryo 2 — İki kişi aynı anda apply çalıştırıyor

**Tetikle:** İki terminal aç. Birinde `make apply`, tam çalışırken diğerinde de `make apply`.

**Gözlemle:** İkincisi `Error acquiring the state lock` verir ve kilidi kimin, ne zaman
aldığını gösterir. GCS backend bunu otomatik yapar.

**Sonra:** İlk apply'ı `Ctrl+C` ile yarıda kes. Kilit takılı kalır.
`terraform force-unlock LOCK_ID` ile açman gerekir — ve bunun neden tehlikeli bir komut
olduğunu düşün.

**Öğrettiği:** State locking olmasa iki eşzamanlı apply state'i bozardı.
Ekip ortamında lokal state'in neden imkânsız olduğu.

---

### Senaryo 3 — Yarım kalmış apply

**Tetikle:** `make apply` çalışırken VM'ler oluşurken `Ctrl+C`.

**Gözlemle:** Bazı kaynaklar oluşmuş, bazıları değil. State kısmen dolu.
Tekrar `plan` çalıştır — Terraform eksik olanı görür ve tamamlar.

**Öğrettiği:** Terraform *idempotent*'tir; yarıda kalması felaket değildir.
Ama `Ctrl+C` ile kesilen apply, GCP'de yaratılmış ama state'e yazılmamış kaynak
bırakabilir — "orphan resource". Konsoldan kontrol etmeyi öğren.

---

### Senaryo 4 — Drift: biri konsoldan elle değişiklik yaptı

**Tetikle:** GCP konsolundan `rke2-dev-allow-admin` firewall kuralına `0.0.0.0/0` ekle.

**Gözlemle:** `make drift ENV=dev` → exit code 2, plan çıktısında değişiklik görünür.

**Düşün:** İki seçeneğin var — `apply` ile kodu dayat (drift'i geri al) veya değişikliği
koda yaz. Doğru cevap neredeyse her zaman birincisidir. Konsoldan yapılan değişiklik
bir sonraki apply'da sessizce kaybolur; asıl tehlike budur.

**Öğrettiği:** Drift detection'ın neden gecelik cron olarak koşturulduğu.
Büyük ortamlarda drift kaçınılmazdır — mesele önlemek değil, görünür kılmaktır.

---

### Senaryo 5 — Guardrail'i test et

**Tetikle:** `terraform.tfvars` içinde `admin_cidrs = ["0.0.0.0/0"]` yap, `make plan`.

**Gözlemle:** Plan çalışmadan hata verir:
`admin_cidrs icinde 0.0.0.0/0 kullanilamaz.`

**Öğrettiği:** `validation` blokları, yanlış olanı yapmayı *zorlaştırır*.
Policy-as-code'un en basit hali. Aynı mantığın OPA/Conftest ile PR seviyesine
taşınması Aşama 4'ün konusu.

---

### Senaryo 6 — Bir modülü değiştir, iki ortamı da etkile

**Tetikle:** `modules/network/main.tf` içinde flow log sampling'i 0.5 → 1.0 yap.

**Gözlemle:** Hem `ENV=dev` hem `ENV=prod` plan'inde değişiklik çıkar.

**Öğrettiği:** Modül paylaşımının gücü ve riski. Gerçek ekiplerde bu yüzden
modüller ayrı repo'da tutulur ve `?ref=v1.2.0` ile **versiyonlanır** — böylece
prod, dev'deki bir değişiklikten anında etkilenmez. Bunu deneyebilirsin:
modülleri ayrı bir repo'ya taşı, `source = "git::...?ref=v1.0.0"` yap.

---

## B. Cluster katmanı

### Senaryo 7 — Master'ı öldür (asıl HA testi)

**Tetikle:** `gcloud compute instances stop rke2-prod-master-2 --zone=europe-west1-c`

**Gözlemle:**
```bash
kubectl get nodes          # master-2 NotReady, DİĞERLERİ ÇALIŞIYOR
kubectl run test --image=nginx   # hâlâ çalışıyor
```
LB health check master-2'yi backend'den düşürdü, trafiği diğer ikisine yönlendirdi.

**Sonra bir tane daha durdur:** 3 master'dan 2'si gitti → **etcd quorum kaybı**.
`kubectl` artık cevap vermez. Cluster okuma/yazma yapamaz.

**Öğrettiği:** Neden 3 master (2'ye tolerans değil, **1**'e tolerans).
Neden çift sayı master anlamsız (4 master da yalnız 1 arızaya dayanır).
Bu, `master_count` validation'ının somut gerekçesi.

---

### Senaryo 8 — Ölen master'ı geri getir

**Tetikle:** Senaryo 7'deki master'ı `terraform taint` ile yok et:
```bash
cd environments/prod
terraform taint 'module.cluster.google_compute_instance.master[1]'
terraform apply    # yeni VM oluşur, boş
```

**Sorun:** Yeni VM boş ama **etcd hâlâ eski üyeyi tanıyor**. Playbook'u öylece
çalıştırırsan join başarısız olur.

**Çöz:** Sağlam bir master'da eski üyeyi listeden çıkar, sonra playbook'u
`--limit rke2-prod-master-2` ile koştur.

**Öğrettiği:** "Cattle not pets" felsefesinin sınırı. Stateless worker'da bu
sorun yok; **etcd üyesi stateful'dur** ve üyelik yönetimi ister. Kubernetes'te
en çok yanlış anlaşılan konu budur.

---

### Senaryo 9 — Token rotasyonu

**Tetikle:** `make rotate-token ENV=prod`

**Gözlemle:** Mevcut node'lar etkilenmez (join olmuşlar, artık sertifikaları var).
Ama şimdi worker sayısını 4'e çıkarıp playbook koştur — **yeni node yeni token'la
gelir ve sorunsuz katılır.**

**Öğrettiği:** Secret rotasyonunun neden Secret Manager'da kolay, tfstate'te
imkânsız olduğu. `terraform apply` ile secret döndürmeye çalışsaydın tüm node'ları
yeniden kurman gerekirdi.

---

### Senaryo 10 — etcd snapshot'tan geri dönüş

**Tetikle:** Cluster'a birkaç deployment kur. Sonra bilerek sil:
```bash
kubectl create deployment demo --image=nginx --replicas=3
kubectl delete deployment demo
```

**Kurtar:** Master'da:
```bash
ls /var/lib/rancher/rke2/server/db/snapshots/
systemctl stop rke2-server
rke2 server --cluster-reset --cluster-reset-restore-path=/path/to/snapshot
```

**Gözlemle:** Deployment geri geldi. Ama **diğer iki master'ı da yeniden
join etmen gerekti** — restore, cluster'ı tek üyeye indirir.

**Öğrettiği:** Backup almak kolay, **restore prosedürü zordur**. Test edilmemiş
yedek, yedek değildir. Gerçek ekiplerde bu tatbikat yılda birkaç kez yapılır.

---

### Senaryo 11 — Public IP'leri kaldır

**Tetikle:** `terraform.tfvars` içinde `assign_public_ips = false`, apply.

**Gözlemle:** Ansible artık node'lara ulaşamaz. Dinamik envanter `ansible_host`
olarak private IP döner, sen de o ağda değilsin.

**Çöz:** IAP tunnel üzerinden SSH:
```bash
gcloud compute ssh rke2-prod-master-1 --tunnel-through-iap
```
Ansible için `ansible.cfg`'ye ProxyCommand ekle veya bastion VM kur.

**Öğrettiği:** Prod'da neden bastion/IAP var ve bunun operasyonel maliyeti ne.
"Güvenli olan her zaman daha zahmetlidir" dengesini somut yaşarsın.

---

### Senaryo 12 — Worker'ı doldur, kaynak baskısı yarat

**Tetikle:**
```bash
kubectl create deployment hog --image=nginx --replicas=50
kubectl set resources deployment hog --requests=cpu=500m
```

**Gözlemle:** `kubectl get pods` → bir kısmı `Pending`. `kubectl describe` →
`Insufficient cpu`. Master'lara schedule EDİLMEZ (taint sayesinde).

**Öğrettiği:** `node-taint: CriticalAddonsOnly` satırının ne işe yaradığı.
O satırı kaldırıp tekrar dene — pod'lar control plane'e taşar ve etcd'yi
aç bırakır. Bu, prod cluster'ları çökerten klasik hatalardan biridir.

---

## C. Süreç katmanı

### Senaryo 13 — Kötü bir PR yaz

**Tetikle:** Bir branch aç, `master_count = 2` yap, PR aç.

**Gözlemle:** Validation hatası: "master sayisi TEK olmali".
Şimdi `master_count = 1` yap — bu geçerli, ama plan çıktısı **2 master'ın
yok edileceğini** gösterir.

**Öğrettiği:** Kodu okumak yeterli değil, **plan çıktısını okumak** gerekir.
"master_count = 1" masum görünür; `2 to destroy` masum değildir.
CI'ın plan'i PR'a yorum olarak düşürmesinin tek gerekçesi budur.

---

### Senaryo 14 — Rolü iki kez çalıştır

**Tetikle:** `make playbook` çalıştıktan sonra tekrar `make playbook`.

**Gözlemle:** İkinci koşuda `changed=0` olmalı. Değilse rolün **idempotent değil**.
Hangi task'ın her seferinde `changed` döndüğünü bul ve düzelt.

**Öğrettiği:** İdempotency'nin somut tanımı. `shell` modülü `creates:` argümanı
olmadan her zaman `changed` döner — bu yüzden rollerdeki `creates:` satırları var.

---

### Senaryo 15 — Sürüm pinini kaldır

**Tetikle:** `requirements.yml`'de versiyonları sil, `rke2_version`'ı `latest` yap.

**Gözlemle:** Bugün çalışır. Üç ay sonra aynı komut farklı bir cluster kurar.

**Öğrettiği:** Reproducibility. "Bende çalışıyordu" probleminin kaynağı budur.
Ekip ortamında pin'siz sürüm, gözden geçirmede reddedilecek bir değişikliktir.

---

## Önerilen sıra

Aşama 1 bittiğinde (cluster ayakta): **1, 2, 4, 5, 14**
Cluster olgunlaştığında: **7, 8, 12, 13**
İşin ciddiye bindiğinde: **9, 10, 11, 15**

Senaryo 7 ve 10'u mutlaka yap. HA ve backup, yaşanmadan anlaşılmayan iki konudur.
