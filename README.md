# Election Promoter Platform

A private website for an election campaign's promoter team.

- **Promoters** sign up with their name, email, phone and a password, and can start right away: they log the people who said they'll vote for the candidate, follow up with them later, and see the equipment they're responsible for. After each submission they get a random message thanking them.
- **Admins** get a live dashboard with vote statistics, a promoter leaderboard, search across all voters and follow-up notes, account management (revoke/restore), sponsors and their money, equipment check-outs, expenses, and Excel import/export.

| Layer    | Tech |
|----------|------|
| Frontend | React 19, TypeScript, Vite, Tailwind CSS 4, Recharts, Framer Motion |
| Backend  | Spring Boot 3.5 (Java 21), Spring Security, JPA/Hibernate, Flyway, Apache POI |
| Database | PostgreSQL on [Neon](https://neon.tech) |

---

## How it works

### Accounts
Admins and promoters share one **accounts** table (email + password). Each account is exactly one admin or one promoter, and the database enforces it.

### Sign-up
1. Anyone can create an account with first name, last name, email, phone number and a password. There is no email verification and no admin approval: they're signed in immediately. Every promoter is *reviewed by* one admin: for a new sign-up that is the first admin created, and whoever later revokes or restores the account becomes its reviewer.
   One account per person: if the **email or the phone number** is already registered (the phone in any format, e.g. `+961 71 123 456`, `71123456` or Arabic digits), sign-up is refused with "An account with these details already exists" and a link to sign in.
2. Promoters sign in with their email and password.
3. An admin can **revoke** an account at any time (Admin → Promoters). It takes effect on that person's very next request, and they can't sign in again. Revoked accounts can be **restored**.

Admin accounts can't be created from the website. They are inserted directly into the database (see [Create an admin](#3-create-an-admin)).

### One record per voter
Phone numbers are normalized before they're compared: spaces and symbols, a leading `00`/`+`, the country code (`961` by default) and leading zeros are all stripped. So `+961 3 123 456`, `00961-3-123456` and `03 123456` all count as the same person.

- **Each person can be added only once.** If a promoter enters a number that's already recorded (by anyone), it's refused with "This person was already approached", shown under the phone field.
- The database enforces it too (a unique index), so two promoters adding the same person at the same moment can't both succeed.
- Spreadsheet imports skip numbers that are already recorded or repeated in the file, and list each skipped row in the import report.
- Every voter is brought by exactly one promoter. **Major** is free text (whatever the promoter types); statistics group spellings that differ only in case or spacing.

### Follow-ups
After the first contact, anyone can record later contacts with a voter: how (call, message, in person), the outcome (confirmed, undecided, declined, no answer), the date and a note.
- Promoters can only see and add follow-ups for **their own** voters; admins for any voter.
- A voter's **status** is the outcome of their latest follow-up ("not followed up" if there is none).
- The comment typed with a new voter is saved as their first follow-up (in person, confirmed).

### Sponsors, equipment and expenses
- **Sponsors** are individuals (never companies) with a phone number and/or email. A **sponsorship** is money a sponsor gave, recorded by an admin, in **USD or LBP** only. It supports the campaign's equipment in general, or one specific item.
- **Equipment** is owned, rented or borrowed; a borrowed item can name the sponsor who lent it. An admin **checks an item out** to the promoter responsible for it, with an expected return. Bookings of the same item can never overlap (the database refuses them, even when two admins book at the same moment). Items are marked returned, and future bookings can be cancelled.
- **Expenses** are recorded by an admin with a description, category, date, a positive amount in USD or LBP, and optionally the item they were for.
- Totals are kept **per currency** and never converted: each currency has received, spent and balance.

### Admin dashboard
- **Overview:** votes secured, today / last 7 days, active promoters, follow-up coverage, a daily timeline of new voters and follow-ups, status, major and year breakdowns, the top promoters, and the money balance per currency. It refreshes automatically every 30 s.
- **Votes:** search by name, phone, major, follow-up notes or promoter. Filter by status, promoter, year, major, or "has notes". Click a row to see the follow-up timeline and add one. Voters can be deleted here (with their follow-ups).
- **Leaderboard:** podium plus a full ranking (voters brought, confirmed, followed up, declined, last activity).
- **Promoters:** every account, searchable, with who reviewed it; revoke or restore access.
- **Sponsors:** sponsors with their totals per currency, and every sponsorship.
- **Equipment:** each item with its status (available, checked out, overdue), who has it, the next booking, money sponsored for it and spent on it, and its booking history.
- **Expenses:** balances per currency and every expense.
- **Import & Export:**
  - *Export* downloads an `.xlsx` file with one row per voter (name, phone, year, major, the promoter who brought them, current status, latest note), a Follow-ups sheet and a Leaderboard sheet.
  - *Import* uploads an `.xlsx` file. It needs at least a **Name** and a **Phone** column. Optional columns are *Year of Study*, *Major*, *Comment*, *Brought By* and *Promoter Email*. Header names are matched loosely, and a downloadable template is provided. Every row must match a promoter account by email or exact full name, since every voter needs a promoter; rows that don't match are skipped. A comment becomes the voter's first follow-up. Skipped rows are reported with their row number.

### Security
- Passwords are hashed with **bcrypt** (cost 10; older hashes with a higher cost are re-hashed at the next sign-in).
- The session is a signed JWT stored in an **HttpOnly, Secure, SameSite=Strict** cookie, so page scripts can never read it.
- **CSRF protection** uses the double-submit cookie pattern (`XSRF-TOKEN` cookie plus the `X-XSRF-TOKEN` header).
- The account is re-checked on every request, so revoked users lose access immediately.
- **Rate limiting** applies to login, registration and submissions.
- Logins take the same time whether or not an account exists, which prevents checking which emails are registered.
- Strict security headers are sent: Content-Security-Policy, HSTS, `X-Frame-Options: DENY` and a Referrer-Policy.
- Every input is validated on the server, and the database repeats the important rules (one record per phone, positive amounts, USD/LBP only, no overlapping bookings, admin/promoter disjointness). Generic error messages are returned, never stack traces.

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
WITH new_account AS (
    INSERT INTO accounts (email, password_hash, account_type)
    VALUES ('you@example.com', crypt('Choose-A-Strong-Password-1', gen_salt('bf', 10)), 'ADMIN')
    RETURNING account_id
)
INSERT INTO admins (account_id, display_name)
SELECT account_id, 'Campaign Admin' FROM new_account;
```

`crypt(..., gen_salt('bf'))` produces a bcrypt hash inside the database, so the plain password is never stored. Admins sign in at **`/admin/login`**. Create at least one admin before promoters sign up: sign-up needs an admin to record as reviewer.

### Upgrading an existing database (migration V5)
V5 moves the data to the design above when the new version first starts. Take a backup first (in Neon: create a branch). What it does:
- Admins and promoters move into `accounts` + `admins` / `promoters`. Account ids change, so **everyone has to sign in again** once.
- Existing promoters get the first admin as their reviewer.
- Promoters who shared a phone number before phone numbers had to be unique: the oldest active account keeps it, and later ones are revoked (an admin can restore them after fixing the number).
- Voters recorded twice before duplicates were blocked: the counted record stays, and each extra record becomes a follow-up note on it ("also approached by another promoter…"). Comments become follow-up notes too.
- Imported voters whose "Brought By" matched no account are assigned to a locked placeholder promoter, **Unassigned imports**, which can't sign in; the old label is kept in a note.
- Majors become free text (`Computer`, `Mechanical`, …; "Unknown" becomes empty).
- It stops with a clear message, changing nothing, if an email belongs to both an admin and a promoter, or if there are promoters but no admin.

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

## Database scripts (COE 418 deliverable)

The `database/` folder builds the whole database from scratch with plain SQL, in numbered scripts. Below every query is a comment holding the **output it produces** on the sample data, so results can be checked without running anything.

| Script | Contents |
|---|---|
| `01_schema.sql` | All tables, PK, FK with ON DELETE CASCADE / SET NULL / RESTRICT, NOT NULL, UNIQUE, CHECK, DEFAULT, an EXCLUDE constraint (no overlapping bookings), disjoint ACCOUNT → ADMIN / PROMOTER generalization |
| `02_data.sql` | 142 realistic rows in 10 tables (13 accounts + 3 admins + 10 promoters, 30 voters, 40 follow-ups, 6 sponsors, 8 items, 10 sponsorships, 10 check-outs, 12 expenses), then 8 invalid inserts that the constraints refuse |
| `03_joins_aggregation.sql` | Q1–Q10: inner, left outer, full outer, two self joins, GROUP BY / HAVING, UNION, INTERSECT, EXCEPT |
| `04_subqueries.sql` | S1–S10: nested, correlated, IN, NOT IN, EXISTS, NOT EXISTS, "for all" (division, done two ways), CTE + window function |
| `05_views_indexes.sql` | 5 views (one updatable WITH CHECK OPTION). 12 justified indexes (3 composite, 1 expression, 1 partial) with EXPLAIN plans |
| `06_triggers_functions_procedures_transactions.sql` | 3 functions, 3 triggers (+ audit table), 2 procedures, ACID explained, COMMIT / ROLLBACK / SAVEPOINT examples |
| `07_security.sql` | Group and login roles, GRANT / REVOKE (incl. column-level), tests with SET ROLE, SQL injection: vulnerable vs. parameterized |

The ERD, the relational model and the normalization argument are in [`docs/ERD_LDM.md`](docs/ERD_LDM.md).

**Live SQL injection demo (Java/JDBC):** [`database/demo/SqlInjectionDemo.java`](database/demo/SqlInjectionDemo.java) runs the same voter search and the same login twice against the real database: once with concatenated SQL (`Statement`), once parameterized (`PreparedStatement`, as the app does). It shows four attacks working only against the first: always-true, UNION reading the accounts table, an injected DELETE, and signing in without a password. The vulnerable queries run in a read-only transaction that is rolled back, so the demo never changes data. The demo is not part of the app. Run it after a backend build, which downloads the driver:

```bash
java -cp ~/.m2/repository/org/postgresql/postgresql/42.7.11/postgresql-42.7.11.jar database/demo/SqlInjectionDemo.java
```

Add one argument to try your own search text, e.g. `"x' OR 'a'='a"`. Set `DB_URL`, `DB_USER` and `DB_PASSWORD` to use another database. Its expected output is at the end of the file.

### Run from scratch

```bash
createdb elections
```

```bash
cd database
for f in 0*.sql; do psql -d elections -f "$f"; done
```

Some statements in 02, 05, 06 and 07 fail **on purpose**, to show a constraint, trigger or privilege refusing them. So do not use `ON_ERROR_STOP` for those scripts. Every script can be run again: 01 drops and recreates everything, and the demos in 06 undo their changes. The sample accounts sign in to the web app with `Admin-Pass-2026` (admins, at `/admin/login`) and `Promoter-Pass-2026` (promoters).

### Run the app on the scripted database

The schema is identical to the one Flyway builds. To start the app on a database created by the scripts, tell Flyway that version 5 is already applied, and connect as the database owner:

```bash
cd backend
DATABASE_URL=jdbc:postgresql://localhost:5432/elections DATABASE_USERNAME=postgres DATABASE_PASSWORD=postgres \
SPRING_FLYWAY_BASELINE_ON_MIGRATE=true SPRING_FLYWAY_BASELINE_VERSION=5 \
SPRING_PROFILES_ACTIVE=dev mvn spring-boot:run
```

The triggers from script 06 then also apply to everything the app writes. For example, revoking a promoter adds a row to `promoter_status_log`.

---

## Team roles

| Member | Role |
|---|---|
| _Name 1_ | _e.g. ERD / LDM, schema and data_ |
| _Name 2_ | _e.g. queries, views and indexes_ |
| _Name 3_ | _e.g. triggers, procedures, transactions, security_ |
| _Name 4_ | _e.g. front end and back end_ |

## Sources and AI use

- PostgreSQL 16 documentation (constraints, PL/pgSQL, privileges, EXCLUDE constraints).
- Spring Boot, Spring Data JPA and Spring Security reference documentation.
- AI assistance: Claude (Anthropic) was used to review the project against the course handout, and to draft the SQL scripts in `database/`, their sample data and `docs/ERD_LDM.md`. The team reviewed, ran and can explain every script.

---

## Project structure

```
backend/                 Spring Boot API
  src/main/java/com/elections/promoter/
    account/             ACCOUNT, ADMIN, PROMOTER entities
    auth/                registration, login
    security/            JWT cookie auth, CSRF, security config
    voter/               voters, follow-ups, promoter endpoints, encouragement messages
    admin/               dashboard stats, leaderboard, Excel import/export, revoke/restore
    finance/             sponsors, sponsorships, expenses, money summary
    equipment/           equipment and check-outs (allocations)
  src/main/resources/db/migration/   Flyway SQL migrations
frontend/                React app
  src/pages/             login, register, promoter page
  src/pages/admin/       admin dashboard pages
database/                01_schema.sql ... 07_security.sql (from-scratch SQL scripts with expected outputs)
  demo/                  SqlInjectionDemo.java (vulnerable vs. parameterized JDBC, live)
docs/ERD_LDM.md          ERD, relational model, normalization
scripts/create-admin.sql
Dockerfile
```
