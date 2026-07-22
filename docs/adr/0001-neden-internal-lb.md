# ADR-0001: Control plane önünde internal passthrough LB

**Durum:** Kabul edildi
**Tarih:** 2026-07

## Bağlam
Worker'lar ve ek master'lar cluster'a katılmak için bir control plane adresine
ihtiyaç duyar. Seçenekler: (a) ilk master'ın IP'si, (b) DNS round-robin,
(c) internal load balancer.

## Karar
Internal passthrough LB (TCP, 6443 + 9345).

## Gerekçe
(a) ilk master'ı tek arıza noktası yapar — HA'nın amacını ortadan kaldırır.
(b) DNS TTL'i nedeniyle ölü node'a yönlendirme sürer, health check yok.
(c) health check ile ölü master'ı saniyeler içinde backend'den düşürür.

Passthrough (proxy değil) seçildi çünkü kube-api mTLS kullanır; L7 proxy
sertifika zincirini bozar.

## Sonuçları
- LB IP'si `tls-san`'a eklenmek ZORUNDA, aksi halde TLS doğrulaması başarısız olur.
- Internal LB'ye dışarıdan erişilemez; laptop'tan kubeconfig için master'ın
  public IP'si kullanılır. Prod'da bu, VPN/IAP ile çözülmeli.
- Aylık ~20 USD ek maliyet.

## Alternatif ne zaman tercih edilir
Tek master'lı dev ortamında LB gereksizdir; maliyeti kısmak için kaldırılabilir.
Bu repo'da dev ortamı yine de LB kullanır — amaç kodun iki ortamda aynı olması.
