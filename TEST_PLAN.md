# Akıllı Oda Doğrulama ve Performans Test Planı (TEST_PLAN.md)
**Proje:** IoT Tabanlı Akıllı Oda İklim Kontrol Sistemi  
**Ders:** Mühendislikte Tasarım Esasları  
**Öğrenci / Araştırmacı:** [Ad Soyad / Öğrenci No]  
**Test Tarihi:** [GG.AA.YYYY]  
**Donanım Ortamı:** NodeMCU v2 (ESP8266), DHT11, MQ-135, 2-Ch Röle, 16x2 I2C LCD  

---

## 1. Komut - Röle Tepki Süresi Testi (Command Latency)
*Amaç:* Mobil uygulamadan fan/ısıtıcı anahtarına dokunulduğu andan rölenin fiziksel olarak tetiklenmesine kadar geçen süreyi (RTDB stream + işlem gecikmesi) ölçmek.  
*Hedef Değer:* < 500 ms  

| Deneme # | Komut Tipi | Mobil Gönderim Zamanı (ms) | Röle Tetiklenme (ms) | Ölçülen Gecikme (ms) | Firmware `commandLatencyMs` | Sonuç (Geçti/Kaldı) |
|---|---|---|---|---|---|---|
| 1 | Fan AÇ | | | | | |
| 2 | Fan KAPAT | | | | | |
| 3 | Isıtıcı AÇ | | | | | |
| 4 | Isıtıcı KAPAT | | | | | |
| 5 | Fan AÇ | | | | | |
| 6 | Fan KAPAT | | | | | |
| 7 | Isıtıcı AÇ | | | | | |
| 8 | Isıtıcı KAPAT | | | | | |
| 9 | Fan AÇ | | | | | |
| 10 | Fan KAPAT | | | | | |
| **ORTALAMA**| - | - | - | **... ms** | **... ms** | |

---

## 2. Sensör Verisi Güncelleme Aralığı Testi
*Amaç:* NodeMCU'nun DHT11 ve MQ-135 verilerini Firebase RTDB `sensors` yoluna düzenli aralıklarla aktardığını doğrulamak.  
*Hedef Değer:* 5000 ms ± 500 ms  

| Paket # | Kaydedilen Zaman Damgası (`ts_n`) | Bir Önceki Zaman (`ts_n-1`) | Fark (Aralık) (ms) | Sıcaklık (°C) | Nem (%) | Gaz Endeksi (0-100) |
|---|---|---|---|---|---|---|
| 1 | | | | | | |
| 2 | | | | | | |
| 3 | | | | | | |
| 4 | | | | | | |
| 5 | | | | | | |
| 6 | | | | | | |
| 7 | | | | | | |
| 8 | | | | | | |
| 9 | | | | | | |
| 10 | | | | | | |
| **ORTALAMA**| - | - | **... ms** | - | - | - |

---

## 3. Donanım ve Yazılım Güvenlik Kilidi (Interlock) Testi
*Amaç:* Fan ve ısıtıcının aynı anda AÇIK kalamayacağını, yazılımın ve donanımın çakışmayı engellediğini doğrulamak.  

| Senaryo | Başlangıç Durumu | Uygulanan Eylem | Beklenen Çıkış | Gerçekleşen Çıkış | Kilit Çalıştı mı? |
|---|---|---|---|---|---|
| 1 | Fan AÇIK | Uygulamadan Isıtıcı AÇ komutu gönderildi | Fan derhal KAPANMALI, Isıtıcı AÇILMALI | | Evet / Hayır |
| 2 | Isıtıcı AÇIK | Uygulamadan Fan AÇ komutu gönderildi | Isıtıcı KAPANMALI, Fan AÇILMALI | | Evet / Hayır |
| 3 | Otomatik Mod | Sıcaklık hem fan hem ısıtıcı eşiğinde dalgalandı | Sadece tek bir aktüatör aktif olmalı | | Evet / Hayır |
| 4 | Doğrudan DB yazımı | RTDB commands/ fan=1, heater=1 yazıldı | Firmware ısıtıcıyı kapatıp log basmalı | | Evet / Hayır |

---

## 4. Sıcaklık Ölçüm Doğruluğu Testi (Referans Termometre Karşılaştırması)
*Amaç:* DHT11 sensörünün oda sıcaklığı ölçümünü kalibre edilmiş referans dijital termometre ile karşılaştırmak.  

| Ölçüm # | Ortam Koşulu | Referans Termometre (°C) | DHT11 Ölçümü (°C) | Mutlak Hata (\|Ref - DHT\|) | Bağıl Hata (%) |
|---|---|---|---|---|---|
| 1 | Standart Oda Sıcaklığı | | | | |
| 2 | Hafif Isıtılmış Ortam | | | | |
| 3 | Soğutulmuş / Havalandırılmış | | | | |
| 4 | Pencere Kenarı | | | | |
| 5 | Kararlı İç Mekan | | | | |
| **ORTALAMA**| - | **... °C** | **... °C** | **... °C** | **... %** |

---

## 5. Otomatik Mod ve Histerezis Testi (Relay Chatter Engelleme)
*Amaç:* Eşik sıcaklığı civarında rölelerin sürekli açılıp kapanmasını (titreşimi) engelleyen histerezis bandının doğrulanması.  
*Parametreler:* `minTemp = 20.0°C`, `targetTemp = 22.0°C`, `maxTemp = 25.0°C`, `hysteresis = 0.5°C`  

| Sıcaklık Hareketi | Anlık Sıcaklık (°C) | Isıtıcı Durumu | Fan Durumu | Titreşim (Chatter) Var mı? | Açıklama |
|---|---|---|---|---|---|
| Düşüş | 20.2 °C | KAPALI | KAPALI | Hayır | `minTemp` altına inilmedi |
| Düşüş | 19.4 °C | AÇIK | KAPALI | Hayır | `20.0 - 0.5 = 19.5°C` altında tetiklendi |
| Yükseliş | 20.5 °C | AÇIK | KAPALI | Hayır | Isıtıcı `targetTemp (22°C)` değerine kadar açık kalmalı |
| Yükseliş | 22.1 °C | KAPALI | KAPALI | Hayır | Hedefe ulaşıldı, ısıtıcı kapandı |
| Yükseliş | 25.6 °C | KAPALI | AÇIK | Hayır | `25.0 + 0.5 = 25.5°C` üzerinde fan açıldı |
| Düşüş | 23.0 °C | KAPALI | KAPALI | Hayır | Sıcaklık düştü, fan kapandı |

---

## 6. Çevrimdışı Fail-Safe Emniyet Testi (Bağlantı Kaybı)
*Amaç:* Wi-Fi / Firebase koptuğunda, ısıtıcının yangın veya aşırı ısınma riskine karşı `offlineTimeoutSeconds` süresi sonunda otomatik kapanması.  
*Yapılandırma:* `offlineTimeoutSeconds = 60 sn`  

| Adım | Eylem | Başlangıç Durumu | Sayaç Başlangıcı | Isıtıcının Kapandığı An | Ölçülen Emniyet Süresi (sn) | Başarılı mı? |
|---|---|---|---|---|---|---|
| 1 | Isıtıcıyı manuel AÇ | Isıtıcı: AÇIK | - | - | - | - |
| 2 | Wi-Fi yönlendiricisini kapat / Hotspot kes | Bağlantı kesildi | 00:00 | | ... sn | Evet / Hayır |
| 3 | LCD ekranda `W:OFF` kontrol et | Durum incelendi | - | - | - | Evet / Hayır |
| 4 | Röle 2 durumunu kontrol et | LED / Kontak kontrolü | - | - | Kontak açık (KAPALI) | Evet / Hayır |

---

## 7. Uygulama Kapalıyken (Terminated) FCM Push Bildirim Testi
*Amaç:* Mobil uygulama arka planda veya tamamen sonlandırılmış (killed) durumdayken Cloud Functions tarafından üretilen bildirimlerin Android cihazda yüksek öncelikle gösterildiğini doğrulamak.  

| Test No | Tetiklenen Olay | Uygulama Durumu | Bildirim Başlığı / İçeriği | İletim Süresi (sn) | Tıklanınca Uygulama Açıldı mı? |
|---|---|---|---|---|---|
| 1 | `test` olayı (Ayarlardan) | Arka Plan (Minimized) | 🧪 Akıllı Oda Bildirim Testi | | Evet / Hayır |
| 2 | `test` olayı (Ayarlardan) | Tamamen Kapalı (Killed) | 🧪 Akıllı Oda Bildirim Testi | | Evet / Hayır |
| 3 | `tempHigh` (Sıcaklık eşik aşımı)| Tamamen Kapalı (Killed) | ⚠️ Yüksek Sıcaklık Uyarısı | | Evet / Hayır |
| 4 | `gasHigh` (MQ-135 eşik aşımı) | Tamamen Kapalı (Killed) | 🚨 Hava Kalitesi Uyarısı | | Evet / Hayır |
| 5 | `deviceOffline` (1 dk cron) | Tamamen Kapalı (Killed) | 📡 Cihaz Çevrimdışı | | Evet / Hayır |

---

## 8. Tekrarlı Anahtar Güvenilirliği (100 Döngü Stress Testi)
*Amaç:* Sistemin arka arkaya yapılan açma-kapama komutlarında bellek sızıntısı (memory leak) veya çökme yaşamadan kararlı çalıştığını kanıtlamak.  

- Toplam Döngü: 100
- Başarılı Tetikleme Sayısı: [ ... ]
- Başarısız / Geciken Tetikleme Sayısı: [ ... ]
- Hata Oranı (%): [ ... % ]
- ESP8266 Uptime / Reset Durumu: Sıfırlanma (WDT Reset) olmadı [ / ] Oldu [ ]

---

## 9. Wi-Fi Ağ Kurtarma ve Kendiliğinden Yeniden Bağlanma Testi
*Amaç:* Ağ kesilip tekrar geldiğinde donanımın yeniden bağlanma döngüsünü doğrulamak.  

| Kesinti Süresi | Wi-Fi Geri Gelme Anı | NodeMCU Yeniden Bağlanma Süresi | Firebase Stream Yeniden Başlama | Veri Akışı Normale Döndü mü? |
|---|---|---|---|---|
| 30 saniye | | | | Evet / Hayır |
| 2 dakika | | | | Evet / Hayır |
| 10 dakika | | | | Evet / Hayır |
