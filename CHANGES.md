# Değişiklik Günlüğü ve Karar Kayıtları (CHANGES.md)
**Proje:** IoT Tabanlı Akıllı Oda İklim Kontrol Sistemi  
**Tarih:** 21 Kasım 2026  
**Ders:** Mühendislikte Tasarım Esasları  

---

## 1. Adım Adım Yapılan Değişiklikler ve Git Geçmişi

### Adım 0: Git Deposu Temeli ve Güvenlik
- Git deposu kontrol edildi, eksik yapılandırma temizlendi.
- `.gitignore` genişletilerek `firmware/secrets.h`, `**/secrets.json`, `*service-account*.json` ve `android/app/google-services.json` gibi gizli anahtarların commit edilmesi engellendi.
- **Commit:** `baseline before changes` & `baseline: stage sensor_data.dart, firebase.json, database.rules.json`

### Adım 1 & 2: Kod Temizliği ve Mimarinin Düzeltilmesi
- `lib/Screens/main_shell.dart`: Alt navigasyon (Ana Panel, Analiz, Ayarlar) `IndexedStack` ile tamamlandı ve kimlik doğrulama kapısına (Auth gate) bağlandı.
- `lib/widgets/threshold_indicator.dart`: `humidity_card.dart` içinden bağımsız bir bileşen olarak ayrıştırıldı ve ana panele dahil edildi.
- `lib/Screens/login_screen.dart` / `lib/Screens/auth/login_screen.dart`: Tekil ve tutarlı bir kimlik doğrulama akışı oluşturuldu.
- `lib/services/firebase_service.dart`: Kritik `_flutter_local_notifications` null-reference hatası giderildi, `flutter_local_notifications ^21.0.0` modern adlandırılmış parametre API'sine (`initialize(settings: ...)`, `show(id: ..., notificationDetails: ...)`) geçirildi.
- `withOpacity` kullanımları Flutter yönergelerine uygun şekilde `withValues(alpha: ...)` ile güncellendi.
- `activeColor` kullanımları `activeThumbColor` ve `activeTrackColor` olarak düzeltildi.
- Demo modu: Gerçek ortamdaki geçmiş verisini kirletmemesi için `home_screen.dart` ve `climate_provider.dart` içindeki sahte veri simülasyonu kaldırıldı, çevrimdışı bilgilendirme mesajıyla değiştirildi.

### Adım 3: Firebase Veri Modeli ve Güvenlik Kuralları
- **Yol Standardizasyonu:**
  - Ayarlar tek ve yetkili kaynak (Single Source of Truth) olarak `smart_room/{ownerUid}/settings` yoluna taşındı. Eski `users/{uid}/settings` yolundan otomatik geçiş desteği eklendi.
  - Cihaz eşleme modeli `devicePairing/{ownerUid}/{boardUid}: true` olarak tanımlandı.
  - Çoklu cihaz desteği için `users/{uid}/fcmTokens/{token}: true` haritası oluşturuldu.
  - Geçmiş verileri Firestore yerine doğrudan ESP8266 tarafından 60 saniyede bir yazılan `smart_room/{ownerUid}/history` RTDB yoluna alındı.
  - Donanım yalnızca durum geçişlerinde `smart_room/{ownerUid}/events` yoluna olay yazar.
- `database.rules.json`: Sahip ve eşleşmiş kart (`devicePairing`) için ayrıntılı okuma/yazma izinleri ve sayısal aralık `.validate` kuralları eklendi.

### Adım 4: Arka Plan FCM Bildirimleri & Cloud Functions
- `android/app/src/main/AndroidManifest.xml`: Android 13+ için `POST_NOTIFICATIONS` izni eklendi.
- `android/app/build.gradle.kts`: `minSdk` 23 olarak sabitlendi, Java 17 ve desugaring ayarları doğrulandı.
- `lib/main.dart`: Arka plan bildirimlerini karşılayan üst düzey `@pragma('vm:entry-point')` fonksiyonu eklendi.
- `functions/package.json` ve `functions/index.js`:
  - `onEventCreated`: `smart_room/{ownerUid}/events` altında oluşan olayları dinler, kullanıcının soğuma süresi ve sessiz saat tercihlerini kontrol eder, `fcmTokens` altındaki tüm cihazlara yüksek öncelikli bildirim yollar. Geçersiz token'ları otomatik temizler.
  - `checkDeviceStatus`: Her 1 dakikada bir çalışarak `sensors/timestamp` değerinin son görülme süresini (`offlineTimeoutSeconds`) kontrol eder. Cihaz çevrimdışı veya tekrar çevrimiçi olduğunda bildirim üretir.

### Adım 5: Gelişmiş Ayarlar Ekranı (Settings Screen)
- `lib/screens/settings_screen.dart` tamamen yeniden tasarlandı ve 7 ana bölüme ayrıldı:
  - **A) Otomatik Kontrol:** Master oto mod, ayrı fan/ısıtıcı anahtarları, hedef sıcaklık, histerezis, min/max sıcaklık, nem eşikleri, hava kalitesi eşiği.
  - **B) Güvenlik:** Isıtıcı maksimum çalışma süresi (dk), soğuma süresi (dk), çevrimdışı fail-safe süresi (sn), donanımsal fan/ısıtıcı kilit bilgisi.
  - **C) Bildirimler:** Olay türü anahtarları, bildirim soğuma süresi, "Bildirimi Test Et" butonu.
  - **D) Enerji:** Isıtıcı gücü (W), Fan gücü (W), Elektrik birim fiyatı (TL/kWh).
  - **E) Görünüm:** Sıcaklık birimi (°C / °F), geçmiş zaman aralığı seçimi.
  - **F) Donanım & Eşleme:** Canlı çevrimiçi/çevrimdışı durumu, son görülme, Wi-Fi RSSI, Uptime, Firmware sürümü ve Kullanıcı Dostu **Cihaz Eşleme (Board UID)** arayüzü.
  - **G) Hesap & Eylemler:** Kullanıcı bilgisi, şifre sıfırlama, varsayılana sıfırla ve güvenli çıkış.
- Ayar değişiklikleri 800 ms debounce ile `smart_room/{ownerUid}/settings` yoluna yazılır.

### Adım 6: Ana Panel ve Analiz İyileştirmeleri
- `home_screen.dart`:
  - Yeni **Hava Kalitesi İndeksi (0-100)** kartı eklendi (renk kodlu: yeşil iyi, sarı dikkat, kırmızı kötü; ham ADC ve eşik göstergeli).
  - Canlılık göstergesi `offlineTimeoutSeconds` süresine göre dinamik olarak yeşil "Live" veya kırmızı "Offline" durumuna geçer.
- `analytics_screen.dart`:
  - Firestore yerine doğrudan ESP8266 tarafından yazılan RTDB `history` verisini okuyacak şekilde uyarlandı.
  - 1 Saat, 24 Saat ve 7 Gün filtreleme seçenekleri eklendi.
  - Enerji ve maliyet hesabı Ayarlar'dan alınan gerçek Watt ve TL/kWh değerleriyle dinamikleştirildi ve "Tahmini" olarak etiketlendi.

### Adım 7: ESP8266 NodeMCU Firmware
- `firmware/smart_room_esp8266.ino` ve `firmware/secrets.example.h` sıfırdan oluşturuldu.
- Güvenlik öncelikli mimari:
  - Başlangıçta tüm röleler KAPALI (`HIGH`).
  - Fan ve Isıtıcı aynı anda AÇIK OLAMAZ (interlock).
  - 35°C donanım güvenlik limiti ve NaN sensör koruması.
  - `offlineTimeoutSeconds` süresince bağlantı koparsa ısıtıcı derhal kapatılır.
  - Isıtıcı maksimum süre aşıldığında zorla kapatılıp soğumaya alınır.
  - Durum değişimlerinde Firebase `events` yoluna tekil bildirim tetikleyicisi yazar.
  - 16x2 LCD ekran canlı durum çıktısı ve `commandLatencyMs` ölçüm desteği sunar.

---

## 2. Mimari Kararlar ve Gerekçeleri

1. **Cihaz Eşleme Modeli (`devicePairing`):**
   - Kartın ve kullanıcının tek bir ortak hesap paylaşması güvenlik açığı oluşturacağından, kart için `board@akilli.com` adında bağımsız bir Firebase Auth hesabı belirlendi.
   - Kullanıcı kendi telefonunda Ayarlar ekranından kartın UID'sini girdiğinde `devicePairing/{ownerUid}/{boardUid}: true` kaydı oluşur.
   - Bu sayede `database.rules.json` kuralları sadece eşleştirilmiş donanımın ilgili odanın sensör/geçmiş/olay yollarına yazmasına izin verir.

2. **Geçmişin RTDB'ye Alınması (Firestore Bağımlılığının Azaltılması):**
   - Eski sistemde geçmiş verileri sadece mobil uygulama açıkken Firestore'a yazılıyordu; uygulama kapalıyken geçmiş oluşmuyordu.
   - Yeni mimaride firmware 60 saniyede bir RTDB `smart_room/{ownerUid}/history` yoluna doğrudan yazar. Böylece telefon kapalıyken dahi 7/24 kesintisiz iklim günlüğü tutulur.

3. **Ayarlar Tek Yetkili Kaynak (Single Source of Truth):**
   - Ayarların `users/{uid}/settings` yerine `smart_room/{ownerUid}/settings` altında tutulması sağlandı. Böylece kart, mobil uygulama ve Cloud Functions aynı kaynaktan senkronize olur.

---

## 3. Bu Ortamda Doğrulanamayan Hususlar (Limitations)

1. **Fiziksel Donanım ve Arduino Derleme:**
   - Ortamda yerel `arduino-cli` veya NodeMCU kartı bağlı olmadığından firmware derlemesi ve flash işlemi donanım üzerinde fiilen koşturulamamıştır. Kod standart ESP8266 Core v3.1.2 ve Mobizt Firebase kütüphanesine tam uyumlu yazılmıştır.
2. **Gerçek FCM Cihaz İletimi:**
   - FCM push bildirimleri gerçek bir Android fiziksel cihazında Google Play Services gerektirdiğinden, bildirimlerin kilit ekranında uyanması gerçek telefon üzerinde kullanıcı tarafından doğrulanmalıdır.
3. **Cloud Functions Dağıtımı:**
   - Cloud Functions v2 ve scheduler çalıştırmak için Firebase projesinin Google Cloud Blaze (Kullandıkça Öde) planında olması şarttır.

### Adım 10: Web (Chrome) Desteği ve Beyaz Ekran Hatası Çözümü
- **Kök Neden:** `main()` içinde `runApp()` çağrılmadan önce `FirebaseMessaging.onBackgroundMessage`, `flutter_local_notifications` ilklendirmesi ve `_fcm.getToken()` işlemlerinin web platform kontrolü (`kIsWeb`) olmadan `await` ile senkron beklenmesi. Web üzerinde bu çağrılar istisna fırlattığında `main()` erken sonlanıyor ve `runApp()` hiç çalışmadığı için ekran beyaz kalıyordu.
- **Yapılan İyileştirmeler:**
  1. `runZonedGuarded`, `FlutterError.onError` ve `PlatformDispatcher.instance.onError` eklenerek yakalanmayan hataların konsola basılması sağlandı.
  2. `FirebaseService().initNotifications()` fonksiyonu `unawaited` ile asenkron arka plana alındı; böylece bildirim hatası olsa dahi `runApp` anında çalışır.
  3. `flutter_local_notifications`, `AndroidNotificationChannel` ve `onBackgroundMessage` çağrıları `if (!kIsWeb)` koruması altına alındı.
  4. `web/firebase-messaging-sw.js` oluşturuldu ve `lib/firebase_options.dart` içine web `databaseURL` eklendi.
  5. `.gitignore` dosyasından `web/` kaldırılarak web altyapısı versiyon kontrolüne dahil edildi.
- **Commit:** `8f472ed`

### Adım 11: Bildirim Ayarlarının Tam Kontrolü ve Cihaz Bilgisi Son Görülme Düzeltmesi
- **Bildirim Ayarları:** `SettingsScreen` içindeki sabit "Aktif ✓" metinleri kaldırıldı; Yüksek/Düşük Sıcaklık, Yüksek/Düşük Nem, Hava Kalitesi, Cihaz Çevrimdışı/Çevrimiçi ve Güvenlik Kilidi için bağımsız `_switchRow` bileşenleri eklendi. Ayrıca Bildirim Soğuma Süresi (`notificationCooldownMinutes`) slider'ı ve Sessiz Saatler (`quietHoursEnabled`, `quietHoursStart`, `quietHoursEnd`) tam kontrolü eklendi.
- **Tek Yetkili Kaynak & Canlı Senkronizasyon:** Yeni alanlar `ClimateSettings` modeline, `database.rules.json` doğrulama kurallarına eklendi ve 800 ms debounce ile `smart_room/{ownerUid}/settings` yoluna bağlandı.
- **Cloud Functions Entegrasyonu:** `functions/index.js` içindeki `onEventCreated` tetikleyicisi kullanıcı ayarlarını okuyarak ilgili bildirim türü kapatılmışsa FCM gönderimini atlayacak şekilde güncellendi. "Test Bildirimi"nin bu kısıtlamalardan muaf tutulması sağlandı.
- **Son Görülme İyileştirmesi:** Kart henüz eşleşmediğinde veya hiç telemetri göndermediğinde beliren anlamsız saniye sayacı yerine doğrudan `—` gösterilmesi sağlandı.
- **Commit:** `bb8f645`

### Adım 12: Sessiz Saatler Mantığı (Europe/Istanbul Saati, Gece Yarısı Geçişi ve Gaz/Güvenlik İstisnası)
- **Europe/Istanbul Zaman Dilimi:** Cloud Functions çalışma ortamı UTC olduğundan (Türkiye saatiyle 3 saat fark), `getIstanbulHour()` fonksiyonu `Intl.DateTimeFormat` ile Europe/Istanbul (UTC+3) saatini yerel olarak hesaplayacak şekilde geliştirildi.
- **Gece Yarısı Geçiş Desteği (start > end):** Varsayılan 23:00 - 07:00 gibi gece yarısını aşan saat aralıkları `isQuietHour()` fonksiyonunda `hour >= start || hour < end` formülüyle tam olarak desteklendi.
- **Kritik Olay İstisnası (Safety Bypass):** Can güvenliği ve acil durum taşıyan `gasHigh`, `safetyLock`, `notifGasHigh` ve `notifSafetyLock` bildirimlerinin sessiz saatlerde dahi ASLA engellenmemesi garanti altına alındı.
- **Modülerlik & Otomatik Doğrulama Testi:** Sessiz saat değerlendirme mantığı `functions/quiet_hours.js` modülüne taşındı ve `functions/index.js` içine dahil edildi. `functions/test_quiet_hours.js` test dosyası eklenerek 22, 23, 3, 7 ve 8 saatlerinin kararları ile kritik olay muafiyetleri başarıyla doğrulandı.
- **Commit:** `1c18f87`

### Adım 13: Canlı Durum Algılama (Live/Offline), Gaz Sensörü Görünürlüğü ve Sistem Bildirimleri
- **Canlı Durum & Çevrimdışı Uyarısı Düzeltmesi:**
  - ESP8266'nın gönderdiği küçük `timestamp` (uptime / millis) değerlerinin 1970 yılına dönüştürülerek 56 yıllık farkla cihazı sürekli 'Offline' algılaması sorunu çözüldü (`_parseTimestamp`).
  - `ClimateProvider` içinde canlı veri geliş anı (`_lastDataReceivedAt`) baz alınarak periyodik sağlık izleyicisi (`_offlineCheckTimer`) kuruldu. Telemetri geldiği an ana paneldeki durum 'Live' (yeşil) olur ve altındaki turuncu uyarı anında kaybolur.
- **Gaz ve Hava Kalitesi Gösterimi:**
  - Karttan yalnızca ham gaz değeri (`gas`) gelse dahi `SensorData.fromMap` içinde otomatik MQ-135 hava kalitesi indeksi (0-100 AQI) hesaplanması sağlandı.
  - Ana paneldeki `_AirQualityCard` yenilendi: AQI indeksi, `Gaz: XXX PPM` ham değeri ve durum rozeti belirgin şekilde yan yana getirildi. `ThresholdIndicator` bileşenine Gaz/Hava Kalitesi eşiği eklendi.
- **Cihaz Bilgisi Ekranı (SettingsScreen):**
  - Kart bilgileri (Durum, Son Görülme, WiFi RSSI, Uptime, Firmware) tür dönüşümü hatalarından arındırıldı, canlı renkler ve doğru metinlerle gösterilmesi sağlandı.
- **Sistem Düzeyinde Sesli Bildirimler (Local Notifications):**
  - Android 13+ için eksik olan `requestNotificationsPermission()` çağrısı eklendi.
  - Bildirim kanalı `Importance.max` ve `Priority.high` olarak ayarlandı, sistem sesi (`playSound: true`) ve titreşim etkinleştirildi.
  - 'Bildirimi Test Et' tıklandığında hem doğrudan işletim sisteminin bildirim çekmecesine sesli ve açılır (heads-up) bildirim fırlatan `showLocalAlert()` mekanizması kuruldu hem de Firebase RTDB'ye test kaydı yazıldı.
