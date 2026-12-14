/**
 * secrets.example.h
 * IoT Tabanlı Akıllı Oda İklim Kontrol Sistemi
 * 
 * TALİMATLAR:
 * 1. Bu dosyayı kopyalayıp aynı klasörde "secrets.h" olarak adlandırın.
 * 2. Aşağıdaki yer tutucuları kendi gerçek kimlik bilgilerinizle doldurun.
 * 3. secrets.h dosyası .gitignore içindedir, ASLA git deposuna eklenmez.
 */

#ifndef SECRETS_H
#define SECRETS_H

// --- Wi-Fi Ağ Bilgileri ---
#define WIFI_SSID       "YOUR_WIFI_SSID"
#define WIFI_PASSWORD   "YOUR_WIFI_PASSWORD"

// --- Firebase Yapılandırması ---
// Firebase Console > Project Settings > Web API Key
#define FIREBASE_API_KEY        "YOUR_FIREBASE_API_KEY"

// Realtime Database URL (sonunda '/' bulunmalıdır)
#define FIREBASE_DATABASE_URL   "https://iot-tabanli-akilli-oda-sistemi-default-rtdb.firebaseio.com/"

// --- Kart Kimlik Doğrulama Bilgileri ---
// Firebase Authentication konsolunda oluşturulan kart hesabı
#define BOARD_EMAIL     "board@akilli.com"
#define BOARD_PASSWORD  "YOUR_BOARD_PASSWORD"

// --- Sistem Sahibi UID ---
// Mobil uygulamaya giriş yapan kişisel kullanıcının Firebase UID değeri
// Firebase Console > Authentication > Users listesinden kopyalayabilirsiniz
#define OWNER_UID       "YOUR_PERSONAL_FIREBASE_UID"

// --- MQ-135 Gerilim Bölücü Oranı ---
// NodeMCU A0 pini doğrudan en fazla 3.3V ölçebilir (kart içi 220k/100k bölücü ile dahili 1.0V'a düşürülür).
// MQ-135 kartı 5V çıkış veriyorsa harici 10k/10k gerilim bölücü kullanılır ve oran 2.0f yapılır.
// AOUT doğrudan 3.3V pinden besleniyorsa 1.0f yapın.
#define MQ135_DIVIDER_RATIO 2.0f

#endif // SECRETS_H
