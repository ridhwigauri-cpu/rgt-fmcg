# Android build + Play Store par publish karna

App: `app/` (Flutter). Package: `in.rgt.rgt_smart_choice`.

---

## 1. Laptop par setup

| Chahiye | Version |
|---|---|
| Flutter SDK | 3.35+ (tested 3.50.1 / Dart 3.14) |
| Android Studio | latest (SDK 36 + Build Tools) |
| JDK | 17 |

```bash
cd app
flutter --version
flutter pub get        # pehli baar (internet chahiye)
flutter analyze        # 0 issues aana chahiye
flutter run            # phone/emulator par test
```

> Emulator se laptop ka backend use karna ho to Server URL me `http://10.0.2.2:8000` daalein.

---

## 2. API URL set karein (release build se pehle)

`lib/core/api.dart`:

```dart
const String kDefaultBaseUrl = 'https://<aapka-api>.execute-api.ap-south-1.amazonaws.com';
```

(User login screen se bhi badal sakta hai, lekin release build me default set karna best hai.)

---

## 3. Logo, app icon aur splash (pehle se laga hua hai)

RGT logo app me integrate hai — kuch karne ki zaroorat nahi:

| Kahan | File |
|---|---|
| Login screen, app bar, tablet rail | `assets/logo_mark.png` (cart mark) |
| Full logo (agar chahiye) | `assets/logo.png`, `assets/logo_white.png` |
| Android launcher icon (48–192 px) | `android/app/src/main/res/mipmap-*/ic_launcher.png` |
| Android splash | `android/app/src/main/res/drawable-nodpi/splash_logo.png` + `launch_background.xml` |
| iOS app icon (19 sizes) | `ios/Runner/Assets.xcassets/AppIcon.appiconset/` |
| iOS launch screen | `ios/Runner/Assets.xcassets/LaunchImage.imageset/` |
| Play Store 512×512 | `store/play-store-icon-512.png` |

Naya logo aaye to: `assets/` ki files badal dein aur `python tools/make_icons.py` chalayein
(saare icon sizes apne aap ban jayenge). Naam badalna ho to
`android/app/src/main/AndroidManifest.xml` → `android:label`.

**Theme:** navy `#1B2A5B` + blue `#1E77B4` (logo se match) — `lib/core/theme.dart` me.

---

## 4. Upload key (keystore) banayein — sirf ek baar

```bash
keytool -genkey -v -keystore ~/rgt-upload.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Password yaad rakhein aur `~/rgt-upload.jks` ka **backup** rakhein.
Ye file kho gayi to Play Store par app update nahi kar payenge.

`android/key.properties` banayein (ye file git me nahi jati):

```properties
storePassword=<keystore password>
keyPassword=<key password>
keyAlias=upload
storeFile=/home/<user>/rgt-upload.jks
```

Build script (`android/app/build.gradle.kts`) pehle se ready hai — `key.properties` milte hi
release build usi key se sign hoti hai, warna debug key se (local testing).

---

## 5. Release build

**Play Store ke liye AAB:**
```bash
flutter build appbundle --release
# output: build/app/outputs/bundle/release/app-release.aab
```

**Direct install / testing APK:**
```bash
flutter build apk --release --split-per-abi
# build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

Version badhane ke liye `pubspec.yaml`:
```yaml
version: 1.0.1+2      # 1.0.1 = versionName, 2 = versionCode (har upload par +1)
```

---

## 6. Play Console par upload

1. [play.google.com/console](https://play.google.com/console) → **Create app**
   - App name: `RGT The Smart Choice`
   - Default language: English (India) ya Hindi
   - App / Free
2. **Internal testing** → Create new release → AAB upload karein
3. **App content** (sab bharna zaroori hai):
   - Privacy policy URL (zaroori — customer data + phone number collect hota hai)
   - Data safety form: Name, Phone number, Address, Purchase history — "collected, not shared"
   - Content rating questionnaire
   - Target audience 18+
4. **Store listing**: short description, full description, 2-8 screenshots, feature graphic (1024×500), icon 512×512
5. **Production** → Review ke liye submit (pehli baar 1-7 din lagte hain)

**Testers ko jaldi chahiye?** Internal testing ka link 100 testers tak turant kaam karta hai.

---

## 7. iOS (App Store)

1. Mac + Xcode 16+ chahiye
2. `cd app && flutter build ios --release`
3. Xcode → Runner target → Signing & Capabilities → Team select karein
   (Bundle ID: `in.rgt.rgtSmartChoice`)
4. App Store Connect → new app → TestFlight se test → review ke liye submit

---

## 8. Troubleshooting

| Problem | Fix |
|---|---|
| `flutter pub get` fail | Internet/proxy check karein, `flutter clean` phir dobara |
| App me "Server se connect nahi ho paya" | Server URL galat, ya backend band. Browser me `<url>/api/health` kholen |
| Login ke baad data nahi aata | Lambda ke CloudWatch logs dekhein (`/aws/lambda/rgt-smart-choice-api`) |
| Play Store: "App bundle signed with wrong key" | Wahi `key.properties` use karein jo pehli upload me tha |
| OTP screen par nahi dikh raha | Lambda me `RGT_OTP_DEMO=0` hai — asli SMS gateway lagayein ya `1` karein |
