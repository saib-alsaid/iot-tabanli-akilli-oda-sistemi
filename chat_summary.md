# IoT Tabanlı Akıllı Oda — Flutter + Firebase + ESP8266

## Full Project Chat Summary

\---

## 📋 Project Overview

**Project name:** IoT Tabanlı Akıllı Oda İklim Kontrol Sistemi  
**University:** İstanbul Gedik Üniversitesi — Bilgisayar Mühendisliği  
**Team:** Saib Alsaeid, Belal Emad Said Hassan Mohamed, Afaf Habib Alkhouli, Mawj Dhabyan Ahmed  
**Stack:** Flutter (Dart) · Firebase Realtime Database · Firebase Auth · ESP8266 Arduino

\---

## 🗂️ Project File Structure

```
lib/
├── main.dart                        # Firebase init + Auth Gate
├── models/
│   └── sensor\_data.dart             # SensorData + ClimateThresholds models
├── providers/
│   └── climate\_provider.dart        # State management (Provider)
├── services/
│   ├── auth\_service.dart            # Firebase Auth + Google Sign-In
│   ├── firebase\_service.dart        # RTDB + Firestore + FCM
│   └── esp\_firebase\_sketch.dart     # Arduino code (in comments)
├── screens/
│   ├── auth/
│   │   ├── login\_screen.dart        # Login screen
│   │   └── register\_screen.dart     # Register screen
│   ├── main\_shell.dart              # Bottom navigation
│   ├── home\_screen.dart             # Dashboard: gauge + fan + heater
│   ├── analytics\_screen.dart        # Charts + energy consumption
│   └── settings\_screen.dart        # Thresholds + Firebase config
└── widgets/
    ├── climate\_gauge.dart           # Animated temperature dial
    ├── device\_control\_card.dart     # Fan / Heater card
    ├── humidity\_card.dart           # Humidity card + ThresholdIndicator
    └── threshold\_indicator.dart     # Threshold status indicator
```

\---

## 🔥 Firebase Structure

### Realtime Database — RTDB URL

```
https://iot-tabanli-akilli-oda-sistemi-default-rtdb.firebaseio.com
```

### Data Paths

```
users/
  └── {uid}/
       ├── profile/          # name, email, provider, lastLogin, fcmToken
       └── settings/         # maxTemp, minTemp, maxHumidity, minHumidity, autoMode

smart\_room/
  └── {uid}/
       ├── sensors/          # temperature, humidity, fan, heater, gas, timestamp
       └── commands/         # fan (0/1), heater (0/1), updatedAt
```

### RTDB Security Rules

```json
{
  "rules": {
    "users": {
      "$uid": {
        ".read":  "$uid === auth.uid",
        ".write": "$uid === auth.uid"
      }
    },
    "smart\_room": {
      "$uid": {
        ".read":  "$uid === auth.uid",
        ".write": "$uid === auth.uid"
      }
    }
  }
}
```

\---

## 📱 Flutter App — Key Decisions \& Fixes

### pubspec.yaml (key dependencies)

```yaml
firebase\_core: ^3.3.0
firebase\_auth: ^5.1.4
firebase\_database: ^11.1.2
firebase\_messaging: ^15.0.4
cloud\_firestore: ^5.2.1
flutter\_local\_notifications: ^17.2.2
provider: ^6.1.2
google\_sign\_in: 6.2.1        # pinned — v7 has breaking API changes
fl\_chart: ^0.68.0
```

> ⚠️ `google\_sign\_in` is \*\*pinned to `6.2.1`\*\* (no `^`). Version 7 changed the entire API.

### Auth Service — Correct Google Sign-In (v6.2.1)

```dart
final \_google = GoogleSignIn();   // NOT GoogleSignIn.instance (v7 API)

Future<UserCredential?> signInWithGoogle() async {
  await \_google.signOut();                          // clear previous session
  final GoogleSignInAccount? googleUser = await \_google.signIn();   // opens picker
  if (googleUser == null) return null;
  final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
  final credential = GoogleAuthProvider.credential(
    idToken: googleAuth.idToken,
    accessToken: googleAuth.accessToken,
  );
  return await \_auth.signInWithCredential(credential);
}
```

> ❌ \*\*Do NOT add\*\* an `extension on GoogleSignInAuthentication` that overrides `accessToken` — it was causing `accessToken = null` always.

### Three Google Sign-In Bugs That Were Fixed

|Bug|Root Cause|Fix|
|-|-|-|
|`GoogleSignIn doesn't have unnamed constructor`|Used `GoogleSignIn.instance` (v7 API)|Use `GoogleSignIn()`|
|`signIn isn't defined`|Same v7 API issue|Use `\_google.signIn()`|
|`accessToken` always null|Extension at bottom of file overrode it|Remove the extension|

### Password Reset Fix

The original code swallowed errors silently. Fixed version:

* Pre-fills email field from login form
* Shows green success message on send
* Shows clear error in SnackBar on failure
* Loading spinner on button while sending

### Login/Register — Enter Key Navigation

```dart
// Email field → go to password
onFieldSubmitted: (\_) => FocusScope.of(context).requestFocus(\_passFocus),

// Password field → submit form
onFieldSubmitted: (\_) => \_signIn(),

// Register: Name → Email → Password → Confirm → submit
```

### Logout + Exit Menu Button

Added `\_UserMenuButton` widget next to the Live indicator in `home\_screen.dart`:

* **Çıkış Yap** → Firebase `signOut()` with confirmation dialog
* **Uygulamayı Kapat** → `SystemNavigator.pop()` with confirmation dialog

\---

## 🔌 Hardware — ESP8266 Wiring

### Pin Definitions

|Component|Pin|Notes|
|-|-|-|
|DHT11 DATA|D4 (GPIO2)|+ 10kΩ pull-up to 3.3V|
|DHT11 VCC|3.3V|NOT 5V|
|MQ-135 AOUT|A0|0–3.3V only|
|Relay IN1 (Fan)|D6 (GPIO12)|Active LOW|
|Relay IN2 (Heater)|D7 (GPIO13)|Active LOW|
|Relay VCC|VIN (5V)||
|LCD SDA/SCL|D2/D1|I2C address 0x27|

### Heater Circuit (220V AC)

```
220V Live → AC Relay COM → Relay NO → Rezistans Heater → 220V Neutral
                ↑
        D7 (GPIO13) controls relay coil
        Seramik klemens for all AC connections
```

> ⚠️ Safety interlock in firmware: fan and heater cannot run simultaneously.

\---

## 🤖 Arduino Sketch — Key Configuration

File: `smart\_room\_esp8266\_fixed.ino`

```cpp
#define WIFI\_SSID          "YourNetwork"
#define WIFI\_PASSWORD      "YourPassword"
#define FIREBASE\_API\_KEY   "AIzaSy..."          // Project Settings → Web API Key
#define FIREBASE\_DATABASE\_URL "https://iot-tabanli-akilli-oda-sistemi-default-rtdb.firebaseio.com/"
#define USER\_EMAIL         "board@akilli.com"   // Dedicated board account
#define USER\_PASSWORD      "YOUR_BOARD_PASSWORD"
#define USER\_UID           "YOUR_BOARD_UID"
```

### Why a Dedicated Board Account?

Use a fake/test account (e.g. `board@akilli.com`) registered in the app. This avoids sharing personal credentials. Any valid Firebase Auth account works — the email does not need to be real.

### Firebase Paths Written by ESP8266

```cpp
// Sensor data (app reads this)
String SENSOR\_PATH = "smart\_room/" + String(USER\_UID) + "/sensors";

// Commands (app writes here, ESP reads)
String COMMAND\_PATH = "smart\_room/" + String(USER\_UID) + "/commands";
```

### Original Bug: Wrong Paths

```cpp
// ❌ OLD — app never reads from /Room/
Firebase.RTDB.setFloat(\&fbdo, "/Room/Temperature", t);
Firebase.RTDB.setFloat(\&fbdo, "/Room/Humidity", h);

// ✅ FIXED — matches what Flutter reads
Firebase.RTDB.setJSON(\&fbdo, SENSOR\_PATH.c\_str(), \&sensorJson);
```

### Required Arduino Libraries

|Library|Author|
|-|-|
|Firebase ESP Client|Mobizt|
|DHT sensor library|Adafruit|
|Adafruit Unified Sensor|Adafruit|
|ArduinoJson|Benoit Blanchon|
|LiquidCrystal\_I2C|(any compatible)|

### Serial Monitor — Expected Output

```
✅ Wi-Fi Connected! IP: 192.168.x.x
✅ Firebase Connected!
📤 Sent → T:24.5°C  H:58%  Gas:350  Fan:OFF  Heater:OFF
FAN ON  ← من التطبيق
```

\---

## 🔑 How to Get Firebase Credentials

### API Key

`Firebase Console → ⚙️ Project Settings → General → Web API Key`  
Looks like: `AIzaSy...` (your own Web API Key from Project Settings)

### SHA-1 for Google Sign-In (Android)

```bash
# Debug keystore
keytool -list -v \\
  -keystore \~/.android/debug.keystore \\
  -alias androiddebugkey \\
  -storepass android -keypass android

# Release APK
cd android \&\& ./gradlew signingReport
```

After adding SHA-1 in Firebase Console → **download new `google-services.json`** and replace `android/app/google-services.json`.

### After Any Firebase Change

```bash
flutter clean
flutter pub get
flutter run        # or flutter build apk
```

\---

## 🌐 Remote Collaboration (Two Locations)

Firebase acts as the cloud middleman — no need for hardware and app to be in the same place.

|You|Firebase Cloud|Your Friend|
|-|-|-|
|Flutter app on phone|Realtime Database 24/7|ESP8266 + Circuit|
|Sends commands|Stores \& syncs data|Sends sensor readings|

**What to send your friend:**

1. `smart\_room\_esp8266\_fixed.ino`
2. API Key
3. Database URL
4. Board account email + password

**Your friend changes only 2 lines** (Wi-Fi credentials) — everything else is pre-configured.

\---

## 📄 Academic Paper (BLM310)

File: `BLM310\_Akilli\_Oda\_Final.docx`

### 15 References (All Real)

|#|Citation|Where Used in Text|
|-|-|-|
|\[1]|Bahga \& Madisetti, *Internet of Things: A Hands-On Approach*, 2014|IoT definition intro|
|\[2]|U.S. DOE Energy Saver Guide, 2022|Energy waste in HVAC|
|\[3]|Peffer et al., *Building and Environment*, 2011|10-30% energy saving claim|
|\[4]|Kodali et al., ICCCA 2016|Project goal citation|
|\[5]|Gubbi et al., *Future Generation CS*, 2013|Three-layer IoT architecture|
|\[6]|Espressif Technical Reference, 2020|ESP8266 selection justification|
|\[7]|Jain et al., *J. Applied Engineering*, 2018|DHT11 sensor|
|\[8]|Nagar \& Sharma, IJERT, 2020|MQ-135 sensor|
|\[9]|IEC 60947-4-1 Standard, 2018|AC relay + seramik klemens|
|\[10]|Kaur \& Singh, IJCA, 2018|Arduino firmware|
|\[11]|Patel \& Singh, 2020|Firebase RTDB integration|
|\[12]|Mobizt, Firebase ESP Client GitHub, 2023|Firebase ESP library|
|\[13]|Google Flutter Docs, 2024|Flutter framework|
|\[14]|Google Firebase Auth Docs, 2024|Authentication|
|\[15]|Zanella et al., *IEEE IoT Journal*, 2014|Closing energy efficiency note|

\---

## ✅ Final Checklist

* \[x] Flutter app built and running
* \[x] Firebase Auth (email/password) working
* \[x] Firebase Realtime Database connected
* \[x] User profile saved to RTDB on register/login
* \[x] Login/Register Enter-key navigation
* \[x] Password reset dialog (fixed — was silently failing)
* \[x] Logout + Exit menu button (Turkish labels)
* \[x] `google\_sign\_in` pinned to `6.2.1`
* \[x] Google Sign-In code fixed (removed `.instance` and bad extension)
* \[x] SHA-1 added to Firebase Console
* \[x] `google-services.json` updated after SHA-1 addition
* \[x] ESP8266 sketch with correct Firebase paths
* \[x] Board account (`board@akilli.com`) created in Firebase Auth
* \[x] UID `YOUR_BOARD_UID` in Arduino sketch
* \[x] AC heater circuit (rezistans + AC relay + seramik klemens) documented
* \[x] Academic paper with 15 real references generated as `.docx`

