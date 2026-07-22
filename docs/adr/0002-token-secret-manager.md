# ADR-0002: RKE2 join token'ı Terraform state'te tutulmaz

**Durum:** Kabul edildi
**Tarih:** 2026-07

## Bağlam
RKE2 node'ları cluster'a katılmak için paylaşılan bir token kullanır.
İlk tasarımda `random_password` ile Terraform üretiyordu.

## Sorun
Terraform, ürettiği her değeri state'e **açık metin** yazar. State'i okuyabilen
herkes (dev ortamında tüm ekip) prod cluster'ına node ekleyebilir hale gelir.
`sensitive = true` bunu çözmez — sadece CLI çıktısını gizler, state'i değil.

## Karar
Terraform yalnızca Secret Manager secret'ının **kabını** oluşturur.
Değer tek seferlik `make seed-token` ile dışarıdan yazılır.
Node'lar çalışma anında kendi service account'larıyla metadata server
üzerinden okur.

## Sonuçları
- Token operatörün laptop'una hiç uğramaz.
- Node SA'sının yetkisi yalnızca bu secret ile sınırlı (least privilege).
- Ek bir manuel adım (`seed-token`) doğdu — tam otomasyondan ödün verildi.
- Rotasyon artık `terraform apply` gerektirmiyor (bkz. Senaryo 9).

## Genel kural
Terraform'un ÜRETMEMESİ gereken şeyler: uzun ömürlü sırlar, kullanıcı parolaları,
API anahtarları. Terraform'un oluşturması gereken: bunların yaşayacağı kaplar
ve erişim politikaları.
