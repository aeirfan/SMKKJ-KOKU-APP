# Architecture — SMKKJ KOKU

**Status:** Proposed architecture — pending confirmation  
**Target Platform:** Oracle APEX 26.2 APEXLang + Oracle Database  
**Application Reference:** `smkkj koku app/` (`SMKKJ_KOKU_APP`, App ID `109`, Workspace `SMKKJ_KOKU`, APEX compatibility mode `24.2`)

## 1. Architecture Principles

- Use Oracle APEX as the presentation and workflow layer and Oracle Database as the single source of truth.
- Keep the domain model strictly aligned to the ICT501 co-curricular proposal.
- Enforce critical integrity rules in the database or trusted server-side PL/SQL processes, not purely in client UI logic.
- Use **Bahasa Melayu** as the default end-user interface language.
- Apply least-privilege access scoped by role and assigned co-curricular group(s).
- Separate development, staging, and production environments; never use unapproved real student records in development or test environments.

## 2. Component Overview

```text
School Users (Web Browser — Desktop / Mobile)
                  |
                  v
Oracle APEX (SMKKJ_KOKU_APP — App ID 109)
  - Authentication & session handling
  - Dashboard (Page 1) and role-scoped navigation
  - Forms, validations, processes & interactive reports
  - Server-side authorization schemes & access control
                  |
                  v
Oracle Database
  - Domain tables & declarative constraints (PK/FK/CHECK/UNIQUE)
  - Reporting & dashboard views
  - PL/SQL packages / triggers for date-range & subtype rules
  - Approved audit trail
```

No external services or online payment gateways are assumed in the initial design.

## 3. Application Layers

### APEX Presentation Layer

- **Landing page:** `Page 1` serves as the dashboard (`Papan Pemuka`) after authentication.
- **Navigation grouping:** `Papan Pemuka`, master data (`Murid`, `Guru`, `Kumpulan Kokurikulum`), `Keahlian`, `Aktiviti dan Jadual`, `Kehadiran`, `Pencapaian`, conditional `Bayaran`, `Laporan`, and admin-only `Pentadbiran`.
- **Security boundary:** Navigation entries are solely for usability. Every page, button, process, report, and DML operation must bind to a matching server-side authorization scheme.
- **Components:** Use standard APEX forms/modal dialogs for maintenance and interactive reports for authorized search, filtering, and export.

### Application Logic Layer

- Server-side APEX validations and processes return clear **Bahasa Melayu** messages.
- Place invariants that must hold regardless of entry path inside database constraints, triggers, or trusted PL/SQL API packages.
- Dashboard widgets and reports read from tables or views filtered strictly by the current user's role and group scope.

### Database Layer

The logical model covers 12 core entities: `STUDENT`, `TEACHER`, `COCURRICULAR_GROUP`, three category subtypes (`CLUB`, `UNIFORMED_BODY`, `SPORTS_TEAM`), `STUDENT_MEMBERSHIP`, `ACTIVITY`, `ACTIVITY_SCHEDULE`, `ATTENDANCE_RECORD`, `ACHIEVEMENT`, and `PAYMENT`. See [DATABASE.md](./DATABASE.md) for relationships, constraints, and the planned physical DDL blueprint.

## 4. Authentication & Authorization

### Current Repository Security State

In `smkkj koku app/`:

- **Authentication:** `shared-components/authentications.apx` uses `oracle-apex-accounts` (`Oracle APEX Accounts`).
- **ACL Roles:** `shared-components/acl-roles.apx` defines `Pentadbir Kokurikulum` (`PENTADBIR`), `Guru Penasihat` (`GURU_PENASIHAT`), and `Pembaca` (`PEMBACA`).
- **Authorization schemes:** `shared-components/authorizations.apx` enforces `administration-rights` (`KOKU_SECURITY_PKG.is_admin = 'Y'`), `real-administration-rights` (`KOKU_SECURITY_PKG.is_real_admin = 'Y'`), `advisor-or-admin-rights` (`KOKU_SECURITY_PKG.has_advisor_or_admin_rights = 'Y'`), `school-read-rights` (`KOKU_SECURITY_PKG.has_school_read_scope = 'Y'`), and fail-closed `app-access-rights` (`apex_acl.has_user_any_roles`).
- **Database group-scoping package (`KOKU_SECURITY_PKG`):** `KOKU_TEACHER.APEX_USERNAME` (optional, unique, uppercase) links an advisor teacher to their APEX login. `KOKU_SECURITY_PKG` enforces fail-closed role and assigned-group scoping across dashboard views, Page `1` charts & `Tindakan Saya` queue, 6 native `searchConfig`s (`Page 104`), shared LOVs, Interactive Reports/Calendar, `Sejarah Murid` (`Page 107`), and `beforeHeader` + submit DML guards on Pages `41`, `51`, `53`, `60`, `71`.
- **Safe Admin-only Role Preview (`MOD_PRATONTON_DEMO`):** Build Option `mod-pratonton-demo` gates `G_PREVIEW_PERSONA` (`restricted`), Page `109` (`Pratonton Peranan`), and the Page `0` warning banner. `KOKU_SECURITY_PKG` honors `G_PREVIEW_PERSONA` **strictly** when the real `:APP_USER` holds `PENTADBIR` — non-admins can never spoof it, and **zero demo passwords exist in code**. Flip `MOD_PRATONTON_DEMO` to `Exclude` before production launch.
- **Native Global Search:** Six shared `searchConfig` components (`CARIAN_MURID`, `CARIAN_GURU`, `CARIAN_KUMPULAN`, `CARIAN_KEAHLIAN`, `CARIAN_AKTIVITI`, `CARIAN_PENCAPAIAN`) queried by Page `104` via `APEX_SEARCH.SEARCH` with role-scoped filtering and no `IC_NUMBER` in result titles.
- **App-level hardening:** `application.apx` sets `authorization { scheme: @app-access-rights }`, `allowBotAccess: false`, `allowFeedback: false`, `runtimeApiUsage: [ modifyThisApp, modifyWorkspaceRepository ]`, and `globalization { primaryLanguage: ms }`.
- **Workspace user provisioning (Page `102`):** `Butiran Pengguna dan Peranan` creates missing Oracle APEX Workspace End-User accounts via `APEX_UTIL.CREATE_USER` (`p_developer_privs => null` End User only, `p_change_password_on_first_use => 'Y'`, temporary password stored with `sessionState { storage: request }` and cleared immediately in PL/SQL without logging/persistence). Creating new workspace accounts requires a Workspace Administrator session.
- **Verification status:** Phases 1–6 core workflows passed live E2E verification in Chrome as `Pentadbir Kokurikulum`; the newly added `KOKU_SECURITY_PKG` group-scoping layer is verified statically and awaits SQLcl upgrade + live multi-role E2E testing (`Pentadbir Kokurikulum`, `Guru Penasihat`, `Pembaca`).

### Proposed Security Model

- Use a school-approved authentication scheme (local Oracle APEX accounts as an initial option; switch to school SSO if required).
- Administrators manage user accounts centrally; keep public self-registration disabled unless explicitly approved.
- Proposed roles: Co-Curricular Administrator (`Pentadbir kokurikulum`), Advisor Teacher (`Guru penasihat`), and approved read-only users.
- Apply role-level and group-scoped authorization schemes to pages, buttons, processes, and report data sources.
- Re-verify authorization server-side before every DML operation; never trust client-modifiable page items or URL parameters.
- Never store passwords, tokens, or connection secrets in APEX exports, Git, or documentation.

## 5. Dashboard & Reporting

`Page 1` (`Papan Pemuka`) acts as the operational starting point and displays actionable summaries such as active student counts, assigned groups, upcoming activities, and attendance summaries. Metric definitions must be documented consistently and filtered by user scope.

Proposed reports:

- student roster and memberships by group, category, and period;
- attendance by activity, group, and date range;
- achievements by individual, group, and level;
- payment status summary (only after payment policy approval);
- account administration and user activity log reports (administrators only).

## 6. Data Integrity & Operations

- Use declarative `PK`, `FK`, `NOT NULL`, `CHECK`, and `UNIQUE` constraints wherever applicable.
- Wrap multi-table operations (such as creating a group together with its subtype row) in a single transaction.
- Prevent overlapping membership periods in the same category through a controlled transactional server/database API with appropriate locking — a standard `UNIQUE` constraint cannot enforce date-range non-overlap.
- Track APEXLang files (`smkkj koku app/`) and repeatable DDL scripts under `smkkj koku app/supporting-objects/` as deployment artifacts, excluding secrets.
- Note on backups: `smkkj koku app/apex-exports/` stores pre-import SQL backups created by SQL Developer (currently `f109-9.sql`).
- Establish backup, recovery, error logging, and monitoring procedures before production. Official launch requires staging UAT and school security sign-off.

## 7. Environment Strategy

| Environment | Purpose | Data Rules |
| --- | --- | --- |
| Development | Build and unit-test features | Minimal synthetic data only; no customer samples or real student records. |
| Staging | UAT and deployment rehearsal | Approved synthetic or de-identified data only. |
| Production | Official school operations | Live records, controlled access, verified backups and recovery. |

Target hosting platform, exact Oracle Database / APEX versions, deployment pipeline, and data governance policies remain pending confirmation with school administration.
