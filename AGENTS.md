# Agent & Developer Guide — SMKKJ KOKU

These instructions apply to automation agents and developers working on the **SMKKJ KOKU** Oracle APEX application (`SMKKJ_KOKU_APP`).

## Before Making Changes

1. Read [docs/PRD.md](./docs/PRD.md), [docs/ARCHITECTURE.md](./docs/ARCHITECTURE.md), [docs/ARCHITECTURE-ESSENTIALS.md](./docs/ARCHITECTURE-ESSENTIALS.md), [docs/DATABASE.md](./docs/DATABASE.md), [docs/IMPLEMENTATION-PLAN.md](./docs/IMPLEMENTATION-PLAN.md), and [docs/APEX-PAGES.md](./docs/APEX-PAGES.md).
2. Inspect the existing `.apx` export files under `smkkj koku app/` before editing pages, shared components, or supporting objects.
3. Consult the bundled Oracle skills in `.github/skills/` (auto-registered for Antigravity via `.agents/skills.json`):
   - Before editing `.apx` files, check `apexlang-router`, `apexlang-26-2-inventory`, and `apexlang-26-2-example-applications`.
   - Before writing Oracle DDL, triggers, or PL/SQL, check the relevant `db/` category (`design`, `plsql`, `sql-dev`, `security`, `devops`, `agent`, `sqlcl`, `features`).
4. Validate requirements against the ICT501 proposal ("SMK Kampung Jawa"). Do not invent unconfirmed school policies.
5. When a change affects registration fees, user roles, student access, or entity cardinality (such as teacher-to-group relationships), request confirmation or keep it explicitly marked as an open decision.

## Repository Layout & Source of Truth

```text
.
├── .agents/
│   └── skills.json                 # Registers .github/skills and .github/skills/apex for Antigravity
├── .github/
│   └── skills/                     # Curated oracle/skills subset (APEXLang 26.2 + 8 DB categories)
├── AGENTS.md                       # This guide
├── database/                       # Standalone Oracle 19c+ SQL lifecycle scripts
│   ├── 01_INSTALL.sql              # Idempotent schema install (zero seed rows)
│   ├── 02_SEED_DATA.sql            # DEV/STAGING ONLY synthetic test data
│   ├── 03_DROP_ALL.sql             # DEV/STAGING ONLY teardown (no PURGE)
│   └── 04_VALIDATE.sql             # Read-only inventory + rollback-safe tests
├── docs/                           # Planning and technical documentation
│   ├── README.md
│   ├── PRD.md
│   ├── ARCHITECTURE.md
│   ├── ARCHITECTURE-ESSENTIALS.md
│   ├── DATABASE.md
│   ├── IMPLEMENTATION-PLAN.md
│   └── APEX-PAGES.md
└── smkkj koku app/                 # Oracle APEX 26.2 APEXLang app (App ID 109, workspace SMKKJ_KOKU)
    ├── .apex/apexlang.json         # APEXLang metadata version (26.2.0+3479)
    ├── application.apx             # App-level configuration
    ├── page-groups.apx
    ├── deployments/default.json    # Target workspace and app ID mapping
    ├── pages/                      # Page definitions (currently Pages 0, 1, 9999)
    ├── shared-components/          # Auth, authorizations, lists, LOVs, theme, static files
    ├── supporting-objects/         # Install/deinstall scripts (no install scripts yet)
    └── apex-exports/               # SQL backup exports taken prior to APEXLang import (e.g. f109-9.sql)
```

- Treat the APEXLang files under `smkkj koku app/`, standalone lifecycle scripts under `database/`, and (once wired) repeatable DDL scripts under `smkkj koku app/supporting-objects/` as the tracked source of truth.
- `database/02_SEED_DATA.sql` is **strictly for development/staging verification** — never run it in production and never wire it into `smkkj koku app/supporting-objects/`.
- Do not make unrecorded manual changes directly in a target database without reconciling them back into the APEXLang export and deployment scripts.

## Scope, Language & Reusable Patterns

- **Official application scope:** Build strictly for SMK Kampung Jawa co-curricular management (`ICT501` proposal).
- **UI language:** Keep all end-user interface text — labels, buttons, navigation entries, validations, and error messages — in **Bahasa Melayu**. Technical documentation stays in English while preserving Bahasa Melayu UI labels and domain codes.
- **No demo content or setup wizards:** Do not introduce sample/customer domain models, seed/demo data, upload wizards, or setup wizards.
- **Reusable APEX patterns only:** Standard APEX patterns (dashboards, user administration, role-based access levels, page access controls, interactive reports, and activity logs) may be reused only where they directly support co-curricular workflows.

## Security & Data Integrity

- Enforce authorization **server-side** on every page, process, button, report query, and DML operation. Never treat hidden menus or UI-only conditions as security controls.
- **Current starter gap:** `smkkj koku app/shared-components/authorizations.apx` defines `administration-rights` as a placeholder stub returning `return true;`. Replace this with real role-checking logic before shipping any protected page or process.
- Scope data access strictly by role and assigned co-curricular group(s).
- Review starter app flags in `smkkj koku app/application.apx` (such as `allowBotAccess: true` and `allowFeedback: true`) before staging or production deployment.
- Never log passwords, tokens, connection credentials, or unnecessary personal data.
- Never commit secrets, real student data dumps, or production exports to Git.
- Preserve PK/FK constraints and all documented integrity rules for memberships, schedules, attendance, and achievements.

## Implementation, Verification & Documentation

- Keep changes small, focused, and directly tied to a documented requirement.
- Follow the existing `.apx` naming and structural conventions under `smkkj koku app/`.
- Write repeatable, idempotent schema deployment scripts and account for existing data.
- Test both **allowed** and **denied** paths for each affected role, including direct URL navigation and report filtering/download attempts.
- Test boundary/edge cases:
  - overlapping membership date ranges within the same category;
  - attendance referencing a membership and schedule from different groups;
  - duplicate attendance for the same `(membership_id, schedule_id)` pair;
  - group achievements recorded without an individual membership.
- Run the minimum checks covering your changes and report actual results only — never claim tests were run if they were not.
- Do not mark any feature production-ready until UAT, access control review, and backup/recovery verification are completed.
- Update the relevant files in `docs/` whenever school decisions are confirmed or rules change. Clearly distinguish between proposal requirements, confirmed school decisions, current repository state, and open proposals — never silently turn an open question into production behavior.
