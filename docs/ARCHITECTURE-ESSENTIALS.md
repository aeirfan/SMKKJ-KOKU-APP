# Architecture Essentials — SMKKJ KOKU

Quick-reference guide for developers and agents maintaining **SMKKJ KOKU** (`SMKKJ_KOKU_APP`, App ID `109`, Workspace `SMKKJ_KOKU`).

## Core Decisions

- **Platform:** Oracle APEX 26.2 APEXLang (`mmdVersion: 26.2.0+3479`, compatibility mode `24.2`) + Oracle Database.
- **UI language:** Bahasa Melayu (technical docs in English; UI labels and domain codes preserved in BM).
- **Landing page:** Dashboard (`Page 1 — Papan Pemuka`) immediately after sign-in.
- **Domain model:** Strictly the ICT501 co-curricular proposal for SMK Kampung Jawa.
- **Access control:** Accounts and roles enforced server-side (pages, processes, reports, DML).
- **Data hygiene:** No sample/demo data and no setup wizards.

## Functional Module Order

1. Dashboard (`Papan Pemuka`)
2. Students, teachers, and categorized co-curricular groups
3. Memberships and membership history
4. Activities, schedules, and attendance
5. Achievements
6. Registration payment records *(conditional — after school policy approval)*
7. Reports and user administration

## Non-Negotiable Rules

- No overlapping student membership date ranges within the same co-curricular category.
- Attendance must link a membership and a schedule belonging to the **same group**.
- Duplicate attendance for the same `(membership_id, schedule_id)` pair is forbidden.
- Group achievements may exist without an individual membership link.
- Hidden menus are **not** security controls — protect pages, processes, reports, and data server-side.
- Access is fail-closed via `app-access-rights` (`apex_acl.has_user_any_roles`) and role schemes in `smkkj koku app/shared-components/authorizations.apx` — assign an initial `Pentadbir Kokurikulum` role after import.
- The proposed RM10 one-time registration fee is **unconfirmed** — do not enforce or expose payment modules until approved.

## Pre-Change Checklist

1. Read [PRD.md](./PRD.md), [ARCHITECTURE.md](./ARCHITECTURE.md), [DATABASE.md](./DATABASE.md), and [APEX-PAGES.md](./APEX-PAGES.md).
2. Confirm the change stays within scope and introduces no demo data or unapproved policies.
3. Keep role-based, group-scoped authorization enforced server-side.
4. Test relevant integrity rules and both allowed and denied role paths.
5. Record confirmed school decisions in `docs/` rather than assuming them silently.

For agent and contributor workflow rules, see [AGENTS.md](../AGENTS.md).
