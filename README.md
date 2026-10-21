# Election Promoter Platform

A private website for an election campaign's promoter team.

- **Promoters** sign up with their name, email, phone and a password, and can start right away: they log the people who said they'll vote for the candidate. After each submission they get a random message thanking them.
- **Admins** get a live dashboard with vote statistics, a promoter leaderboard, duplicate detection, search across all entries and comments, account management (revoke/restore), and Excel import/export.

| Layer    | Tech |
|----------|------|
| Frontend | React 19, TypeScript, Vite, Tailwind CSS 4, Recharts, Framer Motion |
| Backend  | Spring Boot 3.5 (Java 21), Spring Security, JPA/Hibernate, Flyway, Apache POI |
| Database | PostgreSQL on [Neon](https://neon.tech) |

---

## How it works

### Sign-up
1. Anyone can create an account with first name, last name, email, phone number and a password. There is no email verification and no admin approval: they're signed in immediately.
   One account per person: if the **email or the phone number** is already registered (the phone in any format, e.g. `+961 71 123 456`, `71123456` or Arabic digits), sign-up is refused with "An account with these details already exists" and a link to sign in.
2. Promoters sign in with their email and password.
3. An admin can **revoke** an account at any time (Admin → Promoters). It takes effect on that person's very next request, and they can't sign in again. Revoked accounts can be **restored**.

Admin accounts can't be created from the website. They are inserted directly into the database (see [Create an admin](#3-create-an-admin)).

### Duplicates
Phone numbers are normalized before they're compared: spaces and symbols, a leading `00`/`+`, the country code (`961` by default) and leading zeros are all stripped. So `+961 3 123 456`, `00961-3-123456` and `03 123456` all count as the same person.

- **Each person can be added only once.** If a promoter enters a number that's already recorded (by anyone), it's refused with "This person was already approached", shown under the phone field.
- The database enforces it too (a unique index), so two promoters adding the same person at the same moment can't both succeed.
- Spreadsheet imports skip numbers that are already recorded or repeated in the file, and list each skipped row in the import report.
- **Older duplicates:** entries recorded twice before this rule existed are kept and marked `legacy_duplicate` (migration V4). For those, the first submission is the counted vote, the later ones don't count on the leaderboard, and admins still see them under **Duplicates**.

### Admin dashboard
- **Overview:** votes secured, today / last 7 days, active promoters, duplicates, a daily timeline, breakdowns by major and year, and the top promoters. It refreshes automatically every 30 s.
- **Votes:** search by name, phone, comment or promoter. Filter by counted/duplicate, promoter, year, major, or "has comment". Click a row to read the full comment and see who brought the voter. Entries can be deleted here.
- **Duplicates:** repeated numbers and which promoters submitted them.
- **Leaderboard:** podium plus a full ranking (counted votes, duplicates, last activity).
- **Promoters:** every account, searchable; revoke or restore access.
- **Import & Export:**
  - *Export* downloads an `.xlsx` file with one row per voter: name, phone, year, major, comment, and the promoter who brought them (name, email, phone), plus a Leaderboard sheet. You can export counted votes only, or include duplicates.
  - *Import* uploads an `.xlsx` file. It needs at least a **Name** and a **Phone** column. Optional columns are *Year of Study*, *Major*, *Comment*, *Brought By* and *Promoter Email*. Header names are matched loosely, and a downloadable template is provided. Each row is linked to a promoter account by email, or by exact full name. Invalid rows are skipped and reported with their row number.

### Security
- Passwords are hashed with **bcrypt** (cost 12).
- The session is a signed JWT stored in an **HttpOnly, Secure, SameSite=Strict** cookie, so page scripts can never read it.
- **CSRF protection** uses the double-submit cookie pattern (`XSRF-TOKEN` cookie plus the `X-XSRF-TOKEN` header).
- The account is re-checked on every request, so revoked users lose access immediately.
- **Rate limiting** applies to login, registration and submissions.
- Logins take the same time whether or not an account exists, which prevents checking which emails are registered.
- Strict security headers are sent: Content-Security-Policy, HSTS, `X-Frame-Options: DENY` and a Referrer-Policy.
- Every input is validated on the server. Generic error messages are returned, never stack traces.

---

## Setup

### 1. Create the Neon database
1. Create a project at [console.neon.tech](https://console.neon.tech).
2. Click **Connect** and turn **off** connection pooling (Flyway migrations need a direct connection).
3. Copy the connection string as-is into `DATABASE_URL`:
   `postgresql://neondb_owner:<password>@ep-....neon.tech/neondb?sslmode=require`

   The username and password are read from it automatically. (A JDBC URL plus separate
   `DATABASE_USERNAME` / `DATABASE_PASSWORD` also works.)

The tables are created automatically by Flyway the first time the backend starts.

### 2. Configure environment variables
Copy `.env.example` and fill it in. These are the important ones:

| Variable | Purpose |
|----------|---------|
| `DATABASE_URL` | Neon connection string (`postgresql://...`) |
| `JWT_SECRET` | 32+ random characters (`openssl rand -base64 48`). Strongly recommended: without it the app starts with a random secret and everyone is signed out on each restart/redeploy. |
| `PHONE_COUNTRY_CODE` | Country code ignored when comparing numbers (default `961`) |
| `TZ` | Timezone for "today" and the daily chart, e.g. `Asia/Beirut` |
| `COOKIE_SECURE` | `true` in production (HTTPS). Use `false` only for local http. |

### 3. Create an admin
Start the backend once so the tables exist. Then, in the Neon **SQL Editor**, run [`scripts/create-admin.sql`](scripts/create-admin.sql) with your own email and password:

```sql
INSERT INTO admins (email, password_hash, display_name)
VALUES ('you@example.com', crypt('Choose-A-Strong-Password-1', gen_salt('bf', 10)), 'Campaign Admin');
```

`crypt(..., gen_salt('bf'))` produces a bcrypt hash inside the database, so the plain password is never stored. Admins sign in at **`/admin/login`**.

---

## Running locally

Requirements: Java 21, Maven 3.9+, Node 20+, and a PostgreSQL database (Neon, or a local one).

```bash
# Backend (http://localhost:8080). The "dev" profile sets a dev JWT secret and non-secure cookies.
cd backend
export DATABASE_URL="postgresql://user:password@host/dbname?sslmode=require"
SPRING_PROFILES_ACTIVE=dev mvn spring-boot:run

# Frontend (http://localhost:5173). /api is proxied to the backend.
cd frontend
npm install
npm run dev
```

Tests: `cd backend && mvn test`. Type-check and build the frontend: `cd frontend && npm run build`.

---

## Deploying

The `Dockerfile` builds the React app and bundles it into the Spring Boot jar. The whole site, including the API, is served from **one origin**, which the strict cookie and CSRF setup requires.

Any host that runs a Dockerfile works: Render, Railway, Fly.io, Google Cloud Run, a VPS, and so on.

1. Push this repo and create a new **Web Service from the Dockerfile**.
2. Set the environment variables from step 2.
3. Deploy, then create your admin (step 3).

The container listens on `$PORT` (default `8080`). The health check is at `/actuator/health`.

> If you ever host the frontend separately (e.g. on Vercel), put both behind the same domain with a reverse proxy, e.g. `/api/*` → backend. Strict same-site cookies are not sent across different domains.

### Capacity (load-tested)
Measured on 1 CPU core with a 512 MB memory limit:
- **60 promoters submitting simultaneously:** 1,200 entries in ~8 s, no errors, all counts exact.
- **60 people signing in at the same moment:** the last one waits ~7 s. Password checks are deliberately CPU-heavy, so on Render's free tier (0.1 CPU) expect about a minute. Use Render **Starter or higher** on busy days.
- **Everyone on one campus Wi-Fi** (one shared IP) can register and sign in; brute-force limits apply per account, not per network.
- **Memory:** peak ~370 MB with 13k+ entries, 5,000-row imports and parallel Excel exports.
- **Render free tier** also sleeps after 15 minutes without traffic; the first visit afterwards takes about a minute to load.

---

## Project structure

```
backend/                 Spring Boot API
  src/main/java/com/elections/promoter/
    auth/                registration, login
    security/            JWT cookie auth, CSRF, security config
    voter/               voter entity, promoter endpoints, encouragement messages
    admin/               dashboard stats, duplicates, leaderboard, Excel import/export, revoke/restore
  src/main/resources/db/migration/   Flyway SQL migrations
frontend/                React app
  src/pages/             login, register, promoter page
  src/pages/admin/       admin dashboard pages
scripts/create-admin.sql
Dockerfile
```
