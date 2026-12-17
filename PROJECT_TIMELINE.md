# COE 418 Project: timeline and where everything is

Team: Ali Al Ameer Amhaz, Mohamad Azan, Hashem Jawad
Project: Election Promoter Voting Platform (React + Spring Boot + PostgreSQL on Neon, hosted on Render)
GitHub: `A8-8A/elections-software`, branch **`main`** (the only branch left; all the others were merged in and deleted)

---

## 1. Timeline (which chat did what)

| When | Chat title | What happened | Where the result is now |
|---|---|---|---|
| 6 Oct 2026 | **Election promoter voting platform** | Built the whole web app: sign-up/login, promoters log voters, admin dashboard, Excel import/export. Deployed on Render with a Neon database. Email via Brevo. | `frontend/`, `backend/` on `main` |
| 20–21 Oct | same chat | Removed all logos and branding. One voter per phone number. | `main` |
| 23 Nov | same chat | Big redesign (migration V5): accounts split into admin/promoter, follow-ups, sponsors, sponsorships, equipment, equipment loans, expenses. You made a Neon backup branch called `backupo` first, then it was deployed. New ERD drawn. | `main`; ERD pictures in `docs/erd/img/` |
| 17 Dec, 18:51 | **Program presentation with architecture slides** | Made the deck. Re-split it so the 3 presenters get 6 / 5 / 5 slides. Rethemed it with the app's colours and added 11 real screenshots. 20 slides. | `presentation/Election-Promoter-Platform.pptx` on `main` |
| 17 Dec, 18:57 | **Project evaluation, data samples, SQL files** | Checked the project against the handout and wrote what was missing: the 7 numbered SQL scripts, sample data, the Java SQL-injection demo, `ERD_LDM.md`, README run steps. Then simplified the scripts (they all run start to finish now, no example outputs). Moved everything to `main` with you as author. | `database/01…07_*.sql`, `database/demo/SqlInjectionDemo.java`, `docs/ERD_LDM.md`, `README.md` on `main` |
| 17 Dec, 19:27 | **Report formatting and content** | Rewrote the IEEE report as a finished project (not an "update"), added all 3 names, then cut it from 9 to 5 pages to fit the brief (3–5 pages). | **Not on GitHub.** Only as download cards in that chat: `Election-Platform-Project-Report-IEEE.docx` and `.pdf` (the last ones sent, at 20:27) |
| 17 Dec, 20:32 | this chat | This timeline. | `PROJECT_TIMELINE.md` |

Chats that are **not** this project: Git learning tool, LinkedIn skills, Instagram visualizer, Project GitHub portfolio, Project documentation and upload, and "ASCII Video Database project" (24 Sep, a different database idea that wasn't used).

---

## 2. Material vs. what the handout grades (100 pts)

| Handout item | Pts | Where it is | Status |
|---|---|---|---|
| ERD | 8 | `docs/erd/img/1-conceptual.png`, `3-logical-recommended.png`; also in report | Done |
| LDM, 3NF/BCNF | 7 | `docs/ERD_LDM.md`; report | Done |
| Schema + 20+ rows, runs from scratch | 6 | `database/01_schema.sql`, `02_data.sql` | Done |
| Joins & aggregation (5+) | 8 | `database/03_joins_aggregation.sql` (10 queries) | Done |
| Subqueries incl. division (5+) | 8 | `database/04_subqueries.sql` (7 queries) | Done |
| Views (2+) | 4 | `database/05_views_indexes.sql` (3 views) | Done |
| Triggers / procedure / function | 8 | `database/06_triggers_functions_procedures_transactions.sql` (3 triggers, 1 procedure, 2 functions) | Done, **but the report says there are none** (see 3.1) |
| Indexes (3+, one composite) | 3 | `database/05_views_indexes.sql` (5 indexes) | Done |
| Transactions + ACID | 3 | `database/06_…sql` | Done |
| Security / SQL injection | 8 | `database/07_security.sql`, `database/demo/SqlInjectionDemo.java` | Done |
| Front end | 10 | `frontend/` + `backend/`, live on Render | Done |
| Report (IEEE PDF) | 10 | Report chat download only | **Needs updating** (see 3.1, 3.3, 3.5) |
| Presentation | 8 | `presentation/Election-Promoter-Platform.pptx` | **Missing the SQL part** (see 3.4) |
| Demo & Q&A | 9 | live app + SQL scripts | Practise |

Submission ZIP must hold: report PDF, presentation, `01_schema.sql` … `07_security.sql`, front-end code, README with run steps **and team roles**.

---

## 3. Problems found while lining the chats up

1. **The report and the SQL scripts disagree.** The report chat and the SQL chat ran at the same time on 17 Dec and never saw each other's work. The report says "your database doesn't use any triggers", but `06_…sql` now has 3 triggers, a procedure and 2 functions. The report also doesn't describe the joins, subqueries, views, indexes, transactions, GRANT/REVOKE or the injection demo, which together are 42 of the 100 points.
2. **README team roles are still placeholders** (`_Name 1_` … `_Name 4_`, and there are 4 rows for a 3-person team). Fill in the three names and who did what.
3. **No "tests and results" evidence.** The example outputs were removed from the SQL files on purpose. You need screenshots of the queries running for the report.
4. **The presentation was made before the SQL scripts existed.** Its 20 slides cover the program, architecture, hosting, tables, ERD and code. None of them covers queries, triggers, transactions, GRANT/REVOKE or the injection demo, and the demo grade asks you to show every feature live.
5. **The report is not saved anywhere permanent.** It only exists as a download card in the "Report formatting and content" chat. Download the latest `.docx` and `.pdf` (sent at 20:27) and keep them with the project.
6. **Old ZIP is out of date.** The `COE418_database_material.zip` sent at 20:00 in the SQL chat is from before the scripts were simplified. Use the files on `main` instead.
7. **Running `06_…sql` twice adds an extra $12 battery expense each time.** Run `01` then `02` to reset before the demo.
8. **The report's personal-experience paragraph was written for you.** Check it matches what the three of you actually did.
