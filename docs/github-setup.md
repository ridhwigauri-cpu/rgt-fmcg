# GitHub setup — ek repo, do kaam (app build + backend deploy)

Is repo me app aur backend dono hain. GitHub par push karte hi:

| Trigger | Kya hota hai |
|---|---|
| `main` par push | **Backend** Neon Function par deploy + **Android** APK/AAB build (artifact me download) |
| Pull request | Alag **preview backend** (apni Neon branch + apna URL) + app build check, URL PR me comment |
| PR band | Preview branch + function automatically delete |
| Tag `v1.0.0` push | GitHub **Release** ban jata hai, APK usme attach |
| Manual "Backend smoke test" | Temporary branch par poora end-to-end test, phir branch delete |

Repo **private** rakh sakte hain — dono workflows private repo me chalte hain.

---

## 1. Repo banao aur push karein

```bash
cd rgt-smart-choice
git init
git add .
git commit -m "RGT The Smart Choice — app + Neon backend"
git branch -M main
git remote add origin https://github.com/<aapka-account>/rgt-smart-choice.git
git push -u origin main
```

GitHub par repo pehle se bana lein (private chalega, README/gitignore ke saath init na karein).

> `.env`, `key.properties`, `*.jks` pehle se `.gitignore` me hain — ye push nahi honge.

---

## 2. Secrets aur variables bharein

Repo → **Settings → Secrets and variables → Actions**

### Secrets (private rakhein)

| Naam | Kahan se milega | Zaroori? |
|---|---|---|
| `NEON_API_KEY` | Neon Console → Account settings → API keys → Create | **Haan** |
| `RGT_ADMIN_PASS` | aapka strong admin password | Haan (pehli setup) |
| `ANDROID_KEYSTORE_BASE64` | `base64 -w0 rgt-upload.jks` ka output | Play Store ke liye |
| `ANDROID_STORE_PASSWORD` | keystore banate waqt ka store password | Play Store ke liye |
| `ANDROID_KEY_PASSWORD` | key password | Play Store ke liye |
| `ANDROID_KEY_ALIAS` | `upload` | Play Store ke liye |
| `WHATSAPP_TOKEN` | Meta WhatsApp Cloud API | optional |
| `WHATSAPP_PHONE_ID` | Meta WhatsApp Cloud API | optional |

### Variables (public-safe)

| Naam | Value |
|---|---|
| `NEON_PROJECT_ID` | Neon Console → Project settings → Project ID (`br-...` nahi, project id) |
| `API_BASE_URL` | deploy ke baad mila function URL, jaise `https://br-xxx-api.compute.c-2.ap-southeast-1.aws.neon.tech` |
| `RGT_OTP_DEMO` | `1` (testing) ya `0` (asli SMS) |
| `WHATSAPP_PHONE_ID` | agar variable me rakhna ho (secret ki jagah) |

`API_BASE_URL` khaali ho to app default URL (`app/lib/core/api.dart` ka `kDefaultBaseUrl`) use karta hai —
app ke login screen se bhi badal sakte hain.

---

## 3. Pehli baar: database tayyar karein

Workflow function deploy karta hai, **schema nahi** banata (safe rehne ke liye).
Ek baar laptop se:

```bash
npm install -g neon@latest
cd neon-backend
npm install
neon auth login
neon link                     # apna project + main branch chunein
npm run db:init               # schema + 34 products + demo data
neon deploy                   # pehla manual deploy
neon functions get api -o yaml   # invocation_url copy karein
```

Wo URL `API_BASE_URL` variable me daal dein. Uske baad har push par deploy automatic.

---

## 4. Workflows kahan hain

```
.github/workflows/
├── backend-deploy.yml   Neon Function deploy (main + PR preview + cleanup)
├── android-build.yml    flutter analyze → APK + AAB → artifact / release
└── backend-test.yml     manual: temp Neon branch par npm test
```

### backend-deploy.yml
- `neon deploy --branch main --update-existing --allow-protected --no-env-pull`
- `neon.ts` padh kar `api` slug wali function deploy hoti hai
- Secrets (`RGT_ADMIN_PASS`, `WHATSAPP_*`) function ke environment variables ban jate hain
- Deploy ke baad URL GitHub Actions ke **Summary** me print hota hai

### android-build.yml
- Flutter 3.50.1 (stable), JDK 17
- `flutter analyze` — fail hone par build ruk jata hai
- `ANDROID_KEYSTORE_BASE64` ho to usi key se sign, warna debug key (testing APK)
- Artifacts: **rgt-apk** (arm64, armv7, x86_64) aur **rgt-aab** (Play Store ke liye)
- `v*` tag par GitHub Release + APK attach

### backend-test.yml
- Manual chalayein: Actions → Backend smoke test → Run workflow
- Temporary branch par schema + seed + poora API test, phir branch delete
- Production data ko chhoota nahi

---

## 5. Roz ka kaam

```bash
git checkout -b feature/payment-fix
# code change
git commit -am "payment fix"
git push -u origin feature/payment-fix
# PR kholen → preview backend URL comment me milega → app me test karein
# merge → main par deploy + naya APK build
```

Naya version release karna ho:

```bash
# app/pubspec.yaml me version badlein: 1.0.1+2
git tag v1.0.1
git push origin v1.0.1      # release + APK attach
```

---

## 6. Dhyan rakhne wali baatein

- **Private repo bhi chalta hai** — GitHub Actions private repo me normal run hote hain (monthly minutes limit ke andar).
- **Secrets kabhi code me na likhein.** Sirf Settings → Secrets me.
- **`NEON_PROJECT_ID` variable** galat ho to workflow fail hoga — Neon Console → Project settings se copy karein.
- **Pehli deploy** ke baad hi `API_BASE_URL` pata chalta hai, isliye pehle manual `neon deploy` karke URL nikaal lein (step 3).
- **Preview branch** ka database production se alag hota hai — PR me test karte waqt data dummy hota hai.
- Free plan limits (Actions minutes + Neon usage) ke andar rehne ke liye `concurrency` laga hai — purane runs cancel ho jate hain.
- Workflow me Neon CLI hamesha latest install hota hai (`npm install -g neon@latest`) kyunki functions commands jaldi badalte hain.
