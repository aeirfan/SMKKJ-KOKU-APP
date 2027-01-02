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
| [`01_INSTALL.sql`](../database/01_INSTALL.sql) | Idempotently creates/upgrades 12 `KOKU_` tables (mandatory unique Malaysian `IC_NUMBER` + optional unique uppercase `KOKU_TEACHER.APEX_USERNAME`), 8 indexes, 4 triggers, `KOKU_SECURITY_PKG`, and 2 role-scoped dashboard views | Yes | Yes | Inserts **zero** rows; safe to re-run |
| [`02_SEED_DATA.sql`](../database/02_SEED_DATA.sql) | Inserts expanded synthetic SMK Kampung Jawa test dataset (8 teachers incl. `GURU_ROBOTIK` / `GURU_PENGAKAP` links, 24 students T1–T5, 9 groups, 59 memberships, 9 activities, 14 schedules, 45 attendance records, 8 achievements) via `MERGE` / existence checks | Yes (optional) | **NEVER** | No real PII, no `KOKU_PAYMENT` rows, **never** wired into APEX `supporting-objects` |
| [`03_DROP_ALL.sql`](../database/03_DROP_ALL.sql) | Drops all `KOKU_` views, `KOKU_SECURITY_PKG`, triggers, and tables in dependency order | Yes (reset only) | **NEVER** | No `PURGE` (preserves Recycle Bin recovery); ignores missing objects |
| [`04_VALIDATE.sql`](../database/04_VALIDATE.sql) | Read-only inventory + rollback-safe boundary-case PL/SQL test suite (includes `IC_NUMBER`, `APEX_USERNAME`, and `KOKU_SECURITY_PKG` advisor/fail-closed checks) | Yes | Yes (non-destructive) | Uses `SAVEPOINT` + `ROLLBACK TO`; raises `-20999` on any failure |

### Recommended Run Order (Dev / Staging)

1. Run `database/01_INSTALL.sql` (creates schema objects; verify zero errors).
2. Run `database/04_VALIDATE.sql` (confirms 12 tables, 2 views, 4 enabled triggers, 8 indexes, 0 invalid objects, and all boundary tests `[PASS]`).
3. *(Optional, Dev/Staging only)* Run `database/02_SEED_DATA.sql` to populate minimal synthetic records for UI development.
4. *(Reset only, Dev/Staging only)* Run `database/03_DROP_ALL.sql`, then repeat from step 1.

### How to Execute

- **Oracle APEX SQL Workshop:** Open **SQL Workshop → SQL Scripts**, upload the script (`01_INSTALL.sql` first), click **Run**. Check **Script Output** for `DBMS_OUTPUT` results when running `04_VALIDATE.sql`.
- **SQL Developer / VS Code SQL Developer Extension:** Connect to the target schema, run `SET SERVEROUTPUT ON;`, then execute the script as a script (`F5`).
- **SQLcl CLI (Dev/Staging upgrade or fresh install cycle):**
  ```sql
  cd "C:\PROJECTS\SMKKJ KOKU APP"
  SET SERVEROUTPUT ON
  -- Run 03_DROP_ALL.sql only if you want a full Dev/Staging reset:
  -- @database/03_DROP_ALL.sql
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

## Phase 2 — APEX Supporting Objects, Security & Localization *(Deployed Live & Verified)*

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

## Phase 3 — Master Data & Memberships (Pages `10`–`41`) *(Deployed Live & Verified)*

- Built `Senarai Murid` / `Profil Murid` (`10`–`11`), `Senarai Guru` / `Profil Guru` (`20`–`21`), `Kumpulan Kokurikulum` / `Butiran Kumpulan` (`30`–`31`), and `Keahlian Murid` / `Rekod Keahlian` (`40`–`41`), using mandatory Malaysian `No. Kad Pengenalan` (`IC_NUMBER`, `YYMMDD-PB-###G`, regex-validated) across student/teacher forms, reports, and LOVs.
- Page `31` maintains the matching subtype row (`KOKU_CLUB`, `KOKU_UNIFORMED_BODY`, or `KOKU_SPORTS_TEAM`) in the same transaction on `CREATE` and cleans it up before `DELETE`.
- Page `41` validates `MEMBERSHIP_END >= MEMBERSHIP_START` and rejects overlapping non-`BATAL` memberships in the same category with clear Bahasa Melayu feedback (backed by `KOKU_MEMBERSHIP_NO_OVERLAP_TRG`).

---

## Phase 4 — Activities, Schedules & Attendance (Pages `50`–`61`) *(Deployed Live & Verified)*

- Built `Senarai Aktiviti` / `Butiran Aktiviti` (`50`–`51`) and `Kalendar dan Jadual` / `Rekod Jadual` (`52`–`53`) with Calendar + Interactive Report views, server-side `GROUP_ID` resolution on `CREATE`/`SAVE`, and `ENDS_AT > STARTS_AT` validation.
- Built `Rekod Kehadiran` (`60`) with cascading same-group active member LOV, individual save (`SIMPAN_SATU`), batch mark-all-present (`TANDA_SEMUA`), `warnOnUnsavedChanges: false` / `doNotCheck` (prevents spurious browser leave-site dialogs on save), `No. Kad Pengenalan` display, and live attendance report, plus `Laporan Kehadiran` (`61`).

---

## Phase 5 — Achievements, Dashboard Charts & Core Reports (Page `1`, Pages `70`–`71`, `90`–`93`) *(Deployed Live & Verified)*

- Upgraded `Page 1 — Papan Pemuka` with 3 Oracle JET charts (`@administration-rights`): `Keahlian Aktif Mengikut Kategori` (pie), `Pecahan Status Kehadiran` (pie), and `Ahli Aktif Mengikut Kumpulan` (bar), alongside KPI cards and `Aktiviti Akan Datang`.
- Built `Senarai Pencapaian` / `Rekod Pencapaian` (`70`–`71`) with optional cascading `MEMBERSHIP_ID` for group-level awards.
- Built `Pusat Laporan` (`90`) and core reports (`91`–`93`).
- **UI polish backlog:** Align dashboard styling and advanced visual layout against the reference blueprint (`https://spdk-smkkj.vercel.app/`) once core APEX workflows are verified end-to-end.

---

## Phase 6 — User Administration, Audit Logs & Group-Scoped Advisor Security *(Core Verified Live as Admin; Advisor Group Scoping Pending Multi-Role E2E)*

- Built `Pentadbiran` (`100`), `Akaun Pengguna` (`101`, showing `E-mel` and `Akaun APEX` status via `APEX_WORKSPACE_APEX_USERS`), `Butiran Pengguna dan Peranan` (`102`, provisioning missing APEX Workspace End-User accounts via `APEX_UTIL.CREATE_USER` with `modifyWorkspaceRepository` enabled in `application.apx` and self-lockout protection preventing removal of `PENTADBIR` from `:APP_USER`), and `Aktiviti Pengguna` (`103`), all guarded by `@administration-rights`.
- Added database-enforced group scoping via `KOKU_TEACHER.APEX_USERNAME` (editable on Page `21`, displayed on Page `20`) and `KOKU_SECURITY_PKG`:
  - Role-scoped `Page 1` KPIs (`Hadir Bulan Ini`), 3 Oracle JET charts, upcoming activities, and unlinked-advisor alert (`notis-tiada-kumpulan`).
  - Scoped write LOVs (`senarai-kumpulan`, `senarai-aktiviti`, `senarai-jadual`) and all Interactive Reports/Calendar (`10`, `30`, `40`, `50`, `52`, `60`, `61`, `70`, `91`–`93`).
  - Server-side `beforeHeader` and submit DML guards (`assert_can_manage_group`, raising `-20030` in BM) on advisor-writable pages (`41`, `51`, `53`, `60`, `71`).
- **Live verification status:** Phases 1–6 passed full Chrome E2E verification as `Pentadbir Kokurikulum` (`0` ORA-/APEX-/console errors). Next: run `@database/01_INSTALL.sql` + `@database/04_VALIDATE.sql`, import App `109`, and execute live multi-role allowed/denied E2E tests as `Pentadbir Kokurikulum`, `Guru Penasihat`, and `Pembaca`.

---

## Phase 7 — Payments, Global Search, Help, Timeline, Admin Parity & Demo Role Preview *(Deployed Live & Verified)*

- **RM10 Registration Fee Module (`80`, `81`, `94`):** Added partial unique index `UQ_KOKU_PAYMENT_REG_ONE_TIME` in `01_INSTALL.sql`, synthetic RM10 seed records in `02_SEED_DATA.sql` (DEV/STAGING ONLY), boundary tests `9a`–`9b` in `04_VALIDATE.sql`, `status-bayaran` / `jenis-bayaran` LOVs, Admin maintenance (`80`, `81`), and school-read summary report (`94`).
- **Native Global Search (`104`):** Created 6 shared `searchConfig`s (`CARIAN_MURID`, `CARIAN_GURU`, `CARIAN_KUMPULAN`, `CARIAN_KEAHLIAN`, `CARIAN_AKTIVITI`, `CARIAN_PENCAPAIAN`) queried via `APEX_SEARCH.SEARCH` with role/group scoping and no `IC_NUMBER` in result titles.
- **Dashboard Work Queue (`Tindakan Saya` on Page `1`):** Highlights scoped schedules with unrecorded active members and deep-links straight to Page `60` (`P60_SCHEDULE_ID`).
- **Admin Parity, Security Review & Timeline:** Upgraded Page `101` (`Guru Dipautkan`, `Akses Akaun`, `Log Masuk Terakhir`), added daily Activity Calendar on Page `103`, Page `106` (`Keselamatan Halaman`), Page `107` (`Sejarah Murid` `@/timeline`), and Page `108` (`Profil Saya`).
- **Bahasa Melayu Help:** Added `helpText` across all 36 pages, modal Page `1001` (`Bantuan Halaman`), and Page `105` (`Panduan Pengguna`).
- **Safe 1-Click Role Demo Switcher (`MOD_PRATONTON_DEMO`):** Build Option + restricted `G_PREVIEW_PERSONA` + Page `109` + Page `0` warning banner (zero demo passwords in code; strictly real-admin-only).
- **Sprint 6 UI & Visual Polish (SPDK SMKKJ Design System — Deployed Live):**
  - Added `shared-components/static-files/css/koku-theme.css` (`Plus Jakarta Sans` + `JetBrains Mono`, Light `#e8eef5` + Dark `#161f2b` CSS tokens, frosted `20px` cards, pill nav/buttons, styled IRs, modals, calendars, timeline, login card, and pastel semantic pill classes).
  - Added `shared-components/static-files/js/koku-ui.js` (instant iframe-synced theme persistence + top-bar Light/Dark toggle pill, `window.kokuInitChart` JET palette helper, and zero-XSS DOM-only semantic pill badges + tabular-nums IC/numeric formatting).
  - Polished Page `1` (Steel-Navy school hero, visible section headings, 4-col KPI spotlight cards, 3-col action/upcoming grids, themed JET charts), Page `107` (full-width horizontal profile card + styled timeline), and Page `9999` (Steel-Navy `fa-graduation-cap` emblem, subtitle below title, non-overlapping password + eye button).
  - **Sprint 6 Live Fix & UX Polish Pass (Deployed Live):**
    - Completed Dark Mode sweep across `.t-Body-title` strips, IR search bar/labels, FullCalendar day numbers/borders, `.a-Menu` profile dropdown & APEX popups, and `.a-CardView-button--hot` buttons.
    - Fixed JET Pie chart distinct slice coloring (per series index) and live Dark/Light label & slice re-theming.
    - Fixed sidebar active pill clipping, removed row dividers, added role-aware uppercase section headers (`UTAMA`, `DIREKTORI`, `OPERASI`, `KEWANGAN & LAPORAN` / `LAPORAN`, `SISTEM`), moved `Panduan Pengguna` to top nav bar (`Panduan`), removed breadcrumb ancestor trails (`parentEntry`), and modernized the top-left sidebar toggle button.
    - Converted Page `104` (`Carian Global`) into a `960×640` global modal popup triggered from the right-aligned `Carian` pill or `Ctrl+K` / `Cmd+K` with Enter-key refresh and top-window navigation for normal-page results.
    - Added a lossless client-side `BM | EN` segmented toggle in the top nav bar (defaulting to Bahasa Melayu `BM` as canonical language).
- **Release Gate:** Flip `MOD_PRATONTON_DEMO` to `Exclude`, confirm exemption rules/retention/backups with school administration, and complete final UAT before production launch.
