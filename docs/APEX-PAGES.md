# Oracle APEX Page Map — SMKKJ KOKU

**Status:** Proposed page inventory for planning  
**UI Language:** Bahasa Melayu  
**Platform:** Oracle APEX 26.2 APEXLang (`mmdVersion: 26.2.0+3479`)  
**Application:** `SMKKJ_KOKU_APP` (App ID `109`, Workspace `SMKKJ_KOKU`)  
**References:** [PRD.md](./PRD.md), [ARCHITECTURE.md](./ARCHITECTURE.md), and [DATABASE.md](./DATABASE.md)

## 1. Purpose & Current Starter State

This document inventories the pages needed for SMKKJ KOKU. Page IDs below are planning proposals and may be adjusted during APEX development.

### Current Files in `smkkj koku app/`

| File | Current State | Next Step |
| --- | --- | --- |
| `pages/p00000-global-page.apx` | Page `0` (`Global Page`), displays warning banner (`banner-mod-pratonton`) strictly when `@real-administration-rights` + `MOD_PRATONTON_DEMO` preview is active | Zero sensitive data; disable `MOD_PRATONTON_DEMO` for production. |
| `pages/p00001-papan-pemuka.apx` | Page `1` (`Papan Pemuka`, alias `PAPAN-PEMUKA`), hero + role-scoped KPI cards + `Tindakan Saya` unrecorded-attendance queue (deep-links to Page `60` via `&SCHEDULE_ID.`) + 3 Oracle JET charts + `Aktiviti Akan Datang` + unlinked-advisor alert | Verified live across Admin / `GURU_ROBOTIK` / `Pembaca`. UI visual polish against `https://spdk-smkkj.vercel.app/` remains deferred. |
| `pages/p00010`–`p00041` | Phase 3 master data & memberships (Murid, Guru + optional `Nama Pengguna APEX` link, Kumpulan + subtype sync, Keahlian + overlap validation); mandatory Malaysian `No. Kad Pengenalan` (`IC_NUMBER`, `YYMMDD-PB-###G`, regex-validated), `KOKU_SECURITY_PKG` group scoping, and Page `41` `beforeHeader`/submit guards. IRs standardized (`Bil.` left, rightmost `Tindakan` with `@administration-rights` preserved on Pages `10`/`30`, `Rows` selector, `1 - 20 of N`). | Verified live (incl. advisor hiding of `Tindakan` on Pages `10`/`30`). |
| `pages/p00050`–`p00061` | Phase 4 activities, Calendar + IR schedules, cascading attendance recorder (`SIMPAN_SATU` / `TANDA_SEMUA`, `warnOnUnsavedChanges: false` + `doNotCheck`, defensive `to_number(... default null on conversion error)`, sidebar `clearCache: 60`), and attendance report — all group-scoped via `KOKU_SECURITY_PKG` with `beforeHeader`/submit guards on Pages `51`, `53`, `60`. IRs standardized (`Bil.` left, rightmost `Tindakan` where editable, `Rows` selector, `1 - 20 of N`). | Verified live (Page `1` -> Page `60` numeric deep-link, cascading LOV, `Pembaca` denial). |
| `pages/p00070`–`p00071`, `p00090`–`p00093` | Phase 5 achievements (optional `MEMBERSHIP_ID`, `beforeHeader`/submit guards on Page `71`), report hub (`Pusat Laporan`), and core reports (`91`–`93` group-scoped via `KOKU_SECURITY_PKG`). IRs standardized (`Bil.` left, rightmost `Tindakan` on Page `70`, `Rows` selector, `1 - 20 of N`). | Verified live. |
| `pages/p00080`–`p00081`, `p00094` | RM10.00 one-time registration fee module (`Rekod Bayaran`, `Butiran Bayaran`, `Laporan Bayaran` for `@school-read-rights`) backed by `UQ_KOKU_PAYMENT_REG_ONE_TIME`. IRs standardized (`Bil.` left, rightmost `Tindakan` on Page `80`, `Rows` selector, `1 - 20 of N`). | Verified live (RM10 & duplicate validation, `Pembaca` read-only access, `GURU_ROBOTIK` denial). Confirm exemption rules before production. |
| `pages/p00100`–`p00109`, `p01001` | `Pentadbiran`, `Akaun Pengguna` (`Guru Dipautkan`, `Akses Akaun`, `Log Masuk Terakhir`), `Butiran Pengguna` (APEX End-User provisioning), `Aktiviti Pengguna` (Calendar + IR, `Tempoh (s)` `FM990D000`), `Carian Global` (`104`, top navigation bar only, 2-column LOV, colon-delimited `searchableColumns` + `&COLUMN.` links), `Panduan Pengguna` (`105`), `Keselamatan Halaman` (`106`), `Sejarah Murid` timeline (`107`, Font APEX `fa ` icons + status text), `Profil Saya` (`108`), `Pratonton Peranan` demo switcher (`109`, 2-column LOV, Build Option `MOD_PRATONTON_DEMO`), `Bantuan Halaman` modal (`1001`) + BM `helpText` on all 36 pages. All IRs standardized (`Bil.` left, dynamic sort-safe renumbering via `js/koku-ir-bil.js`, rightmost `Tindakan` on Page `101`, `Rows` selector, `1 - 20 of N`). | Verified live across 3 roles (`Carian Global` & `koku-ir-bil.js` verified via SQLcl after final redeploy; quick browser click-through pending user re-login). |
| `pages/p09999-login.apx` | Page `9999` (`Log Masuk`, alias `LOGIN`), localized to Bahasa Melayu, `APEX_AUTHENTICATION.LOGIN` | Retain auth flow. |
| `shared-components/lists/` | `navigation-menu.apx`, `navigation-bar.apx`, `pusat-laporan.apx`, `pentadbiran.apx` (role-scoped BM menus; no `Bayaran` entry) | Add `Bayaran` only after policy sign-off. |
| `shared-components/breadcrumbs/breadcrumb.apx` | Breadcrumb hierarchy covering Pages `1`, `10`, `20`, `30`, `40`, `50`, `52`, `60`, `61`, `70`, `90`–`93`, `100`, `101`, `103` | Complete for Phases 3–6. |
| `shared-components/lovs/` | `boolean.apx` + 12 BM static/dynamic LOVs (`senarai-kumpulan`, `senarai-aktiviti`, `senarai-jadual` scoped via `KOKU_SECURITY_PKG.can_manage_group`) | Complete for Phases 3–6 + advisor scoping. |
| `shared-components/acl-roles.apx` | Roles: `Pentadbir Kokurikulum`, `Guru Penasihat`, `Pembaca` | Assign additional users via Page `101`/`102`. |
| `shared-components/authorizations.apx` | Real ACL schemes (`administration-rights`, `advisor-or-admin-rights`, fail-closed `app-access-rights`) paired with database `KOKU_SECURITY_PKG` assigned-group scoping | Verify allowed + denied multi-role paths live. |

Keep system page IDs `0`, `1`, and `9999`.

### Interactive Report Standard (All 19 IR Regions)

All 19 Interactive Reports (`10`, `20`, `30`, `40`, `50`, `52`, `60`, `61`, `70`, `80`, `91`, `92`, `93`, `94`, `101`, `103`, `104`, `106`, `108`) follow one consistent layout and paging convention:

- **Leftmost `Bil.` column (`BIL`, `sequence: 5`, right-aligned, `cssClasses: koku-bil-col`, all `enableUsersTo` flags disabled):** Query retains `row_number() over (order by ...)` for initial render and CSV/Excel exports, while `shared-components/static-files/js/koku-ir-bil.js` (loaded globally in `application.apx`) renumbers visible rows sequentially from the active pagination offset (`1..20`, `21..24`, etc.) on page load and every `apexafterrefresh` event so `Bil.` never scrambles on sort, search, filter, or page change.
- **Rightmost `Tindakan` column (`TINDAKAN`, `sequence: 999`, centered) on the 9 editable IRs (`10`, `20`, `30`, `40`, `50`, `52`, `70`, `80`, `101`):** Forced left-side link column disabled (`link { linkColumn: exclude }`); Edit (`Sunting`) icon placed on the far right with `@administration-rights` preserved on Pages `10` and `30`.
- **Pagination & toolbar:** `searchBar { includeSearchBar: true, rowsPerPageSelector: true }`, `pagination { type: rowRangesXToYOfZ }` (e.g. `1 - 20 of 24` with Previous/Next arrows), and `savedReport primary` default `rowsPerPage: 20`.

## 2. Proposed Primary Navigation

1. **Papan Pemuka** *(Dashboard)*
2. **Murid** *(Students)*
3. **Guru** *(Teachers)*
4. **Kumpulan Kokurikulum** *(Co-Curricular Groups)*
5. **Keahlian** *(Memberships)*
6. **Aktiviti dan Jadual** *(Activities & Schedules)*
7. **Kehadiran** *(Attendance)*
8. **Pencapaian** *(Achievements)*
9. **Bayaran** *(Payments)* — display **only** after school policy is confirmed
10. **Laporan** *(Reports)*
11. **Pentadbiran** *(Administration)* — administrators only

Navigation items should reflect user roles, while true access control is always enforced server-side on pages, processes, and data.

## 3. System Pages

| ID | Page Name (BM) | APEX Type | Access | Purpose |
| --- | --- | --- | --- | --- |
| `0` | `Halaman Global` | Global Page | Authenticated users | Shared cross-page UI components (navigation helpers, global messages). Do not place sensitive data here. |
| `1` | `Papan Pemuka` | Cards, summary reports, charts | All signed-in users (data-scoped) | Landing page after login showing role- and group-scoped summaries. |
| `9999` | `Log Masuk` | Authentication page | Unauthenticated users | Retain existing `APEX_AUTHENTICATION.LOGIN` flow; localize labels and messages to Bahasa Melayu. |

## 4. Core Functional Pages

| ID | Page Name (BM) | APEX Type | Primary Access | Content / Actions |
| --- | --- | --- | --- | --- |
| `10` | `Senarai Murid` | Interactive Report / Faceted Search | Admin; teachers within approved scope | Search and filter students; link to profile and memberships. |
| `11` | `Profil Murid` | Form / detail | Admin; teacher view as approved | View/maintain minimum student profile; link to membership, attendance, and achievement history. |
| `20` | `Senarai Guru` | Interactive Report | Admin | Search teachers and inspect assigned groups. |
| `21` | `Profil Guru` | Form / detail | Admin | Maintain teacher profile and group assignments (once cardinality is confirmed). |
| `30` | `Kumpulan Kokurikulum` | Interactive Report / Cards | Admin; teachers (own group[s]) | List groups by category: `Kelab/Persatuan`, `Badan Beruniform`, and `Sukan/Permainan`. |
| `31` | `Butiran Kumpulan` | Form / detail | Admin; assigned advisor teacher | View group details, category, advisor(s), members, activities, and achievements. |
| `40` | `Keahlian Murid` | Interactive Report | Admin; teachers (scoped by group) | Search current and historical memberships by student, group, category, and period. |
| `41` | `Rekod Keahlian` | Form | Admin; teachers if authorized | Enroll, end, or correct membership periods; validate non-overlap before saving. |
| `50` | `Senarai Aktiviti` | Interactive Report | Admin; teachers (own group[s]) | Search activities by group, status, and period. |
| `51` | `Butiran Aktiviti` | Form / detail | Admin; teachers (own group[s]) | Create/maintain activity and inspect related schedules. |
| `52` | `Kalendar dan Jadual` | Calendar / Interactive Report | Admin; teachers (own group[s]) | Display schedules by date and group; link to schedule detail. |
| `53` | `Rekod Jadual` | Form | Admin; teachers (own group[s]) | Set date, start/end time, location, and activity; reject end time before start time. |
| `60` | `Rekod Kehadiran` | Interactive Grid / batch form | Teachers (own group[s]); admin | Select an activity schedule and record attendance for valid members of that group. |
| `61` | `Laporan Kehadiran` | Interactive Report | Admin; teachers (scoped by group) | Filter attendance by student, group, activity, date, and status. |
| `70` | `Senarai Pencapaian` | Interactive Report | Admin; teachers (own group[s]) | Search individual and group achievements by level and date. |
| `71` | `Rekod Pencapaian` | Form | Admin; teachers (own group[s]) | Record group or individual achievements; membership is optional for group awards. |
| `90` | `Pusat Laporan` | Cards / report hub | All authorized roles | Entry point to permitted reports only; do not expose links to restricted reports. |
| `91` | `Laporan Keahlian` | Interactive Report | Admin; teachers (scoped by group) | Summary of active and historical memberships. |
| `92` | `Laporan Aktiviti` | Interactive Report / Calendar | Admin; teachers (scoped by group) | Activities and schedules by period, group, and status. |
| `93` | `Laporan Pencapaian` | Interactive Report | Admin; teachers (scoped by group) | Individual and group achievement report. |

Use modal dialogs for compact forms where appropriate instead of proliferating unnecessary pages. Every report query must enforce server-side access filtering.

## 5. Conditional Payment Pages

Keep these pages **hidden from navigation and disabled** until school administration confirms the registration fee policy.

| ID | Page Name (BM) | APEX Type | Primary Access | Content / Actions |
| --- | --- | --- | --- | --- |
| `80` | `Rekod Bayaran` | Interactive Report | `@administration-rights` | Manage RM10.00 one-time registration fee records (no online gateway). |
| `81` | `Butiran Bayaran` | Modal Form | `@administration-rights` | Record/confirm/cancel RM10.00 `YURAN_PENDAFTARAN` fee; blocks duplicate active payments. |
| `94` | `Laporan Bayaran` | Cards + Interactive Report | `@school-read-rights` | School-wide RM10 fee summary & paid/unpaid student status (`Pentadbir` & `Pembaca`). |

> **Note:** Core RM10.00 one-time `YURAN_PENDAFTARAN` workflow is implemented for the ICT501 deliverable. Exemption rules (e.g., B40/asnaf) and sequential receipt numbering remain open for school confirmation before production launch.

## 6. Administration Pages

| ID | Page Name (BM) | APEX Type | Access | Purpose |
| --- | --- | --- | --- | --- |
| `100` | `Pentadbiran` | Cards / index page | App administrators | Entry point to approved account management and admin tools. |
| `101` | `Akaun Pengguna` | Interactive Report | App administrators | List and search user accounts and roles, showing `E-mel` and `Akaun APEX` status (`Aktif` / `Belum Dicipta`) via `APEX_WORKSPACE_APEX_USERS`. |
| `102` | `Butiran Pengguna dan Peranan` | Form | App administrators | Manage ACL roles and provision missing APEX Workspace End-User accounts via `APEX_UTIL.CREATE_USER` (`p_developer_privs => null`, `p_change_password_on_first_use => 'Y'`; requires Workspace Administrator). |
| `103` | `Aktiviti Pengguna` | Calendar + Interactive Report | `@administration-rights` | Daily activity calendar and full `apex_activity_log` audit viewer. |
| `104` | `Carian Global` | Search Form + IR (`APEX_SEARCH`) | `@advisor-or-admin-rights` | Role-scoped global search across 6 shared `searchConfig`s (no `IC_NUMBER` in titles). |
| `105` | `Panduan Pengguna` | Static Content | `@app-access-rights` | Bahasa Melayu guide covering all 3 roles and core data integrity rules. |
| `106` | `Keselamatan Halaman` | Interactive Report | `@administration-rights` | Review authorization schemes, authentication flags, build options, and help coverage across all pages. |
| `107` | `Sejarah Murid` | Classic Report (`@/timeline`) | `@advisor-or-admin-rights` | Unified student history timeline (memberships, attendance, achievements, and Admin-only payments). |
| `108` | `Profil Saya` | Cards + IR | `@app-access-rights` | Read-only account summary, effective role label, and scoped active groups. |
| `109` | `Pratonton Peranan` | Form (`MOD_PRATONTON_DEMO`) | `@real-administration-rights` | Safe 1-click demo role switcher (zero hardcoded passwords; excluded before production). |
| `1001` | `Bantuan Halaman` | Modal Dialog | `@app-access-rights` | Contextual Bahasa Melayu help dialog reading `apex_application_pages.help_text`. |

Protect all pages and processes in this section with the `@administration-rights` server-side authorization scheme (`shared-components/authorizations.apx`).

## 7. Dashboard Content (`Page 1 — Papan Pemuka`)

Show actionable daily information rather than decorative counters:

- counts of students and groups visible to the current user;
- upcoming activities and schedules;
- attendance summary for the agreed reporting window;
- quick links to permitted tasks (e.g., recording attendance);
- actionable data alerts, once alert rules are defined.

Advisor teachers must see summaries only for their assigned group(s). Do not expose student PII or school-wide totals to unauthorized roles.

## 8. Core User Flows

1. **Manage master data:** Admin creates students, teachers, and groups and assigns approved user access.
2. **Enroll membership:** Select student, group, and period; system rejects overlapping periods within the same category.
3. **Prepare activities:** Advisor selects an assigned group and creates an activity plus schedule(s).
4. **Record attendance:** Advisor selects a schedule; system lists valid members of that group only and prevents duplicate entries.
5. **Record achievement:** Advisor selects a group; link a student membership only for individual achievements.
6. **Review reports:** Users filter reports strictly within their role and group scope.
7. **Manage payments *(conditional)*:** Enable only after school confirmation of payment policy.

## 9. Excluded from Initial Version

- Application setup wizards or sample/demo data upload workflows.
- Unrelated sample-app entities (customers, products, orders).
- Public account self-registration, student accounts, or guardian portals without school approval.
- Online payment gateways.
- Generic configuration pages unrelated to co-curricular tasks.

## 10. Page Security & Acceptance Criteria

- All labels, buttons, confirmations, validations, and error messages are in **Bahasa Melayu**.
- Every page, process, sensitive button, and report source binds to an appropriate server-side authorization scheme.
- Advisor teachers cannot read or modify records belonging to unassigned groups.
- Test both navigation and direct URL access for allowed and denied roles.
- Interactive reports cannot bypass scoping via user filters, downloads, or record links.
- Verify integrity rules: membership non-overlap, same-group attendance, duplicate attendance prevention, and group achievements without membership.
- Payment pages stay hidden and inaccessible until the school policy decision is recorded and approved.

## 11. Phased Page Delivery

1. System pages (`0`, `1`, `9999`), Bahasa Melayu localization, and real server-side authorization schemes.
2. Students, teachers, co-curricular groups, and memberships (`10`–`41`).
3. Activities, schedules, and attendance (`50`–`61`).
4. Achievements and core reports (`70`–`71`, `90`–`93`).
5. User administration and approved activity logs (`100`–`103`).
6. Conditional payment pages (`80`–`81`, `94`) after policy confirmation.
