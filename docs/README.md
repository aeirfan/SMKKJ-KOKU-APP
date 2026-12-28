# SMKKJ KOKU Documentation

Documentation index for **SMKKJ KOKU** (`SMKKJ_KOKU_APP`), the official co-curricular management application for **SMK Kampung Jawa** based on the ICT501 proposal.

## Application Snapshot

| Property | Current Value |
| --- | --- |
| Application Identifier / Name | `SMKKJ_KOKU_APP` / `SMKKJ KOKU APP` |
| Workspace | `SMKKJ_KOKU` |
| App ID | `109` (`smkkj koku app/deployments/default.json`) |
| Platform | Oracle APEX 26.2 APEXLang (`mmdVersion: 26.2.0+3479`), compatibility mode `24.2` |
| End-User UI Language | Bahasa Melayu (documentation is written in English with BM UI labels and codes preserved) |
| Source Code Path | `smkkj koku app/` |

## Document Index

| Document | Purpose | Status |
| --- | --- | --- |
| [AGENTS.md](../AGENTS.md) | Working rules for automation agents and developers (security, scope, verification, source of truth) | Active guide |
| [PRD.md](./PRD.md) | Product requirements, roles, scope, `FR-01`–`FR-10`, acceptance criteria, open decisions, delivery phases | Planning document |
| [ARCHITECTURE.md](./ARCHITECTURE.md) | System architecture, layers, authentication/authorization, reporting, integrity, environments | Proposed — pending confirmation |
| [ARCHITECTURE-ESSENTIALS.md](./ARCHITECTURE-ESSENTIALS.md) | Concise 1-page quick reference for core decisions and non-negotiable rules | Active quick reference |
| [DATABASE.md](./DATABASE.md) | Logical ERD (12 entities), minimum attributes, integrity rules, and `database/` physical DDL scripts | Active logical & physical design |
| [IMPLEMENTATION-PLAN.md](./IMPLEMENTATION-PLAN.md) | Step-by-step build roadmap, `database/` SQL runbook, and APEX phasing | Active plan |
| [APEX-PAGES.md](./APEX-PAGES.md) | Current starter pages, proposed Bahasa Melayu page map, user flows, security criteria, phased build plan | Proposed page inventory |

## Repository Structure

- `.github/skills/` holds the curated `oracle/skills` subset (APEXLang 26.2 + 8 Oracle Database categories), and `.agents/skills.json` registers `.github/skills` and `.github/skills/apex` for Antigravity auto-discovery alongside GitHub Copilot.
- `database/` contains the standalone Oracle `19c+` SQL lifecycle scripts (`01_INSTALL.sql`, `02_SEED_DATA.sql` [DEV/STAGING only], `03_DROP_ALL.sql` [reset only], `04_VALIDATE.sql`).
- `AGENTS.md` and `docs/` live at the repository root alongside the APEXLang project folder.
- `smkkj koku app/` holds the tracked APEXLang source (`application.apx`, `pages/`, `shared-components/`, `supporting-objects/`, `deployments/default.json`) and pre-import SQL backups (`apex-exports/`).

## Status Legend

Throughout these documents, statements are kept distinct across four categories:

1. **ICT501 proposal requirement** — baseline capability or rule from the project proposal.
2. **Confirmed school decision** — formally approved policy or design choice.
3. **Current starter-repo state** — what exists today in `smkkj koku app/`.
4. **Proposed implementation / open decision** — recommended design or unresolved policy pending school sign-off.
