# AWS par backend deploy karna (Lambda + API Gateway + Postgres)

Ye guide step-by-step hai. Total time ~20 minute.

---

## 0. Kya-kya chahiye

- AWS account (admin access)
- [AWS CLI](https://aws.amazon.com/cli/) + [AWS SAM CLI](https://docs.aws.amazon.com/serverless-application-model/latest/developerguide/install-sam-cli.html)
- Python 3.12 (laptop par)

```bash
aws configure          # access key + region (ap-south-1 = Mumbai recommended)
sam --version
```

---

## 1. Database banao (Postgres)

Teen options hain — koi ek chunein:

### A. Amazon RDS for PostgreSQL (recommended for production)
1. AWS Console → **RDS** → Create database → **PostgreSQL 16**, template **Free tier / Dev-Test**
2. Instance: `db.t4g.micro`, storage 20 GB, **Public access: Yes** (sasta setup)
3. VPC security group me inbound rule: `PostgreSQL 5432` from **your IP** + (baad me) Lambda ka egress — public endpoint use karne par Lambda koi VPC me nahi hota, isliye `0.0.0.0/0` na kholen; sirf apna IP + "My IP" rakhein, phir init ke baad band kar dein.
4. Database name: `rgt`, master user: `rgt`
5. Connection string copy karein:
   ```
   postgresql://rgt:PASSWORD@rgt-db.xxxxxx.ap-south-1.rds.amazonaws.com:5432/rgt?sslmode=require
   ```

### B. Neon / Supabase (sabse fast start, free tier)
- neon.tech ya supabase.com par project banayein → connection string copy karein
  (`?sslmode=require` zaroor lagayein). Public endpoint hai, VPC ka jhanjhat nahi.

### C. Amazon Aurora Serverless v2
Bade scale ke liye. Minimum ~0.5 ACU, mahnga padta hai — shuru me zaroorat nahi.

---

## 2. Schema + demo data banao

Laptop se (database reachable hona chahiye):

```bash
cd rgt
export DATABASE_URL='postgresql://rgt:PASSWORD@host:5432/rgt?sslmode=require'
pip install "psycopg[binary]" psycopg_pool fastapi pydantic
python backend/init_db.py
```

Output: `Database ready — 34 products, 8 users` (demo data). Baad me app se sab edit ho sakta hai.

> RDS private hai to ye command kisi EC2/bastion se chalayein, ya RDS ko temporary public karke chala kar wapas private kar dein.

---

## 3. Lambda deploy

```bash
cd rgt
sam build --template infra/template.yaml
sam deploy --guided --template infra/template.yaml
```

`--guided` me ye answers:

| Prompt | Value |
|---|---|
| Stack Name | `rgt-smart-choice` |
| AWS Region | `ap-south-1` |
| Parameter DatabaseUrl | apni Postgres URL |
| Parameter AdminPassword | strong password |
| Parameter WhatsAppToken | khaali chhod dein (baad me) |
| Parameter WhatsAppPhoneId | khaali |
| Allow SAM CLI IAM role creation | `Y` |
| Save arguments to samconfig.toml | `Y` |

Deploy ke baad output me:

```
ApiUrl  = https://abc123xyz.execute-api.ap-south-1.amazonaws.com
DocsUrl = https://abc123xyz.execute-api.ap-south-1.amazonaws.com/docs
```

---

## 4. Test karein

```bash
curl https://<ApiUrl>/api/health
curl -X POST https://<ApiUrl>/api/auth/login \
  -H 'Content-Type: application/json' \
  -d '{"role":"admin","username":"admin","password":"<AdminPassword>"}'
```

Browser me `DocsUrl` kholen — poora API Swagger me dikhega.

---

## 5. App ko server se jodein

Do tareeke:

1. **Login screen se** — "Server URL badlein" par tap karke `ApiUrl` daal dein (sabse aasan, testing ke liye).
2. **Build ke waqt default** — `app/lib/core/api.dart` me:
   ```dart
   const String kDefaultBaseUrl = 'https://abc123xyz.execute-api.ap-south-1.amazonaws.com';
   ```
   phir APK/AAB build karein. Play Store build ke liye yahi karein.

---

## 6. Production settings

**Lambda env vars** (Console → Lambda → Configuration → Environment):

| Key | Value |
|---|---|
| `DATABASE_URL` | Postgres URL (`sslmode=require`) |
| `RGT_OTP_DEMO` | `0` kar dein jab asli SMS gateway lage (warna OTP screen par dikhega) |
| `WHATSAPP_TOKEN` / `WHATSAPP_PHONE_ID` | Meta Cloud API (optional) |
| `PG_POOL_MAX` | `4` (Lambda concurrency ke hisaab se) |

**RDS connection limit:** `db.t4g.micro` par ~85 connections. Lambda concurrency badhne par
`PG_POOL_MAX` chhota rakhein ya **RDS Proxy** lagayein.

**Backup:** RDS → Maintenance & backups → automated backups 7 din rakhein.
Aur `pg_dump` se roz snapshot (cron/GitHub Action).

---

## 7. Kharcha (approx, ap-south-1)

| Service | Monthly |
|---|---|
| Lambda (chhota traffic, 512 MB, arm64) | ₹0 – ₹150 |
| API Gateway HTTP API | ₹0 – ₹100 |
| RDS `db.t4g.micro` + 20 GB | ~₹1,200 – ₹1,500 |
| Neon/Supabase free tier | ₹0 |
| CloudWatch logs (7 din retention) | ₹0 – ₹50 |

Total: **~₹1,300/month** (RDS ke saath) ya **₹0–₹250** (Neon/Supabase ke saath).

---

## 8. Local development (Lambda ke bina)

```bash
cd rgt
pip install -r requirements.txt
python -m uvicorn backend.main:app --reload --port 8000
```
SQLite (`data/rgt.db`) par chalega. `DATABASE_URL` set karte hi wahi Postgres use karega —
same code, dono jagah.
