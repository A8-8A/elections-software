# ERD and Logical Data Model

This is the design behind `database/01_schema.sql` and the app's Flyway migrations. Use it as the starting point for the ERD and LDM sections of the report.

## 1. ERD (conceptual)

```mermaid
erDiagram
    ACCOUNT ||--o| ADMIN : "is a (disjoint)"
    ACCOUNT ||--o| PROMOTER : "is a (disjoint)"
    ADMIN ||--o{ PROMOTER : reviews
    PROMOTER ||--o{ VOTER : brings
    VOTER ||--o{ FOLLOW_UP : "has"
    ACCOUNT ||--o{ FOLLOW_UP : makes
    SPONSOR ||--o{ SPONSORSHIP : gives
    ADMIN ||--o{ SPONSORSHIP : records
    EQUIPMENT |o--o{ SPONSORSHIP : "earmarked for"
    SPONSOR |o--o{ EQUIPMENT : lends
    EQUIPMENT ||--o{ EQUIPMENT_ALLOCATION : "checked out in"
    PROMOTER ||--o{ EQUIPMENT_ALLOCATION : "responsible for"
    ADMIN ||--o{ EXPENSE : records
    EQUIPMENT |o--o{ EXPENSE : "spent on"

    ACCOUNT { bigint account_id PK
              string email UK
              string password_hash
              string account_type
              timestamptz created_at }
    ADMIN { bigint account_id PK,FK
            string display_name }
    PROMOTER { bigint account_id PK,FK
               string first_name
               string last_name
               string phone
               string phone_normalized
               string status
               bigint reviewed_by FK
               timestamptz reviewed_at }
    VOTER { bigint voter_id PK
            string full_name
            string phone
            string phone_normalized UK
            string year_of_study
            string major
            string source
            timestamptz created_at
            bigint promoter_id FK }
    FOLLOW_UP { bigint follow_up_id PK
                bigint voter_id FK
                bigint made_by FK
                timestamptz follow_up_date
                string contact_method
                string outcome
                string note }
    SPONSOR { bigint sponsor_id PK
              string first_name
              string last_name
              string phone
              string email }
    EQUIPMENT { bigint equipment_id PK
                string name
                string category
                string condition
                string ownership_type
                bigint lent_by_sponsor_id FK }
    SPONSORSHIP { bigint sponsorship_id PK
                  bigint sponsor_id FK
                  bigint recorded_by FK
                  bigint equipment_id FK
                  numeric amount
                  string currency
                  date received_on }
    EQUIPMENT_ALLOCATION { bigint allocation_id PK
                           bigint equipment_id FK
                           bigint promoter_id FK
                           timestamptz checkout_at
                           timestamptz expected_return_at
                           timestamptz returned_at }
    EXPENSE { bigint expense_id PK
              bigint recorded_by FK
              bigint equipment_id FK
              string description
              numeric amount
              string currency
              date spent_on
              string category }
```

### Cardinalities and participation

| Relationship | Cardinality | Participation |
|---|---|---|
| ACCOUNT is-a ADMIN / PROMOTER | 1 : 0..1 each | **Total and disjoint**: every account is exactly one admin or one promoter (`account_type` + composite FK) |
| ADMIN reviews PROMOTER | 1 : N | Promoter **total** (`reviewed_by NOT NULL`); admin partial (Maya reviews no one) |
| PROMOTER brings VOTER | 1 : N | Voter **total** (`promoter_id NOT NULL`); promoter partial (Tala has no voters yet) |
| VOTER has FOLLOW_UP | 1 : N | Follow-up **total**, existence-dependent (ON DELETE CASCADE); voter partial |
| ACCOUNT makes FOLLOW_UP | 1 : N | Follow-up total; account partial |
| SPONSOR gives SPONSORSHIP | 1 : N | Sponsorship total; sponsor partial |
| ADMIN records SPONSORSHIP / EXPENSE | 1 : N | Sponsorship / expense total |
| EQUIPMENT earmarked by SPONSORSHIP / EXPENSE | 0..1 : N | Both sides partial (`equipment_id` nullable, ON DELETE SET NULL) |
| SPONSOR lends EQUIPMENT | 0..1 : N | Partial; only allowed when `ownership_type = 'BORROWED'` (CHECK) |
| EQUIPMENT checked out to PROMOTER (EQUIPMENT_ALLOCATION) | M : N with attributes, resolved by EQUIPMENT_ALLOCATION | Allocation total on both FKs; bookings of one item never overlap (EXCLUDE) |

## 2. Logical data model (relations)

Primary keys are **bold**, foreign keys are *italic*.

- ACCOUNT(**account_id**, email, password_hash, account_type, created_at). Also unique: lower(email); (account_id, account_type)
- ADMIN(***account_id***, account_type, display_name). FK (account_id, account_type) → ACCOUNT
- PROMOTER(***account_id***, account_type, first_name, last_name, phone, phone_normalized, status, *reviewed_by*, reviewed_at). FK (account_id, account_type) → ACCOUNT; reviewed_by → ADMIN; unique phone_normalized among APPROVED
- VOTER(**voter_id**, full_name, phone, phone_normalized, year_of_study, major, source, created_at, *promoter_id*). Unique phone_normalized; promoter_id → PROMOTER
- FOLLOW_UP(**follow_up_id**, *voter_id*, *made_by*, follow_up_date, contact_method, outcome, note). voter_id → VOTER (CASCADE); made_by → ACCOUNT
- SPONSOR(**sponsor_id**, first_name, last_name, phone, phone_normalized, email, created_at). Unique phone_normalized, lower(email) when present
- EQUIPMENT(**equipment_id**, *lent_by_sponsor_id*, name, category, condition, ownership_type, created_at)
- SPONSORSHIP(**sponsorship_id**, *sponsor_id*, *recorded_by*, *equipment_id*, amount, currency, received_on, note, created_at)
- EQUIPMENT_ALLOCATION(**allocation_id**, *equipment_id*, *promoter_id*, checkout_at, expected_return_at, returned_at, created_at)
- EXPENSE(**expense_id**, *recorded_by*, *equipment_id*, description, amount, currency, spent_on, category, created_at)
- PROMOTER_STATUS_LOG(**log_id**, *promoter_id*, old_status, new_status, *changed_by*, changed_at): audit table filled by a trigger (06)

### Mapping decisions

- **Generalization (ACCOUNT → ADMIN, PROMOTER):** mapped as one table for the superclass plus one table per subclass sharing its key ("class table" mapping). Login data lives in one place, so emails are unique across both kinds, and each subclass keeps only its own attributes (no NULL columns). Disjointness is enforced by `account_type` in the FK.
- **1:N relationships:** an FK on the N side (`promoter_id`, `reviewed_by`, `voter_id`, …).
- **M:N EQUIPMENT–PROMOTER with attributes:** its own relation, EQUIPMENT_ALLOCATION, with a surrogate key, because the same promoter can borrow the same item several times.
- **Surrogate keys** (BIGSERIAL) everywhere: natural candidates (email, phone) can change, and every FK stays one small integer.
- **Derived data is not stored:** a voter's status is the outcome of their latest follow-up and is computed (view `v_voter_status`, function `voter_status`), so it can never disagree with the follow-ups.
- **Currencies are never converted:** USD and LBP are kept apart and summed per currency.

### Normalization (3NF / BCNF)

Every relation is in **BCNF**, and therefore also in 3NF:

- **1NF:** all attributes are atomic. There are no lists. Follow-ups, sponsorships and allocations are separate rows, not repeated columns.
- **2NF:** every key is a single column (surrogate), so no attribute can depend on part of a key.
- **3NF / BCNF:** in each relation the only non-trivial functional dependencies have a key on the left:
  - VOTER: voter_id → all; phone_normalized → all (candidate key, UNIQUE). Promoter data (name, phone) is *not* copied into VOTER; it is reached through promoter_id, which avoids the transitive dependency voter_id → promoter_id → promoter name.
  - ACCOUNT: account_id → all; lower(email) → all (candidate key).
  - FOLLOW_UP, SPONSORSHIP, EXPENSE, ALLOCATION: the surrogate id is the only determinant. Who made a follow-up, or which sponsor gave money, is stored once as an FK.
  - **The one deliberate exception is phone_normalized.** The dependency `phone → phone_normalized` holds (the value is computed from phone).
    - In VOTER this is still BCNF. phone_normalized is UNIQUE, so phone determines the whole row and is a superkey.
    - In PROMOTER and SPONSOR, phone is not a key (a revoked promoter may share a number), so strictly it is a transitive dependency and breaks 3NF.
    - It is kept on purpose, as controlled denormalization. A UNIQUE index can only enforce "one record per person" on a stored column. On VOTER and PROMOTER, the trigger `trg_fill_phone_normalized` (06) recomputes the value on every insert and every update of either column, so the two can't drift apart. On SPONSOR the app computes it, and a CHECK requires both columns to be NULL or non-NULL together.
    - Without the column, the alternative is a unique *expression* index on `normalize_phone(phone)`. Explain this trade-off in the report.
