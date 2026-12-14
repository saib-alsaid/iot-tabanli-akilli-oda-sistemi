# Akıllı Oda Hızlı Test & Başlatma Kılavuzu (TESTING_QUICKSTART.md)

Bu rehber, sistemi sıfırdan kurup uçtan uca test etmek için adım adım izlenmesi gereken tek seferlik kurulum sırasını ve kesin değerleri içerir.

---

## 1. Firebase Konsolunda Kullanıcı Hesapları Oluşturma

Sistemde iki ayrı hesap rolü bulunmaktadır:
1. **Donanım Kart Hesabı (Board Account):**
   - E-posta: `board@akilli.com`
   - Şifre: Belirlediğiniz güçlü bir şifre (ör. `YOUR_BOARD_PASSWORD`)
   - Firebase Console > Authentication > Users listesinde bu kullanıcının **UID** değerini kopyalayın (Örn: `BOARD_UID = "AbC123XyZ..."`).
2. **Kişisel Sahip Hesabı (Owner Account):**
   - Kendi e-postanız ile kayıt olun veya Google Sign-In kullanın.
   - Firebase Console'dan kendi kullanıcınızın **UID** değerini kopyalayın (Örn: `OWNER_UID = "User789QwE..."`).

---

## 2. Firebase Kurallarını ve Cloud Functions'ı Dağıtma

Terminali açın ve proje kök dizininde (`C:\projects\iot_tabanli_akilli_oda_sistemi`) çalıştırın:

```bash
# 1. Realtime Database Güvenlik Kurallarını Dağıt
firebase deploy --only database

# 2. Cloud Functions & FCM Bildirim Servislerini Dağıt (Blaze Planı)
firebase deploy --only functions
```

---

## 3. Donanım (ESP8266 NodeMCU) Yapılandırma ve Yükleme

1. `firmware/secrets.example.h` dosyasını kopyalayarak `firmware/secrets.h` oluşturun:
   ```cpp
   #define WIFI_SSID       "Ev_veya_Hotspot_WiFi_Adi"
   #define WIFI_PASSWORD   "WiFi_Sifreniz"
   #define FIREBASE_API_KEY "Firebase_Web_API_Key"
   #define FIREBASE_DATABASE_URL "https://iot-tabanli-akilli-oda-sistemi-default-rtdb.firebaseio.com/"
   #define BOARD_EMAIL     "board@akilli.com"
   #define BOARD_PASSWORD  "YOUR_BOARD_PASSWORD"
   #define OWNER_UID       "Kisisel_Firebase_UID_Degeriniz"
   #define MQ135_DIVIDER_RATIO 2.0f
   ```
2. Arduino IDE'de **NodeMCU 1.0 (ESP-12E Module)** kartını seçin.
3. Gerekli kütüphaneleri (Firebase ESP Client, DHT sensor library, Adafruit Unified Sensor, LiquidCrystal_I2C, ArduinoJson) yükleyin.
4. `firmware/smart_room_esp8266.ino` dosyasını karta yükleyin.
5. Seri Port Monitörünü (115200 baud) açın ve `[WIFI] Baglandi!` ve `[STREAM] Komut dinleme baslatildi.` çıktılarını doğrulayın.

---

## 4. Mobil Uygulama Kurulumu ve Cihaz Eşleme (Pairing UX)

1. Mobil uygulamayı başlatın:
   ```bash
   flutter run
   ```
2. Kişisel hesabınızla giriş yapın.
3. Alt navigasyondan **Ayarlar** sekmesine gidin.
4. **CİHAZ BİLGİSİ & EŞLEME** kartına inin.
5. `board@akilli.com` hesabının UID değerini **Kart UID** kutucuğuna yapıştırın.
6. **"Cihazı Eşle"** butonuna basın.
   - Uygulama `devicePairing/{OWNER_UID}/{BOARD_UID} = true` kaydını yazacaktır.
   - Bu sayede donanım kartınız sadece sizin odanıza sensör yazma ve komut okuma yetkisi kazanır.

---

## 5. Uçtan Uca Doğrulama Test Adımları

### A. Canlı Sensör & Gösterge Testi
1. **Ana Panel** sekmesine dönün.
2. Sıcaklık göstergesi, nem çubuğu ve **Hava Kalitesi İndeksi** kartının canlı verilerle güncellendiğini teyit edin.
3. Sağ üstteki hap göstergenin yeşil **"Live"** olduğunu doğrulayın (freshness < 60s).

### B. Manuel Röle Komut Testi
1. Fan kartındaki anahtara dokunarak Fanı açın.
   - NodeMCU üzerindeki D6 rölesinin "tık" sesiyle çektiğini ve LCD ekranda `F:1` olduğunu gözlemleyin.
2. Isıtıcıyı açmayı deneyin.
   - **Interlock testi:** Isıtıcı açıldığında Fanın otomatik kapandığını doğrulayın.

### C. Arka Plan FCM Bildirim Testi (Uygulama Kapalıyken)
1. Mobil uygulamada **Ayarlar > Bildirimler** bölümüne gelin.
2. **"Bildirimi Test Et"** butonuna basın.
3. Uygulamayı **tamamen kapatın (Kill / Close app)**.
4. Telefon bildirim çubuğunda **"🧪 Akıllı Oda Bildirim Testi"** bildiriminin ses ve titreşimle belirdiğini doğrulayın.
5. Bildirime dokunduğunuzda uygulamanın açıldığını gözlemleyin.
