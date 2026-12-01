# RGT The Smart Choice — Mobile App (Flutter) + Neon Backend (₹0)

RGT Consumer Products (OPC) Pvt Ltd ke wholesale + retail chain brand **RGT The Smart Choice** ka
mobile app: order, sale, stock, listing, offers, customer database aur customer ka khata (len-den) —
teen roles ke liye: **Customer**, **Sales Executive**, **Admin**.

- **App:** Flutter (Dart) — Android + iOS + tablet layout, Hinglish UI
- **Branding:** RGT logo integrated (app icon, splash, login, app bar), navy + blue theme
- **Backend:** Neon Function (TypeScript, Node.js 24) — API aapke Neon Postgres ke paas chalti hai, **kharcha ₹0**
- **Vikalp:** Python FastAPI backend (local testing / apna VPS) aur AWS Lambda template bhi saath hai
- **GitHub:** ek hi repo — push karte hi backend deploy + APK/AAB build (workflows ready hain)

```
rgt/
├── app/                 Flutter app (android/ + ios/ + lib/)
│   └── lib/
│       ├── core/        api client, models, session, theme, widgets
│       └── screens/     login, customer, team (exec/admin), shared
├── neon-backend/        ⭐ Neon Function (TypeScript) — ₹0 backend, SQL + tests
├── backend/             Python FastAPI (local testing / VPS / AWS Lambda)
├── infra/template.yaml  AWS SAM template (sirf agar AWS par shift karna ho)
├── .github/workflows/   GitHub Actions — backend deploy + Android build
├── app/store/           Play Store assets (512×512 icon, full logo)
├── docs/                github-setup.md, neon-deploy.md, aws-deploy.md, android-release.md
├── requirements.txt     local backend
└── requirements-lambda.txt
```

---

## 1. Kaun kya kar sakta hai

### Customer (mobile + OTP login)
- Product listing — category chips, search, stock, MRP vs rate
- Cart → offers apne aap lagte hain → order place
- My Orders — status tracking (Order mila → Confirm → Ready → Loaded → Delivered)
- Offers tab — chal rahe offers
- Account — khata: total kharida, jama, baki, approval pending entries
- GST invoice dekhna

### Sales Executive (username + password)
- Dashboard — aaj ki sale, target, naye order, low stock
- Order Box — Call & Confirm → Order Ready → Vehicle me Load → Delivered + Sale Update (stock auto kam)
- Loading Sheet — route-wise load list + item totals (copy/share)
- Listings — rate, stock, low-stock alert edit
- Customers — database, naya customer, khata entry (jama/udhaar)
- Collections — apni payment entries ka status
- Offers review

### Admin
- Dashboard — sale, target vs achieved, collection, outstanding, pending approvals
- Orders, Loading Sheet, Listings (add/edit/HSN/GST), Offers (create/edit)
- Customers + khata, opening balance, credit limit, GSTIN/state
- Payments — executive ki entry **approve / reject** (approve par hi account me credit)
- Reports — daily, sale register, stock verification
- Targets, Team & Logins (executive banao / block / password reset)
- Settings — company GSTIN, address, bank/UPI, invoice prefix, WhatsApp

---

## 2. Sabse pehle: backend chalayein (₹0)

### A. GitHub se auto deploy (recommended — ek baar setup)
👉 **[docs/github-setup.md](docs/github-setup.md)** — repo push, secrets, pehla deploy.

Setup ke baad:
- `main` par push → backend Neon Function par deploy + APK/AAB build
- Pull request → alag preview backend (apni branch + URL) + app build check
- Tag `v1.0.0` → GitHub Release me APK

Ek baar laptop se database banwana padta hai (workflow schema nahi banata):
```bash
cd neon-backend && npm install
neon auth login && neon link
npm run db:init && neon deploy
neon functions get api -o yaml     # invocation_url → repo variable API_BASE_URL me daalein
```

### B. Neon Function — manual deploy, kharcha zero
👉 **[docs/neon-deploy.md](docs/neon-deploy.md)** — 20 minute, card nahi chahiye.

Short version:
```bash
npm install -g neon@latest
cd neon-backend
npm install
neon auth login && neon link      # project + branch chunein
npm run db:init                   # schema + 34 products + demo data
neon deploy                       # function live
neon functions get api -o yaml    # invocation_url copy karein
```

Jo `invocation_url` mile (`https://...-api.compute.c-2.ap-southeast-1.aws.neon.tech`):
- App ke **login screen → "Server URL badlein"** me daalein, ya
- `app/lib/core/api.dart` me `kDefaultBaseUrl` badal dein (release build ke liye yahi karein)

### C. Local testing (laptop par, SQLite)
```bash
pip install -r requirements.txt
python -m uvicorn backend.main:app --host 0.0.0.0 --port 8000
```
- API: `http://localhost:8000` · Docs: `http://localhost:8000/docs`
- Demo logins: `admin/admin@123`, `ravi/exec@123`, customer `9810012345` (OTP screen par dikhega)

### D. AWS Lambda (sirf zaroorat padne par)
👉 **[docs/aws-deploy.md](docs/aws-deploy.md)** — RDS/Neon database, `sam deploy`, kharcha.

---

## 3. App build karein

```bash
cd app
flutter pub get
flutter analyze          # 0 issues
flutter run              # phone/emulator
flutter build appbundle --release   # Play Store ke liye
```

Signing, Play Console upload, iOS steps: 👉 **[docs/android-release.md](docs/android-release.md)**

---

## 4. Backend ke bare me

| Cheez | Detail |
|---|---|
| Primary backend | `neon-backend/` — TypeScript, Node.js 24, Hono router, Neon Function |
| Database | Neon Postgres (`DATABASE_URL` Neon khud inject karta hai) |
| Vikalp | `backend/` Python FastAPI (SQLite local / Postgres / AWS Lambda) |
| Auth | Admin/Executive: username+password · Customer: mobile + OTP |
| Session | Bearer token, 14 din |
| GST | Rate inclusive, CGST/SGST (intra-state) ya IGST (inter-state), invoice no delivery par |
| WhatsApp | wa.me link mode (default) ya Meta Cloud API auto-send |
| Test | `cd neon-backend && npm test` — poora order→delivery→payment flow |

**Ek hi API, do implementation:** `neon-backend` (TypeScript) aur `backend` (Python) same JSON
deti hain, isliye app dono ke saath chalti hai. Data same Postgres schema me hai.

### Database tayyar karna
```bash
# Neon Function ke saath
cd neon-backend && npm run db:init

# Python backend ke saath (Postgres ya SQLite)
export DATABASE_URL='postgresql://user:pass@host:5432/rgt?sslmode=require'
python backend/init_db.py
```

### API endpoints (short)
`/api/auth/*` login & OTP · `/api/products` listing · `/api/offers` · `/api/orders` + status/payment ·
`/api/customers` + ledger · `/api/payments` approve/reject · `/api/reports/*` (daily, sale-register,
stock, loading-sheet) · `/api/orders/{id}/invoice` · `/api/orders/{id}/notify` · `/api/settings` · `/api/users`

Function dono path samajhta hai: `/api/products` aur `/products`.

---

## 5. App ki technical baatein

- **State:** ek `AppSession` (ChangeNotifier) — token, user, cart. Koi heavy state package nahi.
- **Networking:** `dart:io` HttpClient (koi external package nahi) — app 100% dependency-free hai,
  isliye `flutter pub get` ke baad turant build hoti hai.
- **Token storage:** `rgt_smart_choice.json` (app ke home/temp folder me). Production me
  `flutter_secure_storage` use karna better hai — sirf `lib/core/session.dart` ka `LocalStore` badalna hoga.
- **Tablet layout:** 700px se chaudi screen par `NavigationRail`, phone par bottom navigation.
- **WhatsApp:** Cloud API token na ho to message copy hota hai (clipboard) — user WhatsApp me paste karta hai.
  Auto-send ke liye Lambda me `WHATSAPP_TOKEN` + `WHATSAPP_PHONE_ID` set karein.
- **Invoice PDF:** abhi screen par invoice dikhta hai (screenshot/print). PDF chahiye to
  `printing` + `pdf` package add karke `InvoiceScreen` ka data use kar lein.

---

## 6. Pehle din ke kaam (checklist)

1. Backend deploy karein, `init_db.py` chala kar data base banayein
2. App me Server URL daalein aur admin se login karein
3. **Settings** me company GSTIN, address, bank/UPI, invoice prefix bharein
4. **Listings** me apne asli rate/MRP/GST/HSN daalein (sample data hata dein)
5. **Team & Logins** me asli executives banayein, demo users block karein
6. `admin@123` / `exec@123` password badal dein
7. Customers ka data daalein (ya khud app se register karein — OTP se login hota hai)
8. Android ke liye `key.properties` + keystore banayein, Play Store par internal testing

---

## 7. Zyada chahiye to

- e-invoice / IRN, GSTR-1 export
- UPI payment gateway (Razorpay)
- Barcode/QR se stock entry
- Purchase (supplier) module
- Driver app / live tracking
- Multi-branch stock

© RGT Consumer Products (OPC) Pvt Ltd — RGT The Smart Choice
