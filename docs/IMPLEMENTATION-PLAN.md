# Implementation Plan — SMKKJ KOKU

**Status:** Active step-by-step build roadmap  
**Application:** `SMKKJ_KOKU_APP` (App ID `109`, Workspace `SMKKJ_KOKU`, Oracle APEX 26.2 APEXLang)  
**References:** [PRD.md](./PRD.md), [ARCHITECTURE.md](./ARCHITECTURE.md), [DATABASE.md](./DATABASE.md), and [APEX-PAGES.md](./APEX-PAGES.md)

## Overview

This document turns the planning docs into an ordered implementation sequence — starting with the **4 SQL lifecycle scripts** under `database/` and progressing through APEX supporting objects, security, Bahasa Melayu localization, pages, and UAT.

---

## Phase 0 — Open Decisions Gate

Before locking production behavior, review open items in [PRD.md Section 8](./PRD.md) and [DATABASE.md Section 7](./DATABASE.md):

| Can Build Now | Keep Gated Until School Confirms |
| --- | --- |
| Core 12-table schema (`database/01_INSTALL.sql`), subtype/overlap/composite-FK rules | RM10 fee amount, "one-time" uniqueness, exemptions, cancellations, and receipt rules (`KOKU_PAYMENT` UI pages `80`, `81`, `94`) |
| Starter localization, real server-side authorization schemes, dashboard & core reports | Multi-advisor (`M:N`) junction table (schema defaults to `1:N` `ADVISOR_TEACHER_ID`) |
| Core pages (`10`–`71`, `90`–`93`, `100`–`103`) | Student/guardian self-service accounts, external SSO provider details, formal retention/export policy |

---

## Phase 1 — Database Foundation (`database/` SQL Lifecycle)

All standalone SQL lifecycle scripts live in `database/` so they can be verified against Oracle Database `19c+` **before** wiring them into APEX supporting objects.

| Script | Purpose | Dev / Staging | Production | Key Rule |
| --- | --- | --- | --- | --- |
| [`01_INSTALL.sql`](../database/01_INSTALL.sql) | Idempotently creates 12 `KOKU_` tables, 8 indexes, 4 triggers, and 2 dashboard views | Yes | Yes | Inserts **zero** rows; safe to re-run |
| [`02_SEED_DATA.sql`](../database/02_SEED_DATA.sql) | Inserts minimal synthetic SMK Kampung Jawa test data (`MERGE` / existence checks) | Yes (optional) | **NEVER** | No real PII, no `KOKU_PAYMENT` rows, **never** wired into APEX `supporting-objects` |
| [`03_DROP_ALL.sql`](../database/03_DROP_ALL.sql) | Drops all `KOKU_` views, triggers, and tables in dependency order | Yes (reset only) | **NEVER** | No `PURGE` (preserves Recycle Bin recovery); ignores missing objects |
| [`04_VALIDATE.sql`](../database/04_VALIDATE.sql) | Read-only inventory + rollback-safe boundary-case PL/SQL test suite | Yes | Yes (non-destructive) | Uses `SAVEPOINT` + `ROLLBACK TO`; raises `-20999` on any failure |

### Recommended Run Order (Dev / Staging)

1. Run `database/01_INSTALL.sql` (creates schema objects; verify zero errors).
2. Run `database/04_VALIDATE.sql` (confirms 12 tables, 2 views, 4 enabled triggers, 8 indexes, 0 invalid objects, and all boundary tests `[PASS]`).
3. *(Optional, Dev/Staging only)* Run `database/02_SEED_DATA.sql` to populate minimal synthetic records for UI development.
4. *(Reset only, Dev/Staging only)* Run `database/03_DROP_ALL.sql`, then repeat from step 1.

### How to Execute

- **Oracle APEX SQL Workshop:** Open **SQL Workshop → SQL Scripts**, upload the script (`01_INSTALL.sql` first), click **Run**. Check **Script Output** for `DBMS_OUTPUT` results when running `04_VALIDATE.sql`.
- **SQL Developer / VS Code SQL Developer Extension:** Connect to the target schema, run `SET SERVEROUTPUT ON;`, then execute the script as a script (`F5`).
- **SQLcl CLI:**
  ```sql
  SET SERVEROUTPUT ON
  @database/01_INSTALL.sql
  @database/04_VALIDATE.sql
  -- Dev/Staging only:
  @database/02_SEED_DATA.sql
  ```

> **Notes for Oracle Autonomous Database & SQLcl:**
> - Prefer `TP` or `LOW` database services for APEX/OLTP development. `02_SEED_DATA.sql` and `04_VALIDATE.sql` also explicitly disable Parallel DML (`ALTER SESSION DISABLE PARALLEL DML;` + `/*+ DISABLE_PARALLEL_DML */`) to prevent `ORA-12839` on `HIGH`/`MEDIUM` services.
> - Ensure the target schema user (e.g., `KOKU_SMKKJ`) has tablespace quota granted by `ADMIN`/DBA: `ALTER USER KOKU_SMKKJ QUOTA UNLIMITED ON DATA;`
> - In SQLcl, run scripts with `@database/...` rather than pasting blocks into `SQL>` (pasting can trigger `END;;` `PLS-00103` when `/` re-executes the buffer).
> - On this workspace, SQLcl is not yet installed on `PATH`, so these scripts should be executed against your target Oracle schema once connected.

---

## Phase 2 — APEX Supporting Objects, Security & Localization *(Implemented in `.apx` — Pending Import)*

Status: Implemented in `smkkj koku app/`; `apex validate` and APEX import have **not** been run from this workspace yet (SQLcl is not installed on `PATH`).

1. **Supporting Objects (`smkkj koku app/supporting-objects/`):**
   - Mirrored `database/01_INSTALL.sql` into `supporting-objects/install-scripts.apx` (`installScript` component, zero seed rows).
   - Mirrored `database/03_DROP_ALL.sql` into `supporting-objects/deinstall-script.sql` (no `PURGE`).
   - Updated `supporting-objects/supporting-objects.apx` with `prerequisites`, `installation.objectNames`, and `advanced.includeInAppExport: autoInstall`.
   - `database/02_SEED_DATA.sql` is **not** wired into supporting objects.
2. **ACL Roles, Server-Side Authorization & App Hardening:**
   - Added `smkkj koku app/shared-components/acl-roles.apx` (`Pentadbir Kokurikulum`, `Guru Penasihat`, `Pembaca`).
   - Replaced the starter `return true;` stub in `smkkj koku app/shared-components/authorizations.apx` with real role-based schemes (`administration-rights`, `advisor-or-admin-rights`, and fail-closed `app-access-rights` via `apex_acl.has_user_any_roles`).
   - Hardened `smkkj koku app/application.apx`: app name `SMKKJ KOKU`, `authorization { scheme: @app-access-rights }`, `allowBotAccess: false`, `allowFeedback: false`, `globalization { primaryLanguage: ms }`.
3. **Bahasa Melayu Localization of Starter Pages & Shared Components:**
   - Replaced `pages/p00001-home.apx` with `pages/p00001-papan-pemuka.apx` (`Papan Pemuka`, hero + `Ringkasan Kokurikulum` [admin-only] + `Aktiviti Akan Datang`).
   - Localized `pages/p09999-login.apx`, `shared-components/lists/navigation-menu.apx`, `navigation-bar.apx`, `breadcrumbs/breadcrumb.apx`, and `lovs/boolean.apx`.
4. **Required Post-Import Step (Fail-Closed ACL):**
   - After importing App `109`, assign your own username the `Pentadbir Kokurikulum` role in **APEX App Builder → Shared Components → Application Access Control → User Role Assignments** (or run `APEX_ACL.ADD_USER_ROLE` in SQLcl/SQL Workshop) before signing in.

---

## Phase 3 — Master Data & Memberships (Pages `10`–`41`)

- Build `Senarai Murid` / `Profil Murid` (`10`–`11`), `Senarai Guru` / `Profil Guru` (`20`–`21`), and `Kumpulan Kokurikulum` / `Butiran Kumpulan` (`30`–`31`).
- Ensure creating a group inserts the matching subtype row (`KOKU_CLUB`, `KOKU_UNIFORMED_BODY`, or `KOKU_SPORTS_TEAM`) in the **same transaction**.
- Build `Keahlian Murid` / `Rekod Keahlian` (`40`–`41`) surfacing friendly Bahasa Melayu validation messages when `ORA-20004` (overlapping date range) is raised.

---

## Phase 4 — Activities, Schedules & Attendance (Pages `50`–`61`)

- Build `Senarai Aktiviti` / `Butiran Aktiviti` (`50`–`51`) and `Kalendar dan Jadual` / `Rekod Jadual` (`52`–`53`) enforcing group scoping and `ENDS_AT > STARTS_AT`.
- Build `Rekod Kehadiran` (`60`, Interactive Grid / batch form) showing only active members of the selected schedule's group, and `Laporan Kehadiran` (`61`).

---

## Phase 5 — Achievements, Dashboard & Core Reports (Page `1`, Pages `70`–`71`, `90`–`93`)

- Build `Senarai Pencapaian` / `Rekod Pencapaian` (`70`–`71`) supporting optional `MEMBERSHIP_ID` for group awards.
- Populate `Page 1 — Papan Pemuka` from `KOKU_DASHBOARD_SUMMARY_V` and `KOKU_UPCOMING_ACTIVITY_V` with **server-side role and assigned-group scoping** (do not expose school-wide totals to advisors).
- Build `Pusat Laporan` (`90`) and scoped reports (`91`–`93`).

---

## Phase 6 — User Administration & Audit Logs (Pages `100`–`103`)

- Build `Pentadbiran` (`100`), `Akaun Pengguna` (`101`), `Butiran Pengguna dan Peranan` (`102`), and `Aktiviti Pengguna` (`103`), protected exclusively by real server-side admin authorization.

---

## Phase 7 — Conditional Payments & Production Readiness

- **Conditional (`80`–`81`, `94`):** Keep hidden and disabled until school administration signs off on the RM10 registration fee policy, exemptions, cancellations, and receipts.
- **Validation & Release Gate:**
  - Run `apex validate` (via SQLcl / `.github/skills/apex/apexlang-compile/`).
  - Test both **allowed** and **denied** paths for every role, including direct URL navigation and Interactive Report filter/download bypass attempts.
  - Complete UAT, security review, and backup/recovery verification before marking production-ready.
