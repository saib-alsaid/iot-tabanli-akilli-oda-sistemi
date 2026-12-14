# IoT Tabanlı Akıllı Oda İklim Kontrol Sistemi
## Smart Room IoT Climate Control System
**Ders / Course:** Mühendislikte Tasarım Esasları (University Engineering Design Capstone Project)  
**Platform:** Flutter (Mobile) + Firebase (RTDB, Auth, FCM, Cloud Functions) + ESP8266 NodeMCU (Firmware)

---

## 🇹🇷 Türkçe Dokümantasyon

### 1. Proje Özeti
Bu proje, oda sıcaklığı, bağıl nem ve hava kalitesi (MQ-135) değerlerini anlık olarak izleyen ve röleler üzerinden fan ve ısıtıcı elemanlarını histerezisli otomatik algoritmalarla kontrol eden uçtan uca bir IoT sistemidir. Sistem mobil uygulama, Firebase bulut altyapısı ve ESP8266 tabanlı gömülü donanımdan oluşur.

### 2. Donanım Bağlantı Şeması (Wiring Table)
| Bileşen / Sensör | NodeMCU Pini | GPIO | Besleme | Notlar / Açıklama |
|---|---|---|---|---|
| **DHT11 Veri (DATA)** | `D4` | GPIO2 | 3.3V | 10k pull-up direnci (modüllerde dahili olabilir) |
| **MQ-135 Analog Çıkış** | `A0` | A0 | 5V / 3.3V | 10k/10k gerilim bölücü ile max 3.3V (Bölücü Oranı: 2.0) |
| **Röle IN1 (Fan Kontrolü)** | `D6` | GPIO12 | VIN (5V) | Aktif LOW (LOW = AÇIK, HIGH = KAPALI) |
| **Röle IN2 (Isıtıcı)** | `D7` | GPIO13 | VIN (5V) | Aktif LOW (LOW = AÇIK, HIGH = KAPALI) |
| **LCD 16x2 I2C (SDA)** | `D2` | GPIO4 | 5V / 3.3V | Adres: `0x27` |
| **LCD 16x2 I2C (SCL)** | `D1` | GPIO5 | 5V / 3.3V | Adres: `0x27` |
| **Ortak Toprak (GND)** | `GND` | - | 0V | Tüm bileşenlerin toprak hatları birleştirilmelidir |

> ⚠️ **Önemli Güvenlik Kuralları (Firmware):**
> 1. Donanım başlarken tüm röleler KAPALI (`HIGH`) konuma getirilir.
> 2. Fan ve ısıtıcı donanımsal ve yazılımsal kilitle (interlock) ASLA aynı anda çalışamaz.
> 3. Oda sıcaklığı 35°C (sert güvenlik sınırı) üzerine çıkarsa ısıtıcı zorla kapatılır.
> 4. Wi-Fi veya Firebase bağlantısı kesilirse `offlineTimeoutSeconds` (varsayılan 60 sn) sonrasında ısıtıcı emniyet için derhal kapatılır.

---

### 3. Kurulum ve Başlatma Adımları

#### A) Firebase Hazırlığı
1. Firebase Console üzerinde `iot-tabanli-akilli-oda-sistemi` projesine gidin.
2. **Authentication:**
   - E-posta/Şifre sağlayıcısını etkinleştirin.
   - Donanım kartı için bir hesap oluşturun: `board@akilli.com` ve şifre belirleyin.
   - Kişisel kullanıcınız için bir hesap oluşturun veya Google Sign-In kullanın. Kişisel UID değerinizi not edin (`OWNER_UID`).
3. **Database Rules ve Functions Dağıtımı:**
   ```bash
   # Veritabanı kurallarını dağıtın
   firebase deploy --only database

   # Cloud Functions ve zamanlayıcıyı dağıtın (Blaze Planı gereklidir)
   firebase deploy --only functions
   ```
   > ℹ️ *Not:* Arka plan FCM bildirimleri ve dakikalık çevrimdışı kontrol cron'u Firebase Cloud Functions v2 kullanır ve Google Cloud Blaze (Kullandıkça Öde) planı gerektirir.

#### B) ESP8266 Yazılımı (Firmware)
1. `firmware/secrets.example.h` dosyasını kopyalayıp `firmware/secrets.h` olarak kaydedin.
2. `secrets.h` içine Wi-Fi SSID/Şifrenizi, Firebase API Anahtarınızı, `board@akilli.com` şifresini ve mobil uygulamada kullanacağınız `OWNER_UID` değerinizi girin.
3. Arduino IDE veya PlatformIO ile `firmware/smart_room_esp8266.ino` dosyasını NodeMCU kartınıza yükleyin.

#### C) Flutter Mobil Uygulama
1. Bağımlılıkları yükleyin:
   ```bash
   flutter pub get
   ```
2. Kod analizini çalıştırın:
   ```bash
   flutter analyze
   ```
3. Uygulamayı derleyin ve başlatın:
   ```bash
   # Hata ayıklama APK'sı derleme
   flutter build apk --debug

   # Cihazda veya emülatörde çalıştırma
   flutter run
   ```
4. Uygulamaya kişisel hesabınızla giriş yapın.
5. **Ayarlar > Cihaz Bilgisi & Eşleme** bölümünden donanım kartının UID değerini (`board@akilli.com` hesabının UID'si) girip **"Cihazı Eşle"** butonuna basarak eşleme işlemini tamamlayın.

#### D) Bu Depoyu Klonlayanlar İçin Yerel Yapılandırma (Public Repo Notu)
Bu genel depoda gerçek Firebase/Google kimlik bilgileri **bilerek yer almaz** (sadece yer tutucular vardır). Derlemeden önce kendi yerel dosyalarınızı üretip doldurun:
1. `flutterfire configure --project=iot-tabanli-akilli-oda-sistemi` çalıştırın (veya kendi projenizi seçin). Bu komut `lib/firebase_options.dart` ve `android/app/google-services.json` dosyalarını üretir; ikisi de `.gitignore` içindedir ve **asla commit edilmez**. Şablon: `lib/firebase_options.example.dart`.
2. Yer tutucuları kendi değerlerinizle doldurun: `lib/services/auth_service.dart` içindeki `serverClientId`; web kullanacaksanız ayrıca `web/index.html` (`google-signin-client_id`) ve `web/firebase-messaging-sw.js` (`apiKey`/`appId`).
3. Firmware için `firmware/secrets.example.h` dosyasını `firmware/secrets.h` olarak kopyalayıp doldurun (asla commit etmeyin).
4. Ardından yukarıdaki adımlarla devam edin: `flutter pub get` → `flutter run`.

---

## 🇬🇧 English Documentation

### 1. Project Overview
This project is an end-to-end IoT climate control solution that monitors ambient temperature, relative humidity, and air quality (MQ-135), providing automated relay control for fan and heater appliances using hysteresis logic. It comprises a modern Flutter mobile app, Firebase backend (Realtime Database, Authentication, FCM, Cloud Functions), and an ESP8266 NodeMCU microcontroller.

### 2. Hardware Wiring Table
| Component / Sensor | NodeMCU Pin | GPIO | Power | Notes |
|---|---|---|---|---|
| **DHT11 Data** | `D4` | GPIO2 | 3.3V | 10k pull-up resistor |
| **MQ-135 Analog Out** | `A0` | A0 | 5V / 3.3V | Max 3.3V via voltage divider (Ratio: 2.0) |
| **Relay IN1 (Fan)** | `D6` | GPIO12 | VIN (5V) | Active LOW (LOW = ON, HIGH = OFF) |
| **Relay IN2 (Heater)** | `D7` | GPIO13 | VIN (5V) | Active LOW (LOW = ON, HIGH = OFF) |
| **LCD 16x2 I2C (SDA)** | `D2` | GPIO4 | 5V / 3.3V | Address: `0x27` |
| **LCD 16x2 I2C (SCL)** | `D1` | GPIO5 | 5V / 3.3V | Address: `0x27` |
| **Ground (GND)** | `GND` | - | 0V | Common ground across all components |

### 3. Setup Instructions
1. **Firebase Deployment:**
   ```bash
   firebase deploy --only database
   firebase deploy --only functions
   ```
2. **Firmware:** Copy `firmware/secrets.example.h` to `firmware/secrets.h`, populate credentials, and flash `firmware/smart_room_esp8266.ino`.
3. **Mobile App:** Run `flutter pub get` and `flutter run`. Pair the board UID via **Settings > Cihaz Eşle**.

> **Note for cloners (public repo):** This repo intentionally contains placeholders only — no real Firebase/Google credentials. Before building, run `flutterfire configure --project=iot-tabanli-akilli-oda-sistemi` to regenerate `lib/firebase_options.dart` and `android/app/google-services.json` (both git-ignored; see `lib/firebase_options.example.dart`), fill the Google client-id placeholders in `lib/services/auth_service.dart` (and the web files if you target web), and create `firmware/secrets.h` from `firmware/secrets.example.h`. Never commit real keys or passwords.
