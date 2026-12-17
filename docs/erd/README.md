# Engineering Tarbawi: Database Design (ERD)

This is the entity-relationship design of the Engineering Tarbawi promoter platform database (PostgreSQL on Neon), together with its analysis and a log of every problem we ran into, each backed by a proof.

It uses only the concepts and notation from the COE 418 lectures:
- Ch2 Conceptual Data Model (ER), parts 1 and 2
- Appendix 2: Fan and Chasm Traps
- Ch3 Logical Data Model (Relational Model)
- Appendix 3: Relational Schema and Keys
- Ch4 DBMS Architecture
- Ch5 Normalization
- Ch6 Relational Algebra

The design describes the database **as it really is**. It was read back from the DBMS catalog of a database built only by the project's migrations `V1__init.sql`, `V2__open_signup.sql` and `V3__unique_user_phone.sql` (see [P01](proofs/P01_catalog.out.txt)).

| File | Contents |
|------|----------|
| [`1-conceptual.mmd`](1-conceptual.mmd) | Conceptual ERD: entities and relationships, no attributes |
| [`2-logical-as-built.mmd`](2-logical-as-built.mmd) | Logical ERD exactly as implemented |
| [`3-logical-recommended.mmd`](3-logical-recommended.mmd) | Recommended ERD after applying the lecture rules (**not implemented**) |
| [`4-evolution.mmd`](4-evolution.mmd) | The V1 schema, before email verification was removed |
| [`img/`](img) | The same diagrams rendered to PNG and SVG with Mermaid CLI |
| [`proofs/`](proofs) | SQL and shell proofs, each with its exact saved output (`*.out.txt`) |

---

## Contents
1. [Notation](#1-notation)
2. [Requirements and entities](#2-requirements-and-entities)
3. [Conceptual ERD](#3-conceptual-erd)
4. [Logical ERD as implemented](#4-logical-erd-as-implemented)
5. [Keys analysis](#5-keys-analysis)
6. [Integrity constraints](#6-integrity-constraints)
7. [Normalization](#7-normalization)
8. [Connection traps](#8-connection-traps)
9. [Derived attributes in relational algebra](#9-derived-attributes-in-relational-algebra)
10. [Three-schema architecture](#10-three-schema-architecture)
11. [Recommended ERD](#11-recommended-erd)
12. [Schema evolution](#12-schema-evolution)
13. [Problems we ran into, with proofs](#13-problems-we-ran-into-with-proofs)
14. [Reproducing the proofs](#14-reproducing-the-proofs)

---

## 1. Notation

The diagrams use **crow's foot notation** in Mermaid Chart, written the same way as the Ch2 Part 1 examples (`PHOTO }o--|| PET : "depicts / is depicted in"`):

| Mermaid end | Crow's foot | (min,max) | Meaning |
|-------------|-------------|-----------|---------|
| `\|o` / `o\|` | O and \| | (0,1) | zero or one (optional one) |
| `\|\|` | \| and \| | (1,1) | exactly one (mandatory one) |
| `o{` / `}o` | O and < | (0,N) | zero or many |
| `\|{` / `}\|` | \| and < | (1,N) | one or many |

- Each relationship label reads both ways ("brings / is brought by"), as on slide 24.
- As in Appendix 2, a minimum of 0 means **optional** participation and a minimum of 1 means **mandatory** participation.
- Inside an entity, each attribute is listed as `type name key "comment"`. `PK` is the primary key, `FK` a foreign key and `UK` an alternate (candidate) key.
- Mermaid can't draw the Ch2 slash notation for derived attributes, so derived attributes are marked "derived" in the comment. In the text they're written `/name`.

---

## 2. Requirements and entities

These are the information requirements from the project brief and the decisions taken during the project. They're written as **business rules**, one of the requirement sources in Ch2 Part 2, slide 3.

1. Promoters sign up with first name, last name, email, phone number and a password. There is no email verification and no admin approval (migration V2).
2. One account per person: the same email, or the same phone number in any format, can't sign up twice (migration V3).
3. Admin accounts are created directly in the database. They sign in with email and password.
4. A promoter records the people (voters) who agreed to vote for the candidate: name, phone, year of study, major and a comment. Year and major default to *Unknown*.
5. Entering a number that already exists is accepted silently for the promoter. Admins see it as a **duplicate**, and duplicates don't count towards the promoter on the leaderboard.
6. Admins can import voters from a spreadsheet. An imported row is linked to a promoter account by email or name; otherwise the typed "Brought By" text is kept.
7. Admins can revoke a promoter, who is then blocked immediately, and restore them later.
8. Admins see statistics, a leaderboard, duplicate groups, and can search, export and delete entries.

**Picking the entities** (the noun method from Ch2 Part 1, slide 5: remove repetitions, keep singular nouns):
- The nouns are promoter, user, account, admin, voter, person, number, phone, name, year, major, comment, spreadsheet, leaderboard and duplicate.
- "User" and "account" are the same thing as **PROMOTER** or **ADMIN**.
- "Person" and "number" are the **VOTER**: a voter is identified by their phone number.
- Name, phone, year, major and comment are **attributes**.
- Leaderboard and duplicate are **derived** from the data (section 9).
- A spreadsheet is a data-entry procedure, not stored data.

**Why YEAR_OF_STUDY and MAJOR are not entities.** Ch2 Part 2, slide 5: "An entity should have more than one instance **and more than one attribute**." A major only has a name; there's nothing else to store about it. So year and major are attributes whose **domain** is fixed (Ch2 Part 2, slide 18): {Unknown, First … Fifth} and {Unknown, Chemical, Industrial, Computer, Electrical, Mechatronics, Petroleum, Mechanical}. They are enforced as domain constraints (section 6). This differs from PET-TYPE in the lecture example, because that entity is shared and could grow attributes.

**Attribute classification** (Ch2 Part 2, slides 18–21):

| Attribute | Kind | Note |
|-----------|------|------|
| PROMOTER name | **Composite**, split | Stored as `first_name` + `last_name` (simple attributes), as the 1NF rule asks |
| VOTER_ENTRY `full_name` | **Composite**, kept whole | Promoters type free-form names (often 3–4 parts in Arabic), so it isn't split; see section 7 |
| phone | Simple, single-valued | One phone per person and per account; there are no multi-valued attributes anywhere |
| `/phone_normalized` | **Derived** (stored) | Computed from `phone` by one fixed rule (section 7, [P06](proofs/P06_functional_dependencies.out.txt)) |
| `/isCounted`, `/isDuplicate`, `/votes`, `/duplicates`, `/rank` | **Derived** (not stored) | Computed on every request (section 9) |
| year_of_study, major, status, source | Simple, with a fixed **domain** | CHECK constraints (section 6) |

---

## 3. Conceptual ERD

![Conceptual ERD](img/1-conceptual.png)

```mermaid
---
title: Engineering Tarbawi - Conceptual ERD (entities and relationships)
---
erDiagram
    ADMIN }o--o{ PROMOTER : "manages / is managed by"
    PROMOTER }o--o{ VOTER : "promotes / is promoted by"
```

ADMIN and PROMOTER are also two kinds of one **ACCOUNT** (generalization, Ch2 Part 2, slide 55). Mermaid can't draw IS-A, so it's described here and shown in the recommended ERD (section 11):
- **Generalization (bottom-up):** both have an email, a password and a creation date, so the superclass ACCOUNT is extracted.
- **Disjoint:** an email belongs to at most one kind of account.
- **Total (mandatory):** every account is either an admin or a promoter.

### Cardinality decisions

Each one is written as a DECISION and a JUSTIFICATION, like Ch2 Part 1, slides 8–13.

**PROMOTER promotes VOTER: many-to-many**

> **DECISION:** Each promoter promotes zero or more voters.
> **JUSTIFICATION:** A new promoter hasn't recorded anyone yet, and an active one records many people.

> **DECISION:** Each voter is promoted by zero or more promoters.
> **JUSTIFICATION:**
> - *More than one:* the same person is often convinced by several promoters (a friend, a classmate). Every extra report is a **duplicate**. Proof: 674 numbers in the test data were reported by more than one promoter ([P07](proofs/P07_entry_is_not_the_person.out.txt)).
> - *Zero:* an imported voter whose "Brought By" text matches no account has no promoter. Proof: 4 such entries exist ([P08](proofs/P08_chasm_trap.out.txt)).

**ADMIN manages PROMOTER: many-to-many**

> **DECISION:** Each admin manages zero or more promoters, and each promoter is managed by zero or more admins.
> **JUSTIFICATION:** Any admin can revoke or restore any promoter. Most promoters are never touched by an admin.

**ACCOUNT is ADMIN or PROMOTER: disjoint and total**

> **DECISION:** Each account is exactly one of {ADMIN, PROMOTER}.
> **JUSTIFICATION:** Admins and promoters sign in on different pages, with different rights. The same email may not be both (requirement 2 also covers admin emails).

---

## 4. Logical ERD as implemented

![Logical ERD as implemented](img/2-logical-as-built.png)

```mermaid
---
title: Engineering Tarbawi - Logical ERD as implemented (migrations V1-V3)
---
erDiagram
    ADMIN {
        bigint id PK "admins.id"
        string email UK "lower(email) unique"
        string password_hash "bcrypt"
        string display_name "nullable"
        timestamp created_at
    }
    PROMOTER {
        bigint id PK "users.id"
        string first_name
        string last_name
        string email UK "lower(email) unique"
        string phone "as typed"
        string phone_normalized UK "derived from phone, nullable"
        string password_hash "bcrypt"
        string status "APPROVED or REJECTED"
        timestamp created_at
        timestamp reviewed_at "nullable"
    }
    VOTER_ENTRY {
        bigint id PK "voters.id"
        string full_name
        string phone "as typed"
        string phone_normalized "derived from phone"
        string year_of_study "UNKNOWN, FIRST..FIFTH"
        string major "UNKNOWN + 7 majors"
        string comment "nullable"
        bigint promoter_id FK "nullable, ON DELETE SET NULL"
        string promoter_label "nullable, imports only"
        string source "FORM or IMPORT"
        timestamp created_at
    }
    PROMOTER |o--o{ VOTER_ENTRY : "brings / is brought by"
```

Entity names map to tables as follows: ADMIN = `admins`, PROMOTER = `users`, VOTER_ENTRY = `voters`. The migration history table `flyway_schema_history` is **metadata** (catalog information about schema versions, Ch4) and not part of the data model.

### How the conceptual model was mapped (Ch3 "Mapping", Ch2 Part 2 "Associative Entities")

1. **PROMOTER promotes VOTER (M:N) becomes the associative entity VOTER_ENTRY.**
   - Ch2 Part 1, slide 30: an M:N relationship "can't be represented directly in the database, so create a junction table".
   - Each row of `voters` is one *report*: "promoter P reported voter V at time T, with this name, year, major and comment".
   - Its identifier is a **surrogate** (`id`), as Ch2 Part 2, slide 49 allows ("either a combination of the identifiers ... or an artificial/surrogate identifier"). The pair (promoter, voter) can't be the key, because the same promoter may report the same person twice.
2. **The VOTER entity was not given its own table.**
   - It is identified only by `phone_normalized` and has no other stored attribute: the name, year and major are reported values that differ between reports (section 7, P07).
   - This is the 1NF "**flatten into rows**" choice (Ch5, Solution B) applied to the M:N.
   - Section 7 discusses its cost. Section 11 shows the recommended design, where duplicates are refused and each voter is brought by exactly one promoter, so a single VOTER table with a foreign key replaces the junction table.
3. **PROMOTER brings VOTER_ENTRY (1:N).** The foreign key `promoter_id` migrates to the "many" side (Appendix 3, "How we choose foreign keys"). It is **NULLABLE** because participation is optional (0,1).
4. **Inheritance ACCOUNT → {ADMIN, PROMOTER}**
   - It uses Ch3 **Option 1**: one relation per subclass, each repeating the superclass attributes (`email`, `password_hash`, `created_at`). Ch3 says this "only works for an inheritance whose subclasses are total", which holds here.
   - Its weakness is that two separate relations can't enforce *disjointness* (section 8.3, [P09](proofs/P09_disjoint_generalization.out.txt)).
5. **ADMIN manages PROMOTER (M:N) is not stored.**
   - Only `users.reviewed_at` (when) and `users.status` (the result) are kept; *which* admin acted is lost.
   - This is an information requirement the schema doesn't represent. Section 11 adds `reviewed_by`.

### Cardinalities as implemented

| Relationship | Participation | Implemented by |
|--------------|---------------|----------------|
| PROMOTER (0,N) ⟶ VOTER_ENTRY | A promoter may have no entries | Nothing to enforce |
| VOTER_ENTRY (0,1) ⟶ PROMOTER | An entry has at most one promoter, possibly none | `promoter_id` NULLABLE FK |
| VOTER (1,N) ⟶ VOTER_ENTRY | A voter exists only through at least one report | Implicit: VOTER is the set π `phone_normalized` (VOTER_ENTRY) |
| VOTER_ENTRY (1,1) ⟶ VOTER | Every report has exactly one number | `phone_normalized` NOT NULL |

---

## 5. Keys analysis

This follows the format of Appendix 3: superkeys, candidate keys, the chosen primary key with its reason, and foreign keys marked NOT NULL or NULLABLE.

### ADMIN(**id**, email, password_hash, display_name, created_at)

| | |
|---|---|
| **Superkeys** | {id}; {id, email}; {lower(email)}; {lower(email), display_name}; … and any superset of a candidate key |
| **Candidate keys** | {id} ← chosen as primary key; {lower(email)} |
| **Primary key** | {id}. It is a short surrogate generated by the system and stable. An email can be changed, and Appendix 3 prefers stable, organization-controlled values. |
| **Alternate key** | {lower(email)}: UNIQUE index `ux_admins_email` with NOT NULL. Ch5: "alternate keys must be declared UNIQUE and NOT NULL explicitly". |
| **Foreign keys** | None |

### PROMOTER = users(**id**, first_name, last_name, email, phone, phone_normalized, password_hash, status, created_at, reviewed_at)

| | |
|---|---|
| **Superkeys** | {id}; {id, phone}; {lower(email)}; {lower(email), status}; {phone_normalized} (where not NULL); … and any superset |
| **Candidate keys** | {id} ← chosen as primary key; {lower(email)}; {phone_normalized}, **only for rows where it isn't NULL** |
| **Primary key** | {id}, for the same reasons as ADMIN. Email and phone can change; the id can't. |
| **Alternate keys** | {lower(email)}: UNIQUE + NOT NULL, so a proper alternate key. {phone_normalized}: UNIQUE but **NULLABLE**, so it isn't a full candidate key under Ch5's rule. 73 legacy accounts have NULL here ([P10](proofs/P10_nullable_alternate_key.out.txt), section 13, problem D6). |
| **Foreign keys** | None stored. The "managed by" relationship to ADMIN is missing (section 4). |

{phone} is **not** a candidate key. The 73 legacy accounts share numbers with older accounts, and different spellings of one number are different `phone` values ([P06](proofs/P06_functional_dependencies.out.txt)).

### VOTER_ENTRY = voters(**id**, full_name, phone, phone_normalized, year_of_study, major, comment, *promoter_id*, promoter_label, source, created_at)

| | |
|---|---|
| **Superkeys** | {id}; {id, phone}; {id, full_name, phone, …} (the full attribute set) … |
| **Candidate keys** | {id} only |
| **Primary key** | {id}, the only candidate key. {phone_normalized} isn't unique: duplicates are allowed on purpose (requirement 5). {phone_normalized, promoter_id} isn't unique either: the same promoter reported the same number more than once in 5,160 cases ([P07](proofs/P07_entry_is_not_the_person.out.txt)). {phone_normalized, promoter_id, created_at} happens to be unique today (0 repeats, P07), but nothing guarantees it, and a three-attribute key is worse than a surrogate by Appendix 3's simplicity rule. |
| **Foreign keys** | {promoter_id} → users(id), **NULLABLE**, `ON DELETE SET NULL`. Participation is optional (0,1): imported rows with no matching account, or entries whose promoter was deleted. This nullable FK on the only path between VOTER and PROMOTER is exactly the chasm-trap pattern Appendix 3 warns about (section 8.2). |

---

## 6. Integrity constraints

These are the Ch3 integrity constraints. Each one is shown being enforced by the DBMS.

| Constraint (Ch3) | Where | Proof |
|------------------|-------|-------|
| **Entity integrity**: a PK can't be NULL | `admins_pkey`, `users_pkey`, `voters_pkey` (BIGSERIAL NOT NULL) | [P02](proofs/P02_entity_and_key_integrity.out.txt) #1: `null value in column "id" ... violates not-null constraint` |
| **Alternate keys**: UNIQUE | `ux_admins_email`, `ux_users_email` on `lower(email)`; `ux_users_phone_normalized` | [P02](proofs/P02_entity_and_key_integrity.out.txt) #2–3: `duplicate key value violates unique constraint "ux_users_email"`; the same for phone. #4 shows two NULL phone keys are accepted. |
| **Referential integrity**: an FK matches a PK or is NULL | `voters_promoter_id_fkey` → users(id), ON DELETE SET NULL | [P03](proofs/P03_referential_integrity.out.txt): an unknown promoter is rejected, NULL is accepted, and deleting a promoter keeps the entry but sets `promoter_id` to NULL |
| **Domain / general constraints** | `ck_voters_year`, `ck_voters_major`, `ck_voters_source`, `ck_users_status`, VARCHAR lengths, defaults | [P04](proofs/P04_domain_constraints.out.txt): SIXTH, BIOLOGY, PENDING and a 161-character name are all rejected; missing values default to UNKNOWN / FORM |
| **Disjoint generalization** | Not enforceable with Option 1 (two relations) | [P09](proofs/P09_disjoint_generalization.out.txt): the DB accepts an admin with a promoter's email. Only the application refuses it. |

Proof [P05](proofs/P05_concurrent_signup_race.out.txt) explains why the UNIQUE alternate keys are **required** even though the application checks first:
1. Two sessions sign up with the same email at the same time.
2. Both checks return `accounts with this email = 0`.
3. Both insert.
4. The UNIQUE index lets exactly one through: `rows ... after both sessions: 1`.

An application check alone (check, then insert) isn't atomic. Only a constraint declared in the schema holds under concurrent users (section 13, problem D3).

---

## 7. Normalization

Ch5 defines four normal forms:
- **1NF**: every value is atomic.
- **2NF**: no partial dependency on part of a candidate key.
- **3NF**: no transitive dependency, meaning a non-prime attribute determined by another non-prime attribute.
- **BCNF**: every determinant is a superkey.

The functional dependencies (FDs) used below were **checked against 23,639 real rows** in [P06](proofs/P06_functional_dependencies.out.txt) and [P07](proofs/P07_entry_is_not_the_person.out.txt).

### ADMIN: in BCNF
- fd1: id → email, password_hash, display_name, created_at
- fd2: lower(email) → id, password_hash, display_name, created_at

Both determinants are candidate keys, so ADMIN is in **BCNF**.

### PROMOTER (users): in 2NF; 3NF or BCNF depending on how its phone key is classed
- fd1: id → all attributes
- fd2: lower(email) → all attributes
- fd3: phone_normalized → all attributes, *for rows where it isn't NULL*
- fd4: **phone → phone_normalized**. It holds: 0 phones map to two keys ([P06](proofs/P06_functional_dependencies.out.txt)).

What fd4 means for the normal form:
- 1NF: yes. The composite name is already split into `first_name` + `last_name`.
- 2NF: yes. Every candidate key is a single attribute, and Ch5 says "only a relation with a composite candidate key can violate 2NF".
- **If `phone_normalized` counts as a candidate key** (prime), fd4 is "non-key determinant → prime attribute". That is *allowed by 3NF but violates BCNF*, exactly like fd4 in the Ch5 DreamHome example.
- **Under Ch5's strict rule** (an alternate key must be NOT NULL), `phone_normalized` is non-prime, because 73 rows are NULL. Then id → phone → phone_normalized is a **transitive dependency, which violates 3NF**.

### VOTER_ENTRY (voters): in 2NF, deliberately not in 3NF
- fd1: id → all attributes
- fd2: **phone → phone_normalized**. It holds: 0 violations out of 23,639 rows.
- **No** FD phone_normalized → full_name / year / major / promoter_id. Of 5,708 numbers, 5,377 were reported with different names, and 674 by more than one promoter ([P07](proofs/P07_entry_is_not_the_person.out.txt)).
  - Those counts are inflated by the synthetic load-test data, which varies names on purpose. The 4-row example in P07 shows the real pattern.
  - This proves VOTER_ENTRY holds **reports**, not people. That's why the reported values belong to the entry.

The normal forms:
- **1NF:** almost. Every cell is single-valued (there are no multi-valued attributes), but `full_name` is a **composite** attribute in the Ch5 sense (name = first + last).
  - It was kept whole on purpose. Voters' names are typed freely by promoters, often with 3–4 parts (e.g. "Mohammad Ali Al Hassan"), so a reliable first/last split isn't possible at entry time.
  - Strict 1NF would split it the way PROMOTER does.
- **2NF:** yes. The only candidate key is the single attribute `id`.
- **3NF:** no. fd2 makes id → phone → phone_normalized a **transitive dependency** between two non-prime attributes.

**Why the transitive dependency was kept.** Ch5, "Decomposition Induces a Price": a 3NF decomposition would move the pair into a relation PHONE(**phone**, phone_normalized) and need a join on every duplicate check. `phone_normalized` is a **derived attribute** stored so it can be indexed (`ix_voters_phone_normalized`), because duplicate detection compares this column on every request.

The redundancy is controlled:
1. **Proof of consistency:** recomputing the rule in SQL gives **0 mismatches** in both tables ([P06](proofs/P06_functional_dependencies.out.txt)).
2. **No update path:** the application never edits a phone after insert, so the *update anomaly* (Ch5, 1NF Solution B) can't arise.
3. **Not mixed with the reported values:** `full_name`, year and major are **not** kept per person, so changing one report never needs to touch the others.

The recommended design (section 11) removes the redundancy at its source: duplicates are refused and each voter is brought by exactly one promoter, so there is one row per person in a single VOTER relation, with `phone_normalized` as its alternate key.

---

## 8. Connection traps

These follow Ch2 Part 2, slides 35–46, and Appendix 2.

### 8.1 Fan trap: none
The red flag is a middle entity on the "one" side of two 1:N relationships that radiate outwards.
- **Current schema:** PROMOTER is on the one side of only one 1:N (to VOTER_ENTRY), so there's no fan.
- **V1 schema (section 12):** PROMOTER was the "one" side of both PROMOTER–EMAIL_VERIFICATION_TOKEN and PROMOTER–VOTER_ENTRY, which is the fan shape. But no question links a token to a voter entry, so the ambiguous cross-product (Appendix 2, Figure 1) never mattered. V2 dropped the token table anyway.

### 8.2 Chasm trap: present, and handled with Solution 5
The path from VOTER to PROMOTER runs through VOTER_ENTRY:
`VOTER (1,1) —< (1,N) VOTER_ENTRY (0,N) >— (0,1) PROMOTER`

There's a **minimum of 0 on the promoter side** (a NULLABLE `promoter_id`). Appendix 3: "a nullable foreign key sitting on the only path between two entities is precisely what creates a chasm trap."

So the question *"who brought this voter?"* has no answer for entries with no promoter. With an INNER JOIN, those entries silently disappear.

Proof [P08](proofs/P08_chasm_trap.out.txt):
- INNER JOIN: 23,635 rows; LEFT OUTER JOIN: 23,639 rows. **4 entries fall into the chasm.**
- `promoter_id` and `promoter_label` are never both set (0 rows). The label only fills the missing path, and these 4 imports had neither.

How each of the Appendix 2 solutions applies:

| Solution | Applies? |
|----------|----------|
| 1. Direct link | There's no third entity to link to directly; the missing fact is *who* brought the voter. |
| 2. Fix the participation | Not as built: an imported row may name an outside volunteer with no account. **Adopted in the recommended ERD** (section 11), where every voter must be brought by exactly one promoter. That removes the chasm trap from the design. |
| 3. Ternary relationship | Not needed. The relationship is binary. |
| 4. Associative entity for history | Already the design: VOTER_ENTRY is the associative entity and keeps every report. |
| **5. Query-level workaround (used)** | Every query that lists entries uses a **LEFT OUTER JOIN**. `VoterRepository.findAllWithPromoterOrdered` uses `left join fetch v.promoter`, and the dashboard falls back to `promoter_label`, then "Imported". So no entry is ever lost from statistics or exports. |

### 8.3 A trap of a different kind: the disjoint IS-A that isn't enforced
This isn't a fan or chasm trap, but it is a semantic gap of the same family. The model says ACCOUNT is *disjoint*, yet the database accepts an ADMIN and a PROMOTER with the same email ([P09](proofs/P09_disjoint_generalization.out.txt)).
- Ch3 Options 3 and 4 (one relation with a discriminator) or Option 2 (a superclass relation with one UNIQUE email) would enforce it.
- Option 1, which is what's implemented, can't.

---

## 9. Derived attributes in relational algebra

These use the Ch6 operators. Let E = VOTER_ENTRY. "Earliest" means ordered by (created_at, id).

```
First      = ρ F ( phone_normalized ℑ MIN(created_at, id) (E) )      -- earliest report of each number
Counted    = E ⋉ First                                               -- /isCounted = true
Duplicates = E − Counted                                             -- /isDuplicate = true
Voters     = δ ( π phone_normalized (E) )                            -- the VOTER entity set
Votes      = promoter_id ℑ COUNT(id) ( Counted )                     -- /votes per promoter
DupCount   = promoter_id ℑ COUNT(id) ( Duplicates )                  -- /duplicates per promoter
```

| Property | Proof |
|----------|-------|
| \|Counted\| = \|Voters\| (one counted vote per distinct number) | [P11](proofs/P11_derived_attributes.out.txt): 5,708 counted votes = 5,708 distinct numbers |
| \|Counted\| + \|Duplicates\| = \|E\| | [P11](proofs/P11_derived_attributes.out.txt): 5,708 + 17,931 = 23,639 |
| The running application computes the same values | [P13](proofs/P13_app_matches_sql.out.txt): the dashboard totals and all 67 leaderboard rows from the app's admin API are **identical** to the SQL definition |

These values are **not stored**. Storing `/votes` or `/isDuplicate` would create an update anomaly: one new entry can change the counted status of an older row from a different promoter. Computing them guarantees they're always consistent.

---

## 10. Three-schema architecture

This is the ANSI-SPARC architecture from Ch4.

| Level | In this system |
|-------|----------------|
| **External views** | *Promoter view:* only their own entries (`/api/promoter/summary`), with **no duplicate information**, as requirement 5 asks; this is the "control of data access" role of an external schema. *Admin view:* all entries with the derived attributes from section 9, the leaderboard and duplicate groups. |
| **Conceptual schema** | The ERDs in sections 3–4: entities, relationships and integrity constraints, the WHAT |
| **Internal schema** | Indexes and access paths, the HOW: `ix_voters_phone_normalized` (duplicate search), `ix_voters_promoter`, `ix_voters_created`, and the unique indexes on `lower(email)`. Hosted on Neon. |

**Logical data independence** in practice:
- **V2** removed two attributes (`email_verified`, `verified_at`) and an entity (EMAIL_VERIFICATION_TOKEN).
- **V3** added an attribute (`phone_normalized`) and a key.

Neither change affected the external views of existing data: promoters' entries and the admin statistics were unchanged.

**Catalog:** [P01](proofs/P01_catalog.out.txt) reads every relation, attribute, domain and constraint above from `information_schema` and `pg_catalog`, the "database about the database" (Ch4).

---

## 11. Recommended ERD

**Implemented on `main` by migration V5** (`V5__recommended_design.sql`). Each change applies a lecture rule to a weakness found above. Following the campaign's decisions, CAMPAIGN_EVENT was dropped and the campaign's resources were added: SPONSOR, SPONSORSHIP, EQUIPMENT, EQUIPMENT_ALLOCATION and EXPENSE.

![Recommended ERD](img/3-logical-recommended.png)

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

| Change | Lecture basis | Fixes |
|--------|---------------|-------|
| One **ACCOUNT** superclass, mapped with Ch3 **Option 2** (a superclass relation plus subclass relations sharing its PK). `account_type` is a discriminator. | Ch2 Part 2 generalization; Ch3 inheritance Options 2/3 | The email is unique across *all* accounts, so the IS-A becomes **disjoint** in the database itself (P09) |
| `PROMOTER.reviewed_by` → ADMIN, **NOT NULL**: each promoter is reviewed by one and only one admin; an admin reviews zero or many promoters | Ch2: every requirement becomes a relationship; Appendix 3: the FK migrates to the many side and is NOT NULL when participation is mandatory | Records **which admin** is responsible for each promoter (lost today). Consequence: with open sign-up, every new promoter must be assigned to an admin when the account is created. |
| `phone_normalized` **NOT NULL** on PROMOTER | Ch5: alternate keys must be UNIQUE **and NOT NULL** | Makes it a true candidate key. The 73 legacy accounts need a decision first: merge, or have an admin pick the owner (P10). |
| **One VOTER entity, no junction table.** VOTER_ENTRY and VOTER are merged into a single VOTER that carries `promoter_id`. | Ch2 Part 1, slide 30: a junction table is only needed for a **many-to-many** relationship. Appendix 3: in a 1:M relationship the FK migrates to the "many" side. | Each voter is brought by one and only one promoter, and duplicates are refused, so PROMOTER–VOTER is **one-to-many**: PROMOTER (1,1) brings VOTER (0,N). There is nothing for a junction table to resolve. One row per person also removes the transitive copies of name, year and major across reports (section 7). |
| **The voter is brought by exactly one PROMOTER**: (0,1) becomes **(1,1)**, `promoter_id` is **NOT NULL**, and `promoter_label` is removed. | Appendix 2 chasm trap, Solution 2 (fix the participation constraint); Appendix 3: on mandatory participation the FK is declared NOT NULL | Removes the chasm trap: every voter traces back to its promoter, and an INNER JOIN loses nothing (P08 lost 4). Consequences: an imported row must match a promoter account (otherwise it's rejected); a promoter with voters can't be deleted (ON DELETE RESTRICT instead of SET NULL), so they are revoked instead, which is how the app already works. |
| `voter_id` primary key; `phone_normalized` **UNIQUE NOT NULL** alternate key | Appendix 3: prefer a short, stable surrogate PK; Ch5: an alternate key is UNIQUE and NOT NULL | The phone identifies the person (one record per number, the duplicate rule) but can change, so it is the alternate key rather than the PK. Today's legacy duplicates would have to be resolved (merged or archived) before migrating. |
| `major` becomes **free text** | Business rule: the major is whatever the promoter types | The fixed list of 8 majors is dropped; the attribute is optional. |
| **New entity FOLLOW_UP** (redistributed from `VOTER.comment`): VOTER (1,1) receives FOLLOW_UP (0,N). Each follow-up has a date, a contact method (call, message, in person), an outcome (confirmed, undecided, declined) and a note. | Ch5 1NF: a value that repeats for one voter (several conversations over time) is a multi-valued attribute; Solution C decomposes it into its own relation with a FK back to the voter | Keeps the history of every contact instead of one overwritten comment, and shows how sure each vote is (latest outcome). A follow-up is about exactly one voter; a voter may have none yet. |
| FOLLOW_UP is **made by** one ACCOUNT: ACCOUNT (1,1) makes FOLLOW_UP (0,N) | Ch2 generalization: a relationship shared by all subclasses attaches to the superclass | Promoters (own voters only, an application rule) and admins (any voter) both record follow-ups; one FK to ACCOUNT covers both without two nullable FKs. |
| **New entity SPONSOR**: an individual (never a company), with a phone and/or an email | Ch2: a new information requirement becomes an entity; Ch5 domain constraint: CHECK (phone or email present); alternate keys `phone_normalized` and `email` are UNIQUE where present | Records who supports the campaign. |
| **New entity SPONSORSHIP** (money only): SPONSOR (1,1) gives SPONSORSHIP (0,N); ADMIN (1,1) records SPONSORSHIP (0,N); EQUIPMENT (0,1) is financed by SPONSORSHIP (0,N) | Ch2 Part 2 associative entity with its own attributes (amount, currency, date); Appendix 3: FKs on the many side, `equipment_id` NULLABLE because the earmark is optional | A sponsor supports the campaign as a whole and finances its equipment, optionally one specific item. `amount > 0`, `currency IN ('USD','LBP')`: the two currencies are never added together. |
| **New entity EQUIPMENT**: owned, borrowed or rented; SPONSOR (0,1) lends EQUIPMENT (0,N) | Ch5 domain and tuple constraints: CHECK (a lender only when `ownership_type = 'BORROWED'`) | Tracks the campaign's material and who lent it. |
| **New entity EQUIPMENT_ALLOCATION**: EQUIPMENT (1,1) is checked out in EQUIPMENT_ALLOCATION (0,N); PROMOTER (1,1) is responsible for EQUIPMENT_ALLOCATION (0,N) | Ch2 Part 2 associative entity resolving the M:N between EQUIPMENT and PROMOTER over time; Ch5 integrity constraint beyond keys | Who is responsible for which item, when. Bookings of one item may never overlap: enforced by an **exclusion constraint** (`btree_gist`, `tstzrange(checkout_at, coalesce(returned_at, expected_return_at))`), which no UNIQUE key can express. |
| **New entity EXPENSE**: ADMIN (1,1) records EXPENSE (0,N); EQUIPMENT (0,1) costs EXPENSE (0,N) | Same as SPONSORSHIP | Money out is kept apart from money in (a $100 sponsorship and $40 + $20 of expenses stay three rows); balances are computed per currency, never stored. |

The PROMOTER ↔ VOTER line shows PROMOTER (1,1) and VOTER (0,N): each voter is brought by exactly one promoter, and a promoter may have brought none yet. The ADMIN ↔ PROMOTER line shows ADMIN (1,1) and PROMOTER (0,N): each promoter is reviewed by exactly one admin, and an admin may review none yet. The VOTER ↔ FOLLOW_UP line shows VOTER (1,1) and FOLLOW_UP (0,N). Optional links (the sponsor who lent an item, the item a sponsorship or expense is for) are drawn with a (0,1) end.

**Trap check for the new entities (Appendix 2).** ADMIN is the "one" side of three 1:N relationships (PROMOTER, SPONSORSHIP, EXPENSE) and EQUIPMENT of three (SPONSORSHIP, EXPENSE, EQUIPMENT_ALLOCATION): fan shapes. None is a fan trap, because no question is answered by going *through* ADMIN or EQUIPMENT: "how much was given for this item" and "who had this item" read SPONSORSHIP and EQUIPMENT_ALLOCATION directly, each of which holds the FK it needs. The optional links (SPONSORSHIP/EXPENSE → EQUIPMENT, EQUIPMENT → SPONSOR) are not chasm traps: money not earmarked for an item is simply for equipment in general, and the finance summary reads SPONSORSHIP and EXPENSE themselves rather than joining through EQUIPMENT, so nothing is lost. The ACCOUNT ↔ subclass lines show (1,1) to (0,1). Mermaid has no IS-A symbol: *disjoint* is enforced by the composite FK (`account_id`, `account_type`) with a fixed `account_type` in each subclass, and *total* by the application creating the account and its subclass row in one transaction.

---

## 12. Schema evolution

![V1 schema](img/4-evolution.png)

| Migration | Change | Data handling |
|-----------|--------|---------------|
| **V1** `init` | ADMIN, PROMOTER (with `email_verified`, `verified_at`, status PENDING/APPROVED/REJECTED), EMAIL_VERIFICATION_TOKEN (1:N from PROMOTER, ON DELETE CASCADE, only the SHA-256 of each token stored), VOTER_ENTRY | — |
| **V2** `open_signup` | Drops EMAIL_VERIFICATION_TOKEN and the two columns; status domain becomes {APPROVED, REJECTED} | Every PENDING account becomes APPROVED *before* the CHECK is replaced; otherwise the new domain constraint would reject existing rows (P04 #3 shows PENDING now fails) |
| **V3** `unique_user_phone` | Adds the derived attribute `phone_normalized` + UNIQUE index | Existing accounts that already shared a number: the oldest keeps the key, the others get NULL. Otherwise creating the index would fail (problem D6). |

---

## 13. Problems we ran into, with proofs

All the problems met while building, testing and deploying the system. Each has its evidence, root cause and fix.
- **Reproduced** means it's re-run by a proof script in [`proofs/`](proofs), with the saved output.
- **Observed** means it's quoted from the error or test output captured when it happened.

Problems D1–D8 are about the database and are explained with lecture concepts. A1–A16 are application, testing and infrastructure problems.

### Database problems

**D1. Phones typed in Arabic digits were rejected** (domain problem)
- *Evidence (observed):* load test, 60 promoters × 20 submissions: `submissions: 1080/1200 ok ... errors: { 'submit -> 400 BAD_REQUEST': 120 }`. Every failure was a number typed as `٠٣ ١٢٣ ٤٥٦`.
- *Root cause:* the **domain** of `phone` (Ch2, slide 18: "the set of allowable values") was defined as ASCII digits only, but Lebanese phones commonly type Arabic-Indic digits. Java's `\D` and the frontend's JavaScript `\D` both treat `٣` as a non-digit.
- *Fix:* Arabic-Indic and Persian digits are converted to ASCII before validation, storage and normalization, in the backend, the frontend and spreadsheet import.
- *Proof:* [P06](proofs/P06_functional_dependencies.out.txt) recomputes the rule (including `translate()` of both digit sets) with 0 mismatches. The edge suite case "Arabic digits" now passes, and the same number in Arabic digits counts as a duplicate of the ASCII form.

**D2. Simultaneous sign-ups with the same email returned "Something went wrong"** (500)
- *Evidence (observed):* `10 simultaneous sign-ups with the same email -> got [201,409,409,409,409,409,500,500,500,500]`.
- *Root cause:* the application checked first, then inserted. Under concurrency both checks pass, and the **alternate key** (UNIQUE `lower(email)`) rejects the later insert with an exception the code didn't handle.
- *Fix:* the unique-violation exception is caught and turned into the normal 409 "already exists".
- *Proof:* **reproduced** in [P05](proofs/P05_concurrent_signup_race.out.txt). Both sessions see `accounts with this email = 0`; one INSERT fails with `duplicate key value violates unique constraint "ux_users_email"`; 1 row remains.

**D3. The UNIQUE constraint is the only real guarantee**
- This is a lesson from D2, now applied to phones as well (V3).
- The edge suite checks that 10 simultaneous sign-ups with one phone give `exactly one 201, rest 409, no 500`, and that there are no duplicate phone keys in the database.
- *Proof:* [P02](proofs/P02_entity_and_key_integrity.out.txt) #2–3 show the DBMS rejecting both.

**D4. Invalid filter values caused 500 errors instead of 400**
- *Evidence (observed):* `admin: invalid year filter -> 400 <-- got {"status":500 ...}`, and likewise for `promoterId=abc`, `/voters/abc`, `status=BOGUS`.
- *Root cause:* a value outside an attribute's **domain** is a client error, but the conversion failure fell into the generic error handler.
- *Fix:* type-mismatch errors map to 400 "Invalid value for 'year'". The DB-side domain constraints stay as the last line of defence ([P04](proofs/P04_domain_constraints.out.txt)).

**D5. Removing PENDING from the status domain had to migrate the data first**
- *Root cause:* changing a **domain constraint** (V2) while rows still hold the removed value would make `ADD CONSTRAINT` fail.
- *Fix:* V2 first updates PENDING → APPROVED, then replaces the CHECK.
- *Evidence (observed), run against a database with 66 unverified, 1 pending and 1 revoked account:* `Migrating schema "public" to version "2 - open signup"` → `APPROVED 127, REJECTED 1`, and the token table and both columns were gone.
- *Proof:* [P04](proofs/P04_domain_constraints.out.txt) #3, where PENDING is now rejected.

**D6. The new phone alternate key met existing duplicates** (V3)
- *Root cause:* a candidate key requires uniqueness (Ch3/Ch5), and `CREATE UNIQUE INDEX` fails if the data already violates it. The test database had 197 accounts, 11 of them sharing one number.
- *Fix:* the oldest account keeps `phone_normalized`; the others get NULL and still sign in by email. *Observed:* `users=197, with phone key=124, distinct keys=124`.
- *Consequence:* the key is NULLABLE, so it's not a full candidate key in Ch5's sense (sections 5 and 7).
- *Proof:* [P10](proofs/P10_nullable_alternate_key.out.txt) shows 73 accounts without a key today, all 73 sharing their number with an older owner. [P02](proofs/P02_entity_and_key_integrity.out.txt) #4 shows a UNIQUE index accepts several NULLs.

**D7. The same number was migrated twice: "Found more than one migration with version 2"**
- *Evidence (observed):* the app refused to start, with `FlywayException: Found more than one migration with version 2`.
- *Root cause:* uncommitted work left behind by another session (A13) had compiled `V2__open_signup_phone_login.sql` into the local build folder `target/`. The schema-version **metadata** (`flyway_schema_history`, a catalog-like table, Ch4) identifies versions by number, so two files with version 2 are ambiguous.
- *Fix:* a clean rebuild (`mvn clean`). `target/` isn't in git, so production was never affected.
- *Proof:* **reproduced** in [P12](proofs/P12_duplicate_migration_version.out.txt).

**D8. The chasm trap and the non-enforced disjointness**
- These are the design-level problems found while drawing this ERD: sections 8.2 and 8.3.
- *Proofs:* [P08](proofs/P08_chasm_trap.out.txt) (4 entries lost by an INNER JOIN) and [P09](proofs/P09_disjoint_generalization.out.txt) (an admin with a promoter's email is accepted).

### Application, testing and infrastructure problems

| # | Problem | Evidence (observed) | Root cause | Fix |
|---|---------|---------------------|------------|-----|
| A1 | The backend wouldn't start locally | `Failed to instantiate [com.elections.promoter.common.PhoneNormalizer]: No default constructor found` | Two constructors, so Spring couldn't choose one | `@Autowired` on the production constructor |
| A2 | Health check DOWN | `MailHealthIndicator: Mail health check failed ... failed to connect, no password specified?` | Mail health check enabled without SMTP | Turned the mail health check off (mail removed entirely later) |
| A3 | No SPA CSRF helper in Spring Security 6.5 | `javap ... CsrfConfigurer \| grep -i spa` returned nothing | `csrf.spa()` doesn't exist in that version | Wrote `SpaCsrfTokenRequestHandler` (double-submit cookie) |
| A4 | Offline Maven build failed | `Cannot access central ... in offline mode ... plexus-interpolation:jar:1.26 has not been downloaded` | The resources plugin wasn't in the local cache | Built online once |
| A5 | **Render crash: `JWT_SECRET must be set to at least 32 characters`** (reported by the user) | `IllegalStateException ... JwtService.<init>` → `Exited with status 1` | The environment variable wasn't set on Render | Starts with a random key and a warning; a too-short secret still fails clearly |
| A6 | Neon gives `postgresql://user:pass@host/db`, but JDBC needs `jdbc:postgresql://` | Found before it failed | Driver URL format | `DatabaseUrlEnvironmentPostProcessor` converts it; unit-tested |
| A7 | **Shared campus Wi-Fi blocked people** | `60 registrations from one IP -> { '201': 5, '429': 55 }`, `60 logins -> { '200': 20, '429': 40 }` | Brute-force limits were per IP, and one campus is one IP | Generous per-IP limits; per-account limits stop guessing. After: 60/60 and 60/60. |
| A8 | **60 simultaneous logins took 21 s** | `login burst: 21.3s total, p50=12802ms` (1 CPU core) | bcrypt cost 12 is CPU-heavy | Cost 10 (OWASP minimum), with automatic re-hash on login. After: 6.0 s. |
| A9 | Excel export took 10 s for 6,086 rows | `export ... (6086 rows, 10001 ms)` | `autoSizeColumn` measures every cell | Streaming workbook with tracked widths. After: `1507 ms`. |
| A10 | Memory near the 512 MB limit | Peak RSS 497 MB; native memory: heap 256, metaspace 88, symbol 38, code 24, class 18, threads 10 MB | ~200 MB of fixed JVM/library overhead | Heap 45% of RAM, SerialGC, 50 threads. Peak 367 MB, and survived 42,000 entries with a 200 MB heap. |
| A11 | Brevo email test hit the real network | `I/O error on POST ... Unable to tunnel through proxy ... 502` | The sender replaced the test's mock request factory | Timeouts moved to the caller; the mock now intercepts |
| A12 | The fake Brevo server dropped Java's requests | `SocketException: Unexpected end of file from server` | Java sent chunked bodies without Content-Length | `BufferingClientHttpRequestFactory` |
| A13 | **Someone else's unfinished work in the project** | 28 uncommitted files (phone-number login, optional email), edited 17:00–17:04 | Another session editing the same checkout | Asked the user; they chose "discard and redo". A backup patch (1,827 lines) was kept before resetting. |
| A14 | My own tests got rate-limited | `admin login now -> 429 RATE_LIMITED`; the browser test timed out | The test scripts exceeded the 8-logins-per-10-minutes admin limit | Restart between runs (the limiter works as designed) |
| A15 | Test-only false failures | `imported rows linked ... got "40000"`; `10 simultaneous ... same phone -> got [201×5, 409×5]`; `strict mode violation ... resolved to 2 elements` | Fixed values reused across runs; `Date.now()` computed per iteration; two "Lina Haddad" accounts | Unique values per run; compute the phone once; search by email |
| A16 | Tooling slips | `pkill -f` killed its own shell (exit 144); a Playwright selector `Approve` matched the "Awaiting approval" tab; `git rev-parse --short A B` (`fatal: Needed a single revision`) stopped a commit; local Postgres stopped after a container restart (`Connection refused`) | Pattern matched the shell's own command line; substring match; wrong git syntax; no restart of the service | Stop scripts in separate files; `exact: true`; one revision per call; `pg_ctlcluster 16 main start` |

None of A13–A16 reached the repository or production. Each was caught before a commit.

---

## 14. Reproducing the proofs

```bash
# 1. A schema-only database built from the migrations
createdb erd_fresh
for f in backend/src/main/resources/db/migration/V*.sql; do psql -v ON_ERROR_STOP=1 -d erd_fresh -f "$f"; done

# 2. Run every proof (a second database with data is used for P05-P11; the jar is only needed for P12)
docs/erd/proofs/run_all.sh erd_fresh <database-with-data> backend/target/promoter-platform-1.0.0.jar

# 3. P13 needs the app running on the data database
docs/erd/proofs/P13_app_matches_sql.sh <database-with-data> http://localhost:8080 <admin-email> <admin-password>
```

- Every statement that tries to break a rule runs inside `BEGIN … ROLLBACK`, so the proofs leave the data unchanged.
- The saved outputs in `proofs/*.out.txt` came from PostgreSQL 16.15 on 2026-10-20.
- The data database held the load-test data: 278 promoters and 23,639 entries.
- To re-render the diagrams: `npx -p @mermaid-js/mermaid-cli mmdc -i docs/erd/2-logical-as-built.mmd -o docs/erd/img/2-logical-as-built.png`.
