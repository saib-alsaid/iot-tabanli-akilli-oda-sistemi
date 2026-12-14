/**
 * smart_room_esp8266.ino
 * ============================================================================
 * Proje: IoT Tabanlı Akıllı Oda İklim Kontrol Sistemi
 * Ders: Mühendislikte Tasarım Esasları (University Capstone Project)
 * ============================================================================
 * DONANIM BİLGİSİ:
 * - Kart: NodeMCU v2 / ESP-12E (ESP8266 @ 80/160MHz)
 * - DHT11 Sıcaklık ve Nem Sensörü: Pin D4 (GPIO2), 3.3V, 10k pull-up
 * - MQ-135 Hava Kalitesi / Gaz Sensörü: Pin A0 (Analog Giriş 0-3.3V)
 * - 2 Kanallı Röle Modülü (Aktif LOW):
 *     * IN1 (Fan): Pin D6 (GPIO12)
 *     * IN2 (Isıtıcı): Pin D7 (GPIO13)
 *     * VCC: VIN (5V harici veya USB beslemesi)
 *     * GND: GND
 * - 16x2 I2C LCD Ekran (0x27):
 *     * SDA: Pin D2 (GPIO4)
 *     * SCL: Pin D1 (GPIO5)
 *     * VCC: VIN (5V) veya 3.3V
 * 
 * KÜTÜPHANE SÜRÜMLERİ (Varsayılan):
 * - ESP8266 Core: v3.1.2
 * - Firebase ESP Client (Mobizt): v4.4.14
 * - DHT sensor library (Adafruit): v1.4.6
 * - Adafruit Unified Sensor: v1.1.14
 * - LiquidCrystal_I2C (Frank de Brabander): v1.1.4
 * - ArduinoJson: v7.0.4
 * 
 * BİLDİRİM / DERLEME NOTU:
 * Bu kod bu ortamda doğrudan donanım üzerinde derlenmemiştir (no local Arduino-cli).
 * Kodu Arduino IDE veya PlatformIO ortamına aktarırken secrets.h dosyasını oluşturup
 * gerçek Wi-Fi ve Firebase bilgilerinizi giriniz.
 * ============================================================================
 */

#include <ESP8266WiFi.h>
#include <Firebase_ESP_Client.h>
#include <Wire.h>
#include <LiquidCrystal_I2C.h>
#include <DHT.h>
#include <ArduinoJson.h>

// Token helper ve RTDB helper Mobizt kütüphanesi
#include <addons/TokenHelper.h>
#include <addons/RTDBHelper.h>

// Kimlik bilgileri
#if __has_include("secrets.h")
  #include "secrets.h"
#else
  #include "secrets.example.h"
  #warning "secrets.h bulunamadi, secrets.example.h yer tutuculari kullaniliyor!"
#endif

// ============================================================================
// DONANIM PİN TANIMLARI
// ============================================================================
#define PIN_DHT           D4  // GPIO2
#define PIN_FAN_RELAY     D6  // GPIO12 (Aktif LOW)
#define PIN_HEATER_RELAY  D7  // GPIO13 (Aktif LOW)
#define PIN_MQ135         A0  // Analog Giriş

#define DHTTYPE           DHT11
#define FW_VERSION        "1.0.0"

// Röle mantığı (Active LOW)
#define RELAY_ON          LOW
#define RELAY_OFF         HIGH

// Güvenlik sınırları (Firmware içinde sert kodlanmış, uygulama aşamaz)
#define HARD_SAFETY_MAX_TEMP  35.0f // Isıtıcı bu derecenin üstünde KESİNLİKLE açılamaz

// ============================================================================
// GLOBAL NESNELER VE DEĞİŞKENLER
// ============================================================================
DHT dht(PIN_DHT, DHTTYPE);
LiquidCrystal_I2C lcd(0x27, 16, 2);

// Firebase nesneleri
FirebaseData fbdoStreamCmd;
FirebaseData fbdoStreamSet;
FirebaseData fbdoData;
FirebaseAuth auth;
FirebaseConfig config;

// Sistem Durumu
struct SystemSensors {
  float temperature = 0.0f;
  float humidity = 0.0f;
  float gasRaw = 0.0f;
  int airQualityIndex = 0;
  bool fanRunning = false;
  bool heaterRunning = false;
  unsigned long timestamp = 0;
  int wifiRssi = 0;
  unsigned long uptimeSeconds = 0;
  String lastCommandAck = "NONE";
  unsigned long commandLatencyMs = 0;
} currentSensors;

// Ayarlar yapısı (smart_room/{OWNER_UID}/settings yolundan senkronize edilir)
struct Settings {
  bool autoMode = true;
  bool autoFan = true;
  bool autoHeater = true;
  float targetTemp = 22.0f;
  float minTemp = 18.0f;
  float maxTemp = 30.0f;
  float hysteresis = 0.5f;
  float minHumidity = 40.0f;
  float maxHumidity = 60.0f;
  float gasAlertThreshold = 70.0f;
  int heaterMaxRuntimeMinutes = 120;
  int heaterCooldownMinutes = 30;
  int offlineTimeoutSeconds = 60;
  float heaterPowerW = 1500.0f;
  float fanPowerW = 50.0f;
  float electricityPriceTLPerKwh = 2.5f;
} settings;

// Manuel komutlar
bool manualFanCmd = false;
bool manualHeaterCmd = false;
unsigned long lastCmdReceivedTime = 0;

// Zamanlayıcılar (millis() tabanlı)
unsigned long lastSensorPublishTime = 0;
const unsigned long SENSOR_PUBLISH_INTERVAL = 5000; // 5 saniye

unsigned long lastHistoryAppendTime = 0;
const unsigned long HISTORY_APPEND_INTERVAL = 60000; // 60 saniye

unsigned long lastLcdUpdateTime = 0;
const unsigned long LCD_UPDATE_INTERVAL = 2000; // 2 saniye

unsigned long lastFirebaseCheckTime = 0;
const unsigned long FIREBASE_CHECK_INTERVAL = 10000;

// Güvenlik Takibi
unsigned long heaterStartTime = 0;
bool heaterInCooldown = false;
unsigned long heaterCooldownStartTime = 0;
unsigned long lastValidDataReceivedTime = 0;

// Olay Geçiş Bayrakları (Yalnızca durum geçişlerinde bildirim göndermek için)
bool wasTempHigh = false;
bool wasTempLow = false;
bool wasHumidityHigh = false;
bool wasHumidityLow = false;
bool wasGasHigh = false;

// ============================================================================
// YARDIMCI FONKSİYONLAR & PROTOKOL
// ============================================================================

void applyRelays(bool fanOn, bool heaterOn) {
  // GÜVENLİK KİLİDİ 1: Fan ve Isıtıcı ASLA aynı anda AÇIK olamaz!
  if (fanOn && heaterOn) {
    Serial.println(F("[GUVENLIK] Donanim kilitlendi! Fan ve Isitici ayni anda acilamaz. Isitici kapatildi."));
    heaterOn = false;
  }

  // GÜVENLİK KİLİDİ 2: Isıtıcı donanım güvenlik sınırı (35°C) kontrolü
  if (heaterOn && (isnan(currentSensors.temperature) || currentSensors.temperature >= HARD_SAFETY_MAX_TEMP)) {
    Serial.println(F("[GUVENLIK] Isitici guvenlik limiti (35C) veya gecersiz sensor nedeniyle engellendi!"));
    heaterOn = false;
  }

  // GÜVENLİK KİLİDİ 3: Isıtıcı maksimum çalışma süresi & soğuma periyodu kontrolü
  if (heaterOn) {
    if (heaterInCooldown) {
      unsigned long elapsedCooldown = (millis() - heaterCooldownStartTime) / 60000;
      if (elapsedCooldown < (unsigned long)settings.heaterCooldownMinutes) {
        Serial.println(F("[GUVENLIK] Isitici soguma surecinde, acilamaz!"));
        heaterOn = false;
      } else {
        heaterInCooldown = false;
      }
    } else {
      if (currentSensors.heaterRunning) {
        unsigned long runningMin = (millis() - heaterStartTime) / 60000;
        if (runningMin >= (unsigned long)settings.heaterMaxRuntimeMinutes) {
          Serial.println(F("[GUVENLIK] Isitici maksimum calisma suresini asti! Kapatiliyor ve sogumaya aliniyor."));
          heaterOn = false;
          heaterInCooldown = true;
          heaterCooldownStartTime = millis();
          sendEvent("safetyLock", runningMin, "Isitici max calisma suresi asildi");
        }
      } else {
        heaterStartTime = millis();
      }
    }
  }

  // Röle çıkışlarını uygula (Active LOW)
  digitalWrite(PIN_FAN_RELAY, fanOn ? RELAY_ON : RELAY_OFF);
  digitalWrite(PIN_HEATER_RELAY, heaterOn ? RELAY_ON : RELAY_OFF);

  currentSensors.fanRunning = fanOn;
  currentSensors.heaterRunning = heaterOn;
}

// Olay gönder (smart_room/{OWNER_UID}/events/{pushId})
void sendEvent(const char* type, float value, const char* message) {
  if (!Firebase.ready()) return;

  String path = String("smart_room/") + OWNER_UID + "/events";
  FirebaseJson eventJson;
  eventJson.set("type", type);
  eventJson.set("value", value);
  eventJson.set("message", message);
  eventJson.set("ts", (double)(millis())); // Firebase ServerValue veya epoch

  if (Firebase.RTDB.pushJSON(&fbdoData, path, &eventJson)) {
    Serial.printf("[EVENT] Olay basariyla gonderildi: %s (Deger: %.1f)\n", type, value);
  } else {
    Serial.printf("[EVENT HATA] Olay gonderilemedi: %s\n", fbdoData.errorReason().c_str());
  }
}

// Hava kalitesi hesaplama (MQ-135)
void readAirQuality() {
  int raw = analogRead(PIN_MQ135);
  currentSensors.gasRaw = (float)raw;

  // NodeMCU A0 (0-1023 ADC girişi)
  // Gerilim: (ADC / 1023.0) * 3.3V * Bölücü Oranı
  float voltage = ((float)raw / 1023.0f) * 3.3f * MQ135_DIVIDER_RATIO;
  if (voltage > 3.3f) voltage = 3.3f;

  // Göreceli indeks 0-100 (Temiz hava = düşük ADC, Kirlilik/Gaz = yüksek ADC)
  int index = (int)((voltage / 3.3f) * 100.0f);
  if (index < 0) index = 0;
  if (index > 100) index = 100;
  currentSensors.airQualityIndex = index;
}

// Sensörleri oku ve güvenlik kurallarını kontrol et
void readSensors() {
  float h = dht.readHumidity();
  float t = dht.readTemperature();

  if (isnan(h) || isnan(t)) {
    Serial.println(F("[UYARI] DHT11 sensor verisi okunamadi!"));
    // Sensör arızasında emniyet için ısıtıcı derhal kapatılır
    if (currentSensors.heaterRunning) {
      applyRelays(currentSensors.fanRunning, false);
    }
  } else {
    currentSensors.temperature = t;
    currentSensors.humidity = h;
  }

  readAirQuality();
  currentSensors.wifiRssi = WiFi.RSSI();
  currentSensors.uptimeSeconds = millis() / 1000;
}

// Otomatik İklim Kontrol Algoritması
void evaluateAutoLogic() {
  if (!settings.autoMode) {
    // Manuel kontrol modu
    applyRelays(manualFanCmd, manualHeaterCmd);
    return;
  }

  float t = currentSensors.temperature;
  float h = currentSensors.humidity;
  int aqi = currentSensors.airQualityIndex;

  if (isnan(t) || isnan(h)) return;

  bool targetFan = currentSensors.fanRunning;
  bool targetHeater = currentSensors.heaterRunning;

  // Sıcaklık bazlı kontrol (Histerezisli)
  if (settings.autoHeater) {
    if (t < (settings.minTemp - settings.hysteresis)) {
      targetHeater = true;
      targetFan = false; // Interlock
    } else if (t >= settings.targetTemp) {
      targetHeater = false;
    }
  }

  if (settings.autoFan) {
    if (t > (settings.maxTemp + settings.hysteresis)) {
      targetFan = true;
      targetHeater = false; // Interlock
    } else if (t <= settings.targetTemp && h <= settings.maxHumidity) {
      targetFan = false;
    }
  }

  // Nem bazlı fan desteği
  if (settings.autoFan && h > settings.maxHumidity) {
    targetFan = true;
    targetHeater = false;
  }

  // Hava kalitesi aşımı durumunda fan devreye girer
  if (settings.autoFan && aqi > settings.gasAlertThreshold) {
    targetFan = true;
    targetHeater = false;
  }

  applyRelays(targetFan, targetHeater);

  // Olay Geçişleri Kontrolü (Yalnızca durum değişiminde)
  if (t > settings.maxTemp && !wasTempHigh) {
    sendEvent("tempHigh", t, "Sicaklik esigi asildi");
    wasTempHigh = true;
  } else if (t <= settings.maxTemp && wasTempHigh) {
    wasTempHigh = false;
  }

  if (t < settings.minTemp && !wasTempLow) {
    sendEvent("tempLow", t, "Sicaklik esik altina dustu");
    wasTempLow = true;
  } else if (t >= settings.minTemp && wasTempLow) {
    wasTempLow = false;
  }

  if (h > settings.maxHumidity && !wasHumidityHigh) {
    sendEvent("humidityHigh", h, "Nem esigi asildi");
    wasHumidityHigh = true;
  } else if (h <= settings.maxHumidity && wasHumidityHigh) {
    wasHumidityHigh = false;
  }

  if (h < settings.minHumidity && !wasHumidityLow) {
    sendEvent("humidityLow", h, "Nem esik altina dustu");
    wasHumidityLow = true;
  } else if (h >= settings.minHumidity && wasHumidityLow) {
    wasHumidityLow = false;
  }

  if (aqi > settings.gasAlertThreshold && !wasGasHigh) {
    sendEvent("gasHigh", aqi, "Hava kalitesi esigi asildi");
    wasGasHigh = true;
  } else if (aqi <= settings.gasAlertThreshold && wasGasHigh) {
    wasGasHigh = false;
  }
}

// LCD Ekran Güncelleme
void updateLcd() {
  lcd.clear();
  // Satır 1: "T:24.5C H:52% Q:42"
  lcd.setCursor(0, 0);
  lcd.printf("T:%.1fC H:%.0f%% Q:%d", currentSensors.temperature, currentSensors.humidity, currentSensors.airQualityIndex);

  // Satır 2: "F:ACIK I:KPL WiFi"
  lcd.setCursor(0, 1);
  String fStr = currentSensors.fanRunning ? "F:1" : "F:0";
  String hStr = currentSensors.heaterRunning ? "I:1" : "I:0";
  String wStr = (WiFi.status() == WL_CONNECTED) ? "ON" : "OFF";
  String mStr = settings.autoMode ? "A" : "M";

  lcd.printf("%s %s [%s] W:%s", fStr.c_str(), hStr.c_str(), mStr.c_str(), wStr.c_str());
}

// Sensör Verilerini RTDB'ye Yayınla (smart_room/{OWNER_UID}/sensors)
void publishSensors() {
  if (!Firebase.ready()) return;

  String path = String("smart_room/") + OWNER_UID + "/sensors";

  FirebaseJson json;
  json.set("temperature", currentSensors.temperature);
  json.set("humidity", currentSensors.humidity);
  json.set("gas", currentSensors.gasRaw);
  json.set("airQualityIndex", currentSensors.airQualityIndex);
  json.set("fan", currentSensors.fanRunning ? 1 : 0);
  json.set("heater", currentSensors.heaterRunning ? 1 : 0);
  json.set("wifiRssi", currentSensors.wifiRssi);
  json.set("uptime", (int)currentSensors.uptimeSeconds);
  json.set("lastCommandAck", currentSensors.lastCommandAck);
  json.set("commandLatencyMs", (int)currentSensors.commandLatencyMs);
  json.set("fwVersion", FW_VERSION);
  json.set("timestamp", (double)millis()); // Host üzerinde timestamp senkronu

  if (Firebase.RTDB.setJSON(&fbdoData, path, &json)) {
    lastValidDataReceivedTime = millis();
  } else {
    Serial.printf("[RTDB HATA] sensors yayinlanamadi: %s\n", fbdoData.errorReason().c_str());
  }
}

// Geçmiş Verisi Ekle (smart_room/{OWNER_UID}/history) - Her 60s
void appendHistory() {
  if (!Firebase.ready()) return;

  String path = String("smart_room/") + OWNER_UID + "/history";

  FirebaseJson json;
  json.set("temperature", currentSensors.temperature);
  json.set("humidity", currentSensors.humidity);
  json.set("gas", currentSensors.gasRaw);
  json.set("airQualityIndex", currentSensors.airQualityIndex);
  json.set("fan", currentSensors.fanRunning ? 1 : 0);
  json.set("heater", currentSensors.heaterRunning ? 1 : 0);
  json.set("timestamp", (double)millis());

  Firebase.RTDB.pushJSON(&fbdoData, path, &json);
}

// Ayarları Firebase'den Çek (smart_room/{OWNER_UID}/settings)
void loadSettingsFromFirebase() {
  if (!Firebase.ready()) return;

  String path = String("smart_room/") + OWNER_UID + "/settings";
  Serial.println(F("[AYAR] Firebase'den ayarlar yukleniyor..."));

  if (Firebase.RTDB.getJSON(&fbdoData, path)) {
    FirebaseJsonData jsonData;
    FirebaseJson& json = fbdoData.jsonObject();

    if (json.get(jsonData, "autoMode")) settings.autoMode = jsonData.boolValue;
    if (json.get(jsonData, "autoFan")) settings.autoFan = jsonData.boolValue;
    if (json.get(jsonData, "autoHeater")) settings.autoHeater = jsonData.boolValue;
    if (json.get(jsonData, "targetTemp")) settings.targetTemp = jsonData.floatValue;
    if (json.get(jsonData, "minTemp")) settings.minTemp = jsonData.floatValue;
    if (json.get(jsonData, "maxTemp")) settings.maxTemp = jsonData.floatValue;
    if (json.get(jsonData, "hysteresis")) settings.hysteresis = jsonData.floatValue;
    if (json.get(jsonData, "minHumidity")) settings.minHumidity = jsonData.floatValue;
    if (json.get(jsonData, "maxHumidity")) settings.maxHumidity = jsonData.floatValue;
    if (json.get(jsonData, "gasAlertThreshold")) settings.gasAlertThreshold = jsonData.floatValue;
    if (json.get(jsonData, "heaterMaxRuntimeMinutes")) settings.heaterMaxRuntimeMinutes = jsonData.intValue;
    if (json.get(jsonData, "heaterCooldownMinutes")) settings.heaterCooldownMinutes = jsonData.intValue;
    if (json.get(jsonData, "offlineTimeoutSeconds")) settings.offlineTimeoutSeconds = jsonData.intValue;

    Serial.println(F("[AYAR] Ayarlar basariyla senkronize edildi."));
  } else {
    Serial.printf("[AYAR HATA] Ayarlar alinamadi: %s\n", fbdoData.errorReason().c_str());
  }
}

// RTDB Komut Akışı Geri Çağırma (Stream Callback)
void streamCallback(FirebaseStream data) {
  unsigned long now = millis();
  String path = data.dataPath();
  Serial.printf("[STREAM] Veri geldi -> Yol: %s, Tip: %s\n", path.c_str(), data.dataType().c_str());

  if (data.dataType() == "json") {
    FirebaseJson& json = data.jsonObject();
    FirebaseJsonData d;

    if (json.get(d, "fan")) {
      manualFanCmd = (d.intValue == 1);
    }
    if (json.get(d, "heater")) {
      manualHeaterCmd = (d.intValue == 1);
    }
  } else if (data.dataType() == "int") {
    if (path.indexOf("fan") >= 0) {
      manualFanCmd = (data.intData() == 1);
    } else if (path.indexOf("heater") >= 0) {
      manualHeaterCmd = (data.intData() == 1);
    }
  }

  currentSensors.commandLatencyMs = millis() - now;
  currentSensors.lastCommandAck = String("F:") + (manualFanCmd ? "1" : "0") + " H:" + (manualHeaterCmd ? "1" : "0");
  Serial.printf("[KOMUT ALINDI] Fan: %d, Isitici: %d (Gecikme: %lums)\n", manualFanCmd, manualHeaterCmd, currentSensors.commandLatencyMs);

  evaluateAutoLogic();
}

void streamTimeoutCallback(bool timeout) {
  if (timeout) {
    Serial.println(F("[STREAM] Akis zaman asimina ugradi, yeniden baslatiliyor..."));
  }
}

// ============================================================================
// ARDUINO KURULUM (SETUP)
// ============================================================================
void setup() {
  // GÜVENLİK KURALI: Röle pinleri HER ŞEYDEN ÖNCE HIGH (KAPALI) konuma getirilir!
  pinMode(PIN_FAN_RELAY, OUTPUT);
  pinMode(PIN_HEATER_RELAY, OUTPUT);
  digitalWrite(PIN_FAN_RELAY, RELAY_OFF);
  digitalWrite(PIN_HEATER_RELAY, RELAY_OFF);

  Serial.begin(115200);
  Serial.println();
  Serial.println(F("=================================================="));
  Serial.println(F("  Akilli Oda Iklim Kontrol Sistemi - NodeMCU"));
  Serial.printf(F("  Firmware Surumu: %s\n"), FW_VERSION);
  Serial.println(F("=================================================="));

  // LCD Kurulumu
  Wire.begin(D2, D1); // SDA = D2, SCL = D1
  lcd.init();
  lcd.backlight();
  lcd.setCursor(0, 0);
  lcd.print("Akilli Oda v1.0");
  lcd.setCursor(0, 1);
  lcd.print("Baslatiliyor...");

  // DHT Sensör Başlat
  dht.begin();

  // Wi-Fi Bağlantısı
  Serial.printf("[WIFI] %s agina baglaniliyor...\n", WIFI_SSID);
  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);

  int retries = 0;
  while (WiFi.status() != WL_CONNECTED && retries < 30) {
    delay(500);
    Serial.print(".");
    retries++;
  }
  Serial.println();

  if (WiFi.status() == WL_CONNECTED) {
    Serial.printf("[WIFI] Baglandi! IP Adresi: %s, RSSI: %d dBm\n", WiFi.localIP().toString().c_str(), WiFi.RSSI());
    lcd.setCursor(0, 1);
    lcd.print("WiFi Baglandi!  ");
  } else {
    Serial.println(F("[WIFI] Baglanti saglanamadi! Cevrimdisi modda devam ediliyor."));
    lcd.setCursor(0, 1);
    lcd.print("WiFi Hata!     ");
  }

  // Firebase Yapılandırması
  Serial.println(F("[FIREBASE] Baslatiliyor..."));
  config.api_key = FIREBASE_API_KEY;
  config.database_url = FIREBASE_DATABASE_URL;

  // Kart kimlik doğrulaması (board@akilli.com)
  auth.user.email = BOARD_EMAIL;
  auth.user.password = BOARD_PASSWORD;

  // Token durumu fonksiyon bağlama
  config.token_status_callback = tokenStatusCallback;

  // ESP8266 SSL tampon optimizasyonu
  fbdoStreamCmd.setBSSLBufferSize(1024, 1024);
  fbdoData.setBSSLBufferSize(1024, 1024);

  Firebase.begin(&config, &auth);
  Firebase.reconnectWiFi(true);

  // İlk ayarları çek
  if (WiFi.status() == WL_CONNECTED) {
    int authWait = 0;
    while (!Firebase.ready() && authWait < 20) {
      delay(500);
      authWait++;
    }

    if (Firebase.ready()) {
      Serial.println(F("[FIREBASE] Kimlik dogrulandi, hazir."));
      loadSettingsFromFirebase();

      // Komut akışını başlat (smart_room/{OWNER_UID}/commands)
      String cmdPath = String("smart_room/") + OWNER_UID + "/commands";
      if (!Firebase.RTDB.beginStream(&fbdoStreamCmd, cmdPath)) {
        Serial.printf("[STREAM HATA] Komut akisi baslatilamadi: %s\n", fbdoStreamCmd.errorReason().c_str());
      } else {
        Firebase.RTDB.setStreamCallback(&fbdoStreamCmd, streamCallback, streamTimeoutCallback);
        Serial.println(F("[STREAM] Komut dinleme baslatildi."));
      }
    }
  }

  lastValidDataReceivedTime = millis();
}

// ============================================================================
// ARDUINO ANA DÖNGÜ (LOOP)
// ============================================================================
void loop() {
  unsigned long now = millis();

  // 1. Firebase hazirlik ve stream bakimi
  if (WiFi.status() == WL_CONNECTED && Firebase.ready()) {
    Firebase.RTDB.readStream(&fbdoStreamCmd);
  }

  // 2. GÜVENLİK FAIL-SAFE KONTROLÜ:
  // Eğer Wi-Fi veya Firebase bağlantısı offlineTimeoutSeconds süresinden daha uzun süre
  // kesilirse emniyet için ISITICI DERHAL KAPATILIR!
  unsigned long offlineToleranceMs = (unsigned long)settings.offlineTimeoutSeconds * 1000;
  if ((WiFi.status() != WL_CONNECTED || !Firebase.ready()) && (now - lastValidDataReceivedTime > offlineToleranceMs)) {
    if (currentSensors.heaterRunning) {
      Serial.println(F("[FAIL-SAFE] Baglanti zaman asimi! Emniyet amaciyla isitici kapatildi."));
      applyRelays(currentSensors.fanRunning, false);
    }
  }

  // 3. Sensör okuma ve Otomatik Mantık Değerlendirme (Her 2.5s)
  static unsigned long lastLogicEval = 0;
  if (now - lastLogicEval >= 2500) {
    lastLogicEval = now;
    readSensors();
    evaluateAutoLogic();
  }

  // 4. Sensör Verilerini Firebase'e Gönderme (Her 5s)
  if (now - lastSensorPublishTime >= SENSOR_PUBLISH_INTERVAL) {
    lastSensorPublishTime = now;
    publishSensors();
  }

  // 5. Geçmiş Verisi Kaydetme (Her 60s)
  if (now - lastHistoryAppendTime >= HISTORY_APPEND_INTERVAL) {
    lastHistoryAppendTime = now;
    appendHistory();
  }

  // 6. LCD Güncelleme (Her 2s)
  if (now - lastLcdUpdateTime >= LCD_UPDATE_INTERVAL) {
    lastLcdUpdateTime = now;
    updateLcd();
  }

  // 7. Watchdog dostu kısa bekleme (asla bloklamaz)
  yield();
}
