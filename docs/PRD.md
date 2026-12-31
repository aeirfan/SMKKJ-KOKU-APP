# Product Requirements Document — SMKKJ KOKU

**Status:** Planning document  
**Product:** Official Co-Curricular Management Application for SMK Kampung Jawa  
**Application:** `SMKKJ_KOKU_APP` (App ID `109`, Workspace `SMKKJ_KOKU`, Oracle APEX 26.2 APEXLang)  
**Primary Source:** ICT501 proposal ("SMK Kampung Jawa")

## 1. Overview

**SMKKJ KOKU** is an Oracle APEX application for managing students, teachers, co-curricular groups, memberships, activities, schedules, attendance, achievements, and registration payment records for SMK Kampung Jawa.

The primary end-user interface language is **Bahasa Melayu**. After signing in, users land directly on a role-appropriate dashboard (`Papan Pemuka`). Standard APEX patterns — dashboards, user administration, role-based access control, interactive reports, and user activity logs — are reused where they support school workflows, without bringing in sample/demo data or setup wizards.

## 2. Problem Statement & Desired Outcomes

Co-curricular administration needs to preserve student membership history over time and link attendance records only to activities genuinely scheduled for the student's membership group. The application should reduce duplicate or inconsistent entries, streamline day-to-day tracking for advisor teachers, and produce filterable reports from live records.

Desired outcomes:

- Centralized, consistent co-curricular records in Oracle Database.
- Advisor teachers manage activities, schedules, attendance, and achievements only for their assigned group(s).
- Administrators manage user accounts, roles, and access permissions.
- School leadership can view live summaries and filterable reports without relying on demo data.

## 3. Users & Proposed Roles

| Proposed Role | Bahasa Melayu Label | Primary Responsibilities |
| --- | --- | --- |
| Co-Curricular Administrator | `Pentadbir kokurikulum` | Manage master data, user accounts, permissions, monitoring, and school-wide reports. |
| Advisor Teacher | `Guru penasihat` | Manage activities, schedules, attendance, and achievements for assigned group(s). |
| Other School-Approved Users | `Pengguna lain yang diluluskan` | View authorized records or reports according to granted permissions. |
| Student | `Murid` | Managed strictly as data records; student or guardian self-service accounts are out of initial scope unless formally approved. |

> **Open decision:** Final role definitions, data-scoping rules per role, and the authentication method require formal confirmation from school administration before security implementation is finalized.

## 4. Product Scope

### In Scope

1. Dashboard (`Papan Pemuka`) as the first page after sign-in.
2. Management of students, teachers, categorized co-curricular groups, and memberships with history.
3. Management of activities and activity schedules.
4. Attendance recording linked to valid same-group memberships and schedules.
5. Recording of individual and group achievements.
6. Registration payment **record-keeping** following confirmed school rules (conditional).
7. User account administration and role-based access control.
8. Interactive reports with filtering (and controlled download/export where permitted by APEX configuration and school policy).
9. Audit trails for sensitive administrative and data changes.

### Out of Initial Scope

- Sample/demo records, upload wizards, and application setup wizards.
- Online payment gateways or card processing.
- Student/guardian self-service portals, standalone mobile apps, and unapproved external integrations.
- Production launch before security controls, data governance, backups, and school UAT sign-off are complete.

## 5. Functional Requirements

| ID | Area | Requirement |
| --- | --- | --- |
| `FR-01` | Dashboard | Landing page displays summaries scoped to the signed-in user's access; all metrics come from real application records only. |
| `FR-02` | Master Data | Administrators can manage students, teachers, co-curricular groups, and group categories. |
| `FR-03` | Memberships | System stores membership periods and history. Overlapping membership periods for the same student within the same category are rejected. |
| `FR-04` | Activities | Authorized users can manage activities and one or more schedules per activity. |
| `FR-05` | Attendance | Attendance must reference a membership and a schedule belonging to the **same group**. Duplicate records for the same `(membership_id, schedule_id)` pair are blocked. |
| `FR-06` | Achievements | Supports both individual and group achievements; the membership link is optional for group-level achievements. |
| `FR-07` | Payments | Records one-time RM10.00 `YURAN_PENDAFTARAN` payment transactions/status (`DIREKOD`, `DISAHKAN`, `DIBATALKAN`) with optional receipt reference — **no online payment processing or card fields**. Duplicate active registration payments per student are rejected; cancelled payments may be re-recorded. *(Confirmed for ICT501 deliverable by project owner; confirm exemption rules with school administration before production.)* |
| `FR-08` | Accounts & Access | Authorized administrators manage user accounts and access levels. Access is enforced server-side on pages and data operations, not via menu visibility alone. |
| `FR-09` | Reports | Users can filter reports by category, group, date range, and status within their role and group scope. |
| `FR-10` | Audit Trail | Sensitive changes (such as user access updates, attendance changes, and payment records) are traceable in line with school policy. |

## 6. Non-Functional Requirements

- **Language:** All end-user labels, menus, validations, error messages, and user guidance must be in **Bahasa Melayu**.
- **Least-Privilege Security:** Users may view and modify only data within their assigned role and group scope.
- **Server/DB Integrity:** Relationships and core business rules are enforced in the database or trusted server-side processes.
- **Responsive UI:** Usable on both desktop and mobile browsers.
- **Data Minimization & Privacy:** Collect only necessary student personal data; mandatory Malaysian `No. Kad Pengenalan` (`IC_NUMBER`, format `YYMMDD-PB-###G`) for students and teachers is confirmed by the project owner as the natural unique identifier and must be treated as sensitive personal data scoped strictly by role and never committed as real PII to Git. Access, export, retention, and disposal follow school policy.
- **Operability:** Backup, recovery, and error monitoring procedures must be defined and verified before official launch.
- **Secrets Hygiene:** No passwords, API keys, or connection credentials in APEX exports, documentation, or Git.

## 7. Acceptance Criteria

1. After signing in, users land on the dashboard (`Papan Pemuka`) and see only authorized features and data.
2. Administrators can manage accounts and roles; unauthorized users cannot open admin pages or invoke admin processes directly (including via URL).
3. Overlapping membership periods within the same category are rejected while historical memberships remain intact.
4. Attendance is rejected when the schedule and membership belong to different groups, or when that `(membership_id, schedule_id)` pair already exists.
5. Group achievements can be recorded without linking an individual membership.
6. Reports read real application records, respect user access boundaries, and support filtering.
7. No setup wizard or demo/sample records exist in the school application.
8. Payment module records RM10.00 one-time `YURAN_PENDAFTARAN` transactions without card/gateway processing, blocks duplicate active payments per student, allows re-recording after cancellation (`DIBATALKAN`), and restricts `Laporan Bayaran` (`Page 94`) to `Pentadbir Kokurikulum` and `Pembaca`.

## 8. Open Decisions

These items still require formal confirmation from school administration before official production launch:

1. **Fee exemptions & receipts:** Are fee exemptions (e.g., B40/asnaf) or formal sequential receipt numbering/approvals required? *(Core RM10.00 one-time `YURAN_PENDAFTARAN` record-keeping is confirmed for the ICT501 build.)*
2. **Teacher–group cardinality:** Can one teacher advise multiple groups, and can one group have multiple advisor teachers? *(Current schema defaults to `1:N` via `ADVISOR_TEACHER_ID`.)*
3. **Student/guardian access:** Will students or guardians require accounts and self-service features in a future phase?
4. **Identity provider:** Local Oracle APEX accounts, school SSO, or another approved identity source?
5. **Exact schema & ops parameters:** Formal data retention period, PDPA IC masking/export rules, and target hosting environment.

## 9. Phased Delivery Plan

1. **Requirements confirmation:** Verify fee policy, roles, teacher–group relationships, and exact fields against the proposal PDF and school administration.
2. **Data & security foundation:** Build the schema, integrity constraints, server-side authentication, and role/group authorization schemes.
3. **Core workflows:** Implement master data, memberships, activities, schedules, and attendance.
4. **Dashboard & reporting:** Add live role-scoped dashboard metrics, interactive reports, and permitted exports.
5. **Achievements, payments & audit:** Complete achievements and audit trails; enable payment modules only after policy approval.
6. **Testing & acceptance:** Verify role boundaries, data edge cases, integrity constraints, Bahasa Melayu usability, backups, and recovery prior to launch.
