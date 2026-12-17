# Election's Campaign Manager: Project Summary

This is a private website for an election campaign at a university engineering faculty.
- **Promoters** (campaign volunteers) record the students who promised to vote for the candidate.
- **Admins** count the real votes, rank the promoters and manage the data.

This file covers the whole idea: the business side, the database side, how it was built, how it's deployed and every decision made along the way.

**Repository:** `A8-8A/elections-software`.

| Branch | What it holds |
|--------|---------------|
| `main` | The current app: no branding, duplicate voters refused. Latest commit `0bd7167`. |
| `claude/election-promoter-platform-d1els2` | The older version with the Engineering Tarbawi logos (`b4e1ff7`) |
| `ERD` | Database design documents, diagrams and proofs (this file) |

---

## 1. The business idea

### The problem
During a student election, promoters talk to hundreds of students. The campaign needs to know:
- how many students promised their vote
- who they are, and how to reach them again
- which promoters bring the most votes
- that no student is counted twice when several promoters talk to the same person

### The solution
A website with two sides:
- **Promoter page:** a simple form to add each student who promised their vote. Every submission is answered with a random encouraging message (18 different ones, e.g. "Amazing work! Every single vote brings us closer to victory. 🚀").
- **Admin dashboard:** live statistics, a leaderboard, duplicate detection, search, comments, Excel import and export, and account management.

### Who uses it

| Role | How they get an account | What they see | What they can do |
|------|-------------------------|---------------|------------------|
| **Promoter** | Signs up on the website; active immediately (no email verification, no approval) | Only their own entries and their own total | Add voters |
| **Admin** | Created directly in the database with an SQL statement (no sign-up page) | Everything | Search, read comments, delete entries, import and export Excel, revoke or restore promoters |

### Naming and branding history
1. **LAU Tarbawi.** The design was first built around two logos: a black-and-white portrait logo and the blue "D" mark of التعبئة التربوية.
2. **Engineering Tarbawi.** Renamed everywhere, including inside the logo image.
3. **No branding.** On `main`, every logo, photo, tab icon and brand name was removed. The site is called **"Promoter Platform"**. The older branded version stays on the `claude/...` branch.
4. **"Election's Campaign Manager"** is the name used in the ERD titles.

The **colors** come from the original logos and were kept:
- sky blue `#56BAE9` and cyan `#62DCF7` for accents
- slate `#3F5761` for secondary text
- black and white elsewhere
- deep blue `#1479B0` for buttons and links, so text stays readable on white

---

## 2. Business rules (simplified)

These are the agreed business rules for the database, as written in the "Information Requirements – Business Rules" doc.

**Promoters**
1. Each promoter has a unique ID, a first name, a last name, an email, a phone number and a password.
2. All of these fields are required.
3. No two promoters can have the same email or the same phone number.
4. A password must be 8 to 72 characters and contain letters and digits.
5. Anyone can sign up as a promoter; no email verification or approval is needed.
6. A promoter's status is either Active or Revoked.

**Admins**
7. Each admin has a unique ID, an email and a password, and may have a display name.
8. Admins are added directly in the database, not through the website.
9. An admin can't use an email that already belongs to another admin or a promoter.
10. An admin can revoke or restore any promoter.

**Voters**
11. Each voter has a unique ID, a name, a phone number, a year of study, a major and an optional comment.
12. Year of study is one of: Unknown, First, Second, Third, Fourth, Fifth. The default is Unknown.
13. **Major is free text**: whatever the promoter types in. It is optional. *(The running app still uses a dropdown of 8 majors; see section 9.)*
14. No two voters can have the same phone number, however it is written (+961 71 123 456 and 71123456 are the same).
15. If a promoter adds a phone number that already exists, it is refused with: "This person was already approached."

**Relationships**
16. A promoter brings zero or many voters.
17. A voter is brought by one and only one promoter.
18. A promoter who has brought voters can't be deleted, only revoked.
19. Only an admin can delete a voter.

**Counting**
20. Each voter counts as one vote for the promoter who brought them.
21. Promoters are ranked by the number of voters they brought.

---

## 3. Every feature in detail

### Sign-up and sign-in
- **Sign-up form:** first name, last name, email, phone, password and confirm password. A strength meter shows Too weak → Excellent. On success the promoter is signed in and taken straight to their page.
- **One account per person:** sign-up is refused if the email (in any capitals) or the phone number (in any format) already exists, including an admin's email. The message is: "An account with these details (email or phone number) already exists. Try signing in instead.", with a "Go to sign in" link. It never says which one matched.
- **Sign-in:**
  - Promoters sign in with email and password at `/login`.
  - Admins sign in at `/admin/login`.
  - A wrong password always gives "Incorrect email or password", whether or not the account exists, and takes the same time either way.
  - A revoked promoter sees "Your account has been disabled by an admin."
- **Revoke and restore:** the admin Promoters page has **Active** and **Revoked** tabs, with search by name, email or phone.
  - Revoking asks for confirmation, then blocks the promoter on their very next click and sends them back to sign-in.
  - Restore undoes it.
- **Sessions** last 12 hours. Signing out clears the session.

### Promoter page (`/app`)
- **Form fields:**
  - full name (up to 160 characters)
  - phone (up to 32 characters)
  - year of study (dropdown: Unknown, First … Fifth)
  - major (dropdown: Unknown, Chemical, Industrial, Computer, Electrical, Mechatronics, Petroleum, Mechanical)
  - optional comment (up to 2,000 characters, with a live counter)
- **Phone numbers:** any format works, including Arabic (٠١٢٣…) and Persian (۰۱۲۳…) digits.
- **After each submission:** a random thank-you message, the "Your contribution" total updates, and the form clears for the next person.
- **Duplicates:** if the number already exists, the message "This person was already approached. Each phone number can only be added once." appears under the phone field and as a notice. What was typed is kept.
- **"Recently added"** lists the promoter's last 20 entries.

### Admin dashboard (`/admin`), black sidebar with 6 pages
1. **Overview** (refreshes every 30 seconds):
   - votes secured (counted votes), from how many total entries, and how many duplicates were filtered out
   - votes today and in the last 7 days
   - active promoters, out of all signed up
   - duplicates and how many numbers repeat
   - a daily bar chart of counted entries vs duplicates (at least 7 days, at most the last 60)
   - counted votes by major and by year
   - the top 5 promoters
   - how many entries have comments
2. **Votes:**
   - search by name, phone, comment or promoter
   - filter by counted/duplicate, promoter, year, major and "has comment"
   - sort by newest, oldest, name or promoter
   - 25 per page (the server caps a page at 200)
   - clicking a row opens a side panel with the full comment, all details, who brought the voter (name, email, phone), and a Delete button
3. **Duplicates:** groups of entries sharing a number from before duplicates were blocked, showing which entry counted and which promoters submitted the rest.
4. **Leaderboard:** a top-3 podium, then a full ranking with counted votes, duplicates and last activity. Equal votes share a rank.
5. **Promoters:** Active and Revoked tabs, search, Revoke and Restore.
6. **Import & Export:**
   - **Export (.xlsx):** one row per entry with #, voter name, phone, year, major, comment, "Brought By" (promoter name), promoter email, promoter phone, source, added at, status (Counted or Duplicate) and original promoter. Duplicates can be included or left out. A second sheet holds the leaderboard (rank, promoter, email, counted votes, duplicates, total submitted).
   - **Import (.xlsx or .xls, up to 5 MB and 10,000 rows):**
     - Needs a Name and a Phone column; Year, Major, Comment, Brought By and Promoter Email are optional.
     - Headers are matched loosely, and a template can be downloaded.
     - Each row is linked to a promoter by email, otherwise by exact full name; failing both, the "Brought By" text is kept as a label.
     - Rows with a missing name, an invalid phone, or a number that's already recorded (or repeated in the file) are skipped and listed by row number.
     - If a conflict happens during the save, nothing is imported.
     - Year and major text is read loosely: "2nd", "Year 2" and "second" all mean Second; "mech" means Mechanical; "CCE" means Computer.

### Phone number rules
- **Valid:** 6 to 15 digits. Only digits, `+ ( ) - . /` and spaces are allowed.
- **Normalization** (used for every comparison):
  1. Arabic and Persian digits become 0–9.
  2. Keep digits only.
  3. Drop a leading `00`.
  4. Drop the country code `961` (configurable).
  5. Drop leading zeros.

  So `+961 3 123 456`, `00961-3-123456`, `03 123456` and `٠٣ ١٢٣ ٤٥٦` are all `3123456`.

---

## 4. Technology and deployment

| Part | Technology |
|------|------------|
| Frontend | React 19, TypeScript, Vite, Tailwind CSS 4, Recharts (charts), Framer Motion (animation), lucide icons, sonner (notifications), Inter font bundled locally |
| Backend | Spring Boot 3.5.16 on Java 21: Spring Security, JPA/Hibernate, Flyway (migrations), Apache POI (Excel), jjwt (sessions) |
| Database | PostgreSQL on **Neon** (paid plan) |
| Hosting | **Render** (paid plan), using the `Dockerfile`: the React build is bundled into the Spring Boot jar so the site is one address (needed for the strict cookies) |

### Settings (environment variables on Render)

| Variable | Purpose |
|----------|---------|
| `DATABASE_URL` | Neon connection string, pasted as-is (`postgresql://user:pass@host/db?sslmode=require`); converted to JDBC automatically |
| `JWT_SECRET` | 32+ random characters (`openssl rand -base64 48`). Without it the app still starts, but everyone is signed out on each redeploy. |
| `COOKIE_SECURE` | `true` in production |
| `PHONE_COUNTRY_CODE` | `961` by default |
| `TZ` | e.g. `Asia/Beirut`, used for "today" and the daily chart |
| `DB_POOL_SIZE` | Default 10 |
| `TOMCAT_MAX_THREADS` | Default 50 |
| `JWT_TTL_HOURS` | Default 12 |
| `CORS_ALLOWED_ORIGINS` | Only needed if the frontend is hosted separately |

**Creating an admin** (in the Neon SQL editor, after the first start):
```sql
INSERT INTO admins (email, password_hash, display_name)
VALUES ('you@example.com', crypt('A-strong-password', gen_salt('bf', 10)), 'Admin');
```

### Decisions about hosting and email
- **Firebase was not used.** Splitting the site across Firebase and Render would break sign-in, especially on iPhones, which block cookies across different sites. Render serves the whole site.
- **Email was removed.** Email verification and approval emails were first sent through Brevo's API. When sign-up was opened to everyone, all email sending was removed.

### Security

| Area | Rule |
|------|------|
| Passwords | bcrypt with cost 10. Older hashes with a higher cost are re-hashed on the next sign-in. Passwords over 72 bytes are treated as wrong. |
| Sessions | A signed token in an HttpOnly, Secure, SameSite=Strict cookie. The account is re-checked on every request. |
| Cross-site attacks (CSRF) | Double-submit cookie (`XSRF-TOKEN` cookie + `X-XSRF-TOKEN` header) |
| Brute force | 8 sign-ins per account per 10 minutes. Per network: 300 sign-ins per 10 minutes and 100 sign-ups per 15 minutes, because a whole campus shares one Wi-Fi address. |
| Submissions | 60 entries per promoter per 5 minutes |
| Headers | Content-Security-Policy, HSTS, frame denial, referrer policy |
| Errors | Users see clear messages, never stack traces. Bad inputs give 400/404/405/409, never 500. |
| Privacy | A promoter never sees other promoters' entries, or who approached a person first |

### Capacity (load-tested on 1 CPU core and 512 MB of memory)
- **60 promoters submitting at once:** 1,200 entries saved with zero errors and exact counts.
- **60 simultaneous sign-ins:** about 6–7 s for the last person (bcrypt is CPU-heavy). Use a paid Render plan on busy days.
- **60 sign-ups from one campus Wi-Fi:** all succeed.
- **Memory:** peak 367 MB, after tuning down from 497 MB. It survived 42,000 entries with a 200 MB heap.
- **Excel export of 6,000 rows:** 1.5 s, down from 10 s.

---

## 5. The database as built (on `main`, migrations V1–V4)

Three tables. Migrations run automatically on startup (Flyway).

### `admins` (ADMIN)

| Column | Type | Rules |
|--------|------|-------|
| `id` | BIGSERIAL | Primary key |
| `email` | VARCHAR(255) | NOT NULL, unique ignoring capitals (`ux_admins_email` on `lower(email)`) |
| `password_hash` | VARCHAR(255) | NOT NULL, bcrypt |
| `display_name` | VARCHAR(120) | Optional |
| `created_at` | TIMESTAMPTZ | NOT NULL, default now() |

### `users` (PROMOTER)

| Column | Type | Rules |
|--------|------|-------|
| `id` | BIGSERIAL | Primary key |
| `first_name`, `last_name` | VARCHAR(80) | NOT NULL |
| `email` | VARCHAR(255) | NOT NULL, unique ignoring capitals (`ux_users_email`) |
| `phone` | VARCHAR(32) | NOT NULL, as typed (Arabic digits stored as 0–9) |
| `phone_normalized` | VARCHAR(32) | Unique (`ux_users_phone_normalized`). Empty only for 73 older accounts that shared a number before V3. |
| `password_hash` | VARCHAR(255) | NOT NULL |
| `status` | VARCHAR(16) | `APPROVED` (active) or `REJECTED` (revoked); default APPROVED |
| `created_at` | TIMESTAMPTZ | NOT NULL |
| `reviewed_at` | TIMESTAMPTZ | Last revoke/restore time |

### `voters` (VOTER ENTRY)

| Column | Type | Rules |
|--------|------|-------|
| `id` | BIGSERIAL | Primary key |
| `full_name` | VARCHAR(160) | NOT NULL |
| `phone` | VARCHAR(32) | NOT NULL, as typed |
| `phone_normalized` | VARCHAR(32) | NOT NULL. Unique among entries that aren't legacy duplicates (`ux_voters_phone_normalized ... WHERE NOT legacy_duplicate`). |
| `year_of_study` | VARCHAR(16) | UNKNOWN, FIRST, SECOND, THIRD, FOURTH or FIFTH; default UNKNOWN |
| `major` | VARCHAR(16) | UNKNOWN, CHEMICAL, INDUSTRIAL, COMPUTER, ELECTRICAL, MECHATRONICS, PETROLEUM or MECHANICAL; default UNKNOWN |
| `comment` | VARCHAR(2000) | Optional |
| `promoter_id` | BIGINT | FK → users(id), **nullable**, ON DELETE SET NULL |
| `promoter_label` | VARCHAR(160) | Only for imports whose "Brought By" matched no account |
| `source` | VARCHAR(16) | FORM or IMPORT; default FORM |
| `created_at` | TIMESTAMPTZ | NOT NULL |
| `legacy_duplicate` | BOOLEAN | NOT NULL, default false. True for duplicates recorded before V4. |

Other indexes: `phone_normalized`, `promoter_id` and `created_at` on `voters`.

### Migrations

| Version | What it did |
|---------|-------------|
| V1 `init` | Created the 3 tables, plus `email_verification_tokens` (only a SHA-256 hash of each emailed link), `email_verified`/`verified_at` columns and a PENDING status. Enabled pgcrypto so admins can be created in SQL. |
| V2 `open_signup` | Waiting accounts became active; dropped the token table, `email_verified` and `verified_at`; status is now only APPROVED or REJECTED |
| V3 `unique_user_phone` | Added `users.phone_normalized` with a unique index. Existing accounts sharing a number: the oldest keeps it, the others are left empty. |
| V4 `unique_voter_phone` | Marked existing duplicate voters as `legacy_duplicate` (nothing deleted) and added the partial unique index, so no new duplicates can exist |

### Values that are calculated, not stored

| Value | Rule |
|-------|------|
| Counted vote | The earliest entry of each phone number (by time, then ID) |
| Duplicate | Any later entry of the same number (since V4, only legacy ones) |
| Votes secured | Number of counted votes = number of distinct voters |
| Promoter's votes | Counted votes they brought; their duplicates are shown but don't count |
| Rank | Highest counted votes first; equal votes share a rank |

---

## 6. The recommended ERD (lecture-based design, built in migration V5)

This is the improved design from the ERD work (COE 418 lectures), now running on `main` (migration V5). It lives in `docs/erd/3-logical-recommended.mmd`. CAMPAIGN_EVENT was dropped; sponsors, equipment and expenses were added.

```mermaid
---
title: Election's Campaign Manager - Recommended logical ERD (implemented in migration V5)
---
erDiagram
    ACCOUNT {
        bigint account_id PK
        string email
        string password_hash
        string account_type
        timestamp created_at
    }
    ADMIN {
        bigint account_id PK
        string display_name
    }
    PROMOTER {
        bigint account_id PK
        string first_name
        string last_name
        string phone
        string phone_normalized
        string status
        bigint reviewed_by
        timestamp reviewed_at
    }
    VOTER {
        bigint voter_id PK
        bigint promoter_id
        string full_name
        string phone
        string phone_normalized
        string year_of_study
        string major
        string source
        timestamp created_at
    }
    FOLLOW_UP {
        bigint follow_up_id PK
        bigint voter_id
        bigint made_by
        timestamp follow_up_date
        string contact_method
        string outcome
        string note
    }
    SPONSOR {
        bigint sponsor_id PK
        string first_name
        string last_name
        string phone
        string phone_normalized
        string email
        timestamp created_at
    }
    SPONSORSHIP {
        bigint sponsorship_id PK
        bigint sponsor_id
        bigint recorded_by
        bigint equipment_id
        decimal amount
        string currency
        date received_on
        string note
    }
    EQUIPMENT {
        bigint equipment_id PK
        bigint lent_by_sponsor_id
        string name
        string category
        string condition
        string ownership_type
        timestamp created_at
    }
    EQUIPMENT_ALLOCATION {
        bigint allocation_id PK
        bigint equipment_id
        bigint promoter_id
        timestamp checkout_at
        timestamp expected_return_at
        timestamp returned_at
    }
    EXPENSE {
        bigint expense_id PK
        bigint recorded_by
        bigint equipment_id
        string description
        decimal amount
        string currency
        date spent_on
        string category
    }
    ACCOUNT ||--o| ADMIN : "is a / specializes"
    ACCOUNT ||--o| PROMOTER : "is a / specializes"
    ADMIN ||--o{ PROMOTER : "reviews / is reviewed by"
    PROMOTER ||--o{ VOTER : "brings / is brought by"
    VOTER ||--o{ FOLLOW_UP : "receives / is about"
    ACCOUNT ||--o{ FOLLOW_UP : "makes / is made by"
    SPONSOR ||--o{ SPONSORSHIP : "gives / is given by"
    ADMIN ||--o{ SPONSORSHIP : "records / is recorded by"
    EQUIPMENT |o--o{ SPONSORSHIP : "is financed by / finances"
    SPONSOR |o--o{ EQUIPMENT : "lends / is lent by"
    EQUIPMENT ||--o{ EQUIPMENT_ALLOCATION : "is checked out in / checks out"
    PROMOTER ||--o{ EQUIPMENT_ALLOCATION : "is responsible for / is assigned to"
    ADMIN ||--o{ EXPENSE : "records / is recorded by"
    EQUIPMENT |o--o{ EXPENSE : "costs / is spent on"
```

### Entities

| Entity | Purpose | Primary key | Links to other entities |
|--------|---------|-------------|-------------------------|
| ACCOUNT | Superclass of every login: email, password, type | `account_id` | — |
| ADMIN | Account of type ADMIN | `account_id` (same as ACCOUNT) | → ACCOUNT |
| PROMOTER | Account of type PROMOTER | `account_id` (same as ACCOUNT) | → ACCOUNT; `reviewed_by` → ADMIN |
| VOTER | One record per person who promised their vote | `voter_id` | `promoter_id` → PROMOTER |
| FOLLOW_UP | Each later contact with a voter: date, method (call, message, in person), outcome (confirmed, undecided, declined, no answer), note | `follow_up_id` | `voter_id` → VOTER; `made_by` → ACCOUNT |
| SPONSOR | An individual who finances the campaign's equipment (phone and/or email) | `sponsor_id` | — |
| SPONSORSHIP | Money a sponsor gave, in USD or LBP | `sponsorship_id` | `sponsor_id` → SPONSOR; `recorded_by` → ADMIN; `equipment_id` → EQUIPMENT (optional) |
| EQUIPMENT | An item the campaign owns, borrows or rents | `equipment_id` | `lent_by_sponsor_id` → SPONSOR (optional, borrowed items only) |
| EQUIPMENT_ALLOCATION | An item checked out to the promoter responsible for it | `allocation_id` | `equipment_id` → EQUIPMENT; `promoter_id` → PROMOTER |
| EXPENSE | Money spent, in USD or LBP | `expense_id` | `recorded_by` → ADMIN; `equipment_id` → EQUIPMENT (optional) |

### Cardinality

| Relationship | Rule |
|--------------|------|
| ACCOUNT is a ADMIN / PROMOTER | Each account is exactly one of the two (**disjoint** and **total**), enforced by `account_type` |
| ADMIN reviews PROMOTER | Each promoter is reviewed by **one and only one** admin; an admin reviews zero or many promoters |
| PROMOTER brings VOTER | Each voter is brought by **one and only one** promoter; a promoter brings zero or many voters |
| VOTER receives FOLLOW_UP | Each follow-up is about exactly one voter; a voter has zero or many follow-ups |
| ACCOUNT makes FOLLOW_UP | Each follow-up is made by exactly one account (a promoter for their own voters, or an admin) |
| SPONSOR gives SPONSORSHIP | Each sponsorship comes from exactly one sponsor; a sponsor gives zero or many |
| ADMIN records SPONSORSHIP / EXPENSE | Each is recorded by exactly one admin |
| EQUIPMENT is financed by SPONSORSHIP / costs EXPENSE | A sponsorship or expense is for zero or one item; an item has zero or many |
| SPONSOR lends EQUIPMENT | A borrowed item is lent by zero or one sponsor |
| EQUIPMENT / PROMOTER in EQUIPMENT_ALLOCATION | Each booking is one item and one responsible promoter; bookings of the same item never overlap |

### Why it looks this way (decisions in order)
1. **One ACCOUNT superclass** (lecture inheritance Option 2/3). The database itself can then guarantee that an email is never both an admin and a promoter. Today only the app checks this.
2. **`reviewed_by`** records *which* admin revoked or restored a promoter; today only *when* is stored. It was then made mandatory: every promoter is reviewed by one and only one admin. With open sign-up, that means a default admin is assigned at sign-up.
3. **The promoter is mandatory for a voter**, instead of optional. This is the lecture's chasm-trap "Solution 2". Today 4 imported entries have no promoter and silently disappear from inner joins.
4. **No junction table.** Because a voter is brought by exactly one promoter and duplicates are refused, PROMOTER–VOTER is one-to-many. A foreign key on VOTER is enough; the earlier VOTER + VOTER_ENTRY pair was merged into one VOTER.
5. **`phone_normalized` is a unique, NOT NULL alternate key**, while `voter_id` stays the primary key, because a phone number can change.
6. **`major` is free text**, following the business rule.
7. **FOLLOW_UP replaces the single comment.** Several conversations with one voter are a repeating value, which the lecture's 1NF "Solution C" puts in its own table. It keeps the full contact history and shows how sure each vote is.
8. **No CAMPAIGN_EVENT.** Sponsors support the campaign as a whole, so events were dropped. Instead, **SPONSOR → SPONSORSHIP** records money (USD or LBP only, never converted) that finances equipment, optionally one item; **EQUIPMENT_ALLOCATION** records which promoter is responsible for an item and when (no overlaps, enforced by a database exclusion constraint); **EXPENSE** keeps money out apart from money in.
9. **Trap check:**
   - **Fan trap:** ADMIN and EQUIPMENT are each the "one" side of several relationships, but every question (who gave what for which item, who had which item) is answered by the table holding the FK, never through ADMIN or EQUIPMENT.
   - **Chasm trap:** the optional item links aren't one: money without an item is for equipment in general, and totals read SPONSORSHIP and EXPENSE directly.
10. **Simplified display:** the diagram shows names, types and PK only, without descriptions or UK/FK markers. Earlier versions had them.

---

## 7. What the ERD analysis found (with proofs)

All of these are in `docs/erd/README.md`, with 13 reproducible proof scripts in `docs/erd/proofs/` (P01–P13). They were run on PostgreSQL 16 against 278 promoters and 23,639 entries of test data.

| Finding | Evidence |
|---------|----------|
| `voters` stored **reports about people**, not people | 5,708 numbers; 674 reported by more than one promoter (before duplicates were blocked) |
| A **transitive dependency** (phone → phone_normalized), so the table is below 3NF | Kept on purpose for fast duplicate search; 0 inconsistent values out of 23,917 rows |
| A **chasm trap** | An inner join loses 4 entries; the app uses left joins (the lecture's "Solution 5") |
| **Admin/promoter separation isn't enforced by the database** | The database accepted an admin with a promoter's email |
| The **phone key on users can be empty** | 73 older accounts without one, all sharing a number with an older account |
| The **counts are correct** | The app's dashboard and all 67 leaderboard rows exactly match an independent SQL calculation |
| The **database blocks races** | Two simultaneous sign-ups both passed the app check, and the unique index stopped one |

The analysis also covers keys (superkeys, candidate, primary, foreign), integrity constraints (entity, referential, domain), normal forms up to BCNF, relational algebra for the calculated values, and the three-schema architecture: the promoter page and admin dashboard are two different views of the same data.

---

## 8. Timeline of decisions and changes

| # | Change | Why |
|---|--------|-----|
| 1 | First version: React + Spring Boot + Neon, email verification, admin approval, duplicates allowed but flagged for admins, branded "Campaign HQ" with a dark theme | Initial requirements |
| 2 | Rebranded with the LAU Tarbawi logos and a light theme | Match the campaign's identity |
| 3 | Renamed to Engineering Tarbawi, including inside the logo picture | Requested |
| 4 | Render crash fixed: works without `JWT_SECRET`; Neon connection string accepted as-is | First deploy failed |
| 5 | Emails switched from SMTP to the Brevo API | Free tier, and works on hosts that block SMTP |
| 6 | Firebase rejected; Render serves everything | Cross-site cookies would break sign-in |
| 7 | Load and edge-case testing (80, later 92 cases), then 14 fixes: campus Wi-Fi lockouts, slow sign-ins, Arabic digits, the sign-up race, the slow export, memory, error codes | Prepare for 50+ simultaneous users |
| 8 | Open sign-up: no verification or approval, email removed, revoke/restore added | Requested |
| 9 | One account per email **or** phone | Stop people signing up twice |
| 10 | ERD work on the `ERD` branch, using only the COE 418 lectures | Course deliverable |
| 11 | `main` created; all branding removed | Requested |
| 12 | **Duplicate voters refused** ("This person was already approached"); old duplicates kept as legacy | Requested |
| 13 | Recommended ERD: voter brought by exactly one promoter → no junction table → simplified display → promoter reviewed by exactly one admin → FOLLOW_UP and CAMPAIGN_EVENT added | Design iterations |
| 14 | Built the recommended design (migration V5): CAMPAIGN_EVENT dropped; SPONSOR, SPONSORSHIP (USD/LBP), EQUIPMENT, EQUIPMENT_ALLOCATION (no overlaps) and EXPENSE added; follow-ups made by promoters (own voters) or admins | `main` |
| 14 | Information Requirements written as 21 simple business rules; major made free text | Course deliverable |

---

## 9. Problems we ran into (short version)

The full list, with evidence, is in `docs/erd/README.md` section 13.

**Database problems**
- **Arabic digits rejected:** 120 of 1,200 submissions failed. Now converted to 0–9.
- **Simultaneous same-email sign-ups gave a 500 error.** Now a clear "already exists".
- **Invalid filter values gave 500 errors.** Now clear 400 errors.
- **Removing PENDING from the status values** required migrating the data first (V2).
- **The new phone key met existing duplicates.** The oldest account keeps the number (V3).
- **"Two migrations with version 2"** came from a stale build folder, not the repository.
- **The chasm trap and the unenforced admin/promoter separation**, found while drawing the ERD.

**App and infrastructure problems**
- **Startup and test fixes:** a missing constructor choice, the mail health check, Spring Security's missing CSRF helper, and offline Maven.
- **Render crash** from a missing `JWT_SECRET`.
- **Campus Wi-Fi lockouts:** 55 of 60 sign-ups were blocked.
- **Slow sign-ins:** 21 s for 60 people.
- **Slow export:** 10 s.
- **Memory** near the 512 MB limit.
- **Test glitches:** the Brevo test mock and fake server, my own test scripts getting rate-limited, and tests reusing data from earlier runs.
- **Someone else's unfinished changes** in the project, discarded after a backup with the user's approval.
- **Old logo files** served from a stale local build.

None of these reached production unfixed.

---

## 10. Open items

Everything in the recommended ERD is built (migration V5). What V5 did to existing data:

| Item | How V5 handled it |
|------|-------------------|
| Accounts | Merged into ACCOUNT + ADMIN / PROMOTER; ids changed, so everyone signs in again once |
| `reviewed_by` | Existing promoters get the first admin; sign-ups too; revoke/restore makes the acting admin the reviewer |
| Promoter accounts sharing phone numbers | The oldest active account keeps the number; later ones are revoked (an admin can restore them) |
| Legacy duplicate voters | The counted record stays; each extra record became a follow-up note on it |
| Imports without a matching promoter | Assigned to a locked placeholder promoter, "Unassigned imports"; new imports must match a promoter |
| Comments | Became each voter's first follow-up |
| Major | Free text (Unknown → empty) |
| Password reset | Not built (never requested); an admin can reset a password in SQL |
| Render branch | Should deploy from `main` (the unbranded version) |
