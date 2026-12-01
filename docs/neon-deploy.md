# Backend ₹0 me chalayein — Neon Function (TypeScript)

Is folder me poora backend **Neon Function** ke roop me hai: API aapke Neon database ke
bilkul paas (same region) chalti hai, aur **free plan par kharcha ₹0** rehta hai.
Alag se koi server, Lambda ya hosting nahi chahiye.

```
neon-backend/
├── neon.ts              function ka config (slug: api)
├── src/
│   ├── index.ts         Neon entry — default export ka fetch()
│   ├── app.ts           saare API routes (Hono)
│   ├── db.ts            Postgres pool + transaction helper
│   ├── logic.ts         offers engine, GST, stock, khata, order workflow
│   ├── auth.ts          password (pbkdf2) + OTP + session token
│   ├── notify.ts        WhatsApp (wa.me link / Cloud API)
│   ├── dev.ts           local HTTP server (Neon CLI ke bina)
│   └── init-db.ts       schema + demo data
├── sql/00-schema.sql    Postgres schema
├── sql/01-seed.sql      34 products + demo customers/offers/settings
└── test/smoke.ts        end-to-end test (order → delivery → payment → reports)
```

Same API, same JSON — Flutter app ko kuch badalna nahi padta, bas Server URL naya daalna hai.

---

## 1. Neon project banao (free)

1. [neon.com](https://neon.com) par sign up karein (card ki zaroorat nahi)
2. **New Project** → Region me **AWS Asia Pacific (Singapore) `ap-southeast-1`** chunein
   — Neon Functions sirf 4 regions me chalti hain (Singapore, Frankfurt, Ohio, N. Virginia).
   India ke liye Singapore sabse paas hai.
3. Project ban jane par **Connect** se connection string copy karein:
   ```
   postgresql://neondb_owner:xxxx@ep-xxx-pooler.ap-southeast-1.aws.neon.tech/neondb?sslmode=require
   ```

---

## 2. Neon CLI + project link

```bash
npm install -g neon@latest        # Neon CLI
cd neon-backend
npm install                       # hono, pg, @neon/config
neon auth login                   # browser me sign-in
neon link                         # project + branch chunein (isse .env bhi ban jata hai)
```

`neon link` ke baad `.env` me `DATABASE_URL` aa jata hai.

---

## 3. Database tayyar karein

```bash
npm run db:init
```

Output:

```
Schema bana rahe hain…
  ✔ 00-schema.sql
Demo data daal rahe hain…
  ✔ 01-seed.sql
Database ready: { products: 34, users: 8, customers: 5 }
```

Ye 34 products, 5 demo customers, offers, settings aur admin/executive logins bana deta hai.
Demo data nahi chahiye to `sql/01-seed.sql` chhod dein — schema phir bhi ban jayega
(uske baad admin user manually banana hoga).

---

## 4. Local test (deploy se pehle)

```bash
npm run build
node dist/src/dev.js          # http://localhost:8787/api/health
npm test                      # poora end-to-end test
```

`npm test` order → confirm → ready → load → delivered → payment → approval → reports,
GST invoice, loading sheet, WhatsApp message — sab check karta hai.

---

## 5. Deploy

```bash
neon deploy
```

`neon.ts` padh kar `api` slug wali function deploy hoti hai. Status dekhne ke liye:

```bash
neon functions get api -o yaml
```

Output me `invocation_url` milega, jaise:

```
invocation_url: https://br-wispy-brook-a1b2c3d4-api.compute.c-2.ap-southeast-1.aws.neon.tech/
```

`status: completed` hone par function live hai. Test karein:

```bash
curl https://<invocation_url>/api/health
```

> Alag tarika: `neon functions deploy api --src src/index.ts`

---

## 6. App ko jodein

`app/lib/core/api.dart` me default URL daal dein:

```dart
const String kDefaultBaseUrl = 'https://br-wispy-brook-a1b2c3d4-api.compute.c-2.ap-southeast-1.aws.neon.tech';
```

Ya app ke login screen par **"Server URL badlein"** se set kar lein (testing ke liye aasan).

App `/api/...` path par call karta hai — function dono tarah ke path samajhta hai
(`/api/products` aur `/products`), isliye URL me kuch extra nahi lagana.

---

## 7. Secrets / settings

Neon dashboard → **Functions → api → Environment variables** (ya `neon env` CLI) me daalein:

| Key | Kaam |
|---|---|
| `RGT_ADMIN_PASS` | pehla admin password (sirf naye database par) |
| `RGT_OTP_DEMO` | `1` = OTP response me dikhta hai (testing), `0` = sirf SMS |
| `RGT_SESSION_DAYS` | login kitne din valid (default 14) |
| `WHATSAPP_TOKEN` / `WHATSAPP_PHONE_ID` | Meta Cloud API — set karte hi message auto chala jayega |
| `PG_POOL_MAX` | connection pool size (default 4) |

`DATABASE_URL` Neon khud inject karta hai — set karne ki zaroorat nahi.

---

## 8. Kharcha aur limits (free plan)

| Cheez | Free plan |
|---|---|
| Postgres (storage + compute) | Neon free plan — autosuspend ke saath |
| Function compute | free plan ke usage limits ke andar |
| Card | nahi chahiye |
| **Total** | **₹0** |

Dhyan rakhein:

- Idle function evict ho sakta hai — pehli request thodi slow (2-5 sec) ho sakti hai, phir normal
- Neon Functions **sirf 4 regions** me hain; project doosre region me hai to naya project banayein
- Limit ke bare me taaza jankari: [neon.com/pricing](https://neon.com/pricing)
- Bada traffic aane par paid plan (ya `infra/template.yaml` se AWS Lambda) par shift kar sakte hain —
  code same hai, sirf hosting badalti hai

---

## 9. Kab kya use karein

| Setup | Kab |
|---|---|
| **Neon Function (ye folder)** | abhi — ₹0, mobile app ke liye best |
| `backend/` (Python FastAPI) | laptop par local testing, ya apne VPS par |
| `infra/template.yaml` (AWS Lambda + RDS) | jab traffic badhe aur paid infra theek ho |

Teeno ka database same Postgres schema hai, isliye data ek jagah se doosri jagah
`pg_dump` se le ja sakte hain.

---

## 10. Common problems

| Problem | Fix |
|---|---|
| `DATABASE_URL set nahi hai` | `neon link` dobara chalayein, ya env variable daalein |
| `relation "products" does not exist` | `npm run db:init` nahi chala — pehle wo chalayein |
| App me "Server se connect nahi ho paya" | URL galat / function deploy nahi hua (`neon functions get api`) |
| SSL error | connection string me `?sslmode=require` hona chahiye |
| OTP screen par nahi dikh raha | `RGT_OTP_DEMO=0` hai — asli SMS gateway lagayein ya `1` karein |
| Deploy ke baad 500 | `neon functions logs api` se logs dekhein |
