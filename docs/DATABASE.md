# Database Design — SMKKJ KOKU

**Status:** Initial logical design & planned physical blueprint — verify physical attributes against the ICT501 proposal PDF and school administration before production DDL  
**Platform:** Oracle Database (planned DDL targets Oracle Database `19c` or newer)

## 1. Scope & Assumptions

The ICT501 proposal identifies **12 logical entities**: `STUDENT`, `TEACHER`, `COCURRICULAR_GROUP`, three category subtypes, `STUDENT_MEMBERSHIP`, `ACTIVITY`, `ACTIVITY_SCHEDULE`, `ATTENDANCE_RECORD`, `ACHIEVEMENT`, and `PAYMENT`.

Attributes listed below represent the minimum proposed set supporting the proposal summary. Exact PDF attributes, school ID formats, teacher–group cardinality, and payment policies must be confirmed before finalizing production DDL. Proposed subtype names (`CLUB`, `UNIFORMED_BODY`, `SPORTS_TEAM`) should be aligned to official proposal or school terminology if different.

## 2. Entity-Relationship Overview

```text
STUDENT 1 --- * STUDENT_MEMBERSHIP * --- 1 COCURRICULAR_GROUP
TEACHER 1 --- * COCURRICULAR_GROUP                 (proposed default: one primary advisor)
COCURRICULAR_GROUP 1 --- 0..1 CLUB
COCURRICULAR_GROUP 1 --- 0..1 UNIFORMED_BODY
COCURRICULAR_GROUP 1 --- 0..1 SPORTS_TEAM
COCURRICULAR_GROUP 1 --- * ACTIVITY 1 --- * ACTIVITY_SCHEDULE
STUDENT_MEMBERSHIP 1 --- * ATTENDANCE_RECORD * --- 1 ACTIVITY_SCHEDULE
COCURRICULAR_GROUP 1 --- * ACHIEVEMENT
STUDENT_MEMBERSHIP 0..1 --- * ACHIEVEMENT
STUDENT 1 --- * PAYMENT
```

- **Subtype specialization:** Each subtype row shares its `PK`, which is also an `FK` to `COCURRICULAR_GROUP`. Every group must belong to **exactly one** category subtype. Enforce via controlled database transaction/API and category discriminator validation.
- **Teacher–group cardinality:** One primary advisor teacher per group (`1:N`) is a minimum proposal default, not a confirmed school policy. If multiple teachers may advise a single group (`M:N`), introduce a junction table after approval and update the entity count accordingly.

## 3. Proposed Minimum Tables & Attributes

| Logical Table | Minimum / Proposed Attributes | Keys & Purpose |
| --- | --- | --- |
| `STUDENT` | `student_id`, `ic_number`, `student_name`, `class_name`, `record_status` | PK `student_id`; mandatory unique `ic_number` (`No. Kad Pengenalan`, `YYMMDD-PB-###G`) replaces synthetic `student_code` (confirmed by project owner; treat as PDPA-sensitive personal data). |
| `TEACHER` | `teacher_id`, `ic_number`, `teacher_name`, `apex_username` (nullable, unique, uppercase), `record_status` | PK `teacher_id`; mandatory unique `ic_number` (`No. Kad Pengenalan`, `YYMMDD-PB-###G`) replaces optional `staff_code` (confirmed by project owner; treat as PDPA-sensitive personal data). Optional `apex_username` links an advisor teacher to their APEX login for group-scoped access via `KOKU_SECURITY_PKG`. |
| `COCURRICULAR_GROUP` | `group_id`, `group_name`, `category_code`, `advisor_teacher_id` | PK `group_id`; FK to primary advisor if `1:N` is confirmed. |
| `CLUB` | `group_id`, school-defined club attributes | PK/FK `group_id`; club/association subtype. |
| `UNIFORMED_BODY` | `group_id`, school-defined uniformed body attributes | PK/FK `group_id`; uniformed body subtype. |
| `SPORTS_TEAM` | `group_id`, school-defined sports/games attributes | PK/FK `group_id`; sports/games subtype. |
| `STUDENT_MEMBERSHIP` | `membership_id`, `student_id`, `group_id`, `start_date`, `end_date`, status | PK `membership_id`; FKs to student and group; preserves membership history. |
| `ACTIVITY` | `activity_id`, `group_id`, activity name, status | PK `activity_id`; FK to group. |
| `ACTIVITY_SCHEDULE` | `schedule_id`, `activity_id`, `group_id`, event date, start/end time, location | PK `schedule_id`; composite FK `(activity_id, group_id)` guarantees consistency. |
| `ATTENDANCE_RECORD` | `attendance_id`, `membership_id`, `schedule_id`, `group_id`, attendance status, recorded timestamp, recorded by | PK `attendance_id`; composite FKs ensure membership group matches schedule group. |
| `ACHIEVEMENT` | `achievement_id`, `group_id`, `membership_id` (nullable), title, level, date | PK `achievement_id`; group required, membership optional for group awards. |
| `PAYMENT` | `payment_id`, `student_id`, payment type, amount, date, status, receipt reference (optional) | PK `payment_id`; FK to student; one-time rule and amount pending confirmation. |

Technical audit columns (`created_at`, `created_by`, `updated_at`, `updated_by`) may be added if aligned with school standards; they do **not** replace an access-controlled audit log with an approved retention policy.

## 4. Integrity Constraints & Business Rules

### Memberships

- `STUDENT_MEMBERSHIP.student_id` and `group_id` are mandatory FKs.
- `end_date` is nullable for active/ongoing memberships; when populated, `end_date >= start_date`.
- No two membership periods for the **same student** within the **same co-curricular category** may overlap. Because these are date ranges, a plain `UNIQUE` constraint is insufficient; enforce via a transactional PL/SQL API/package (or carefully locked trigger logic) that checks overlapping ranges under appropriate locking.
- If the school confirms a rule of one active group per category, derive category from the group and check overlap across all groups sharing that category.

### Activities & Attendance

- Every `ACTIVITY_SCHEDULE` must reference an `ACTIVITY` and `COCURRICULAR_GROUP` that belong together (via composite unique/FK key).
- Store composite unique/FK keys so `ATTENDANCE_RECORD` structurally proves the membership's group matches the schedule's group.
- Enforce `UNIQUE (membership_id, schedule_id)` to prevent duplicate attendance entries.
- Restrict attendance status to a school-confirmed controlled list (e.g., present, absent, excused).

### Achievements

- `group_id` is mandatory on every achievement.
- `membership_id` is nullable to allow group-level awards; when non-null, its membership must belong to the same `group_id`.

### Payments

- Confirmed for the ICT501 build by the project owner: one-time **RM10.00** registration fee (`PAYMENT_TYPE = 'YURAN_PENDAFTARAN'`) per student, record-keeping and optional receipt reference only (**no card details or online payment gateways**).
- Enforced at both the database layer (`UQ_KOKU_PAYMENT_REG_ONE_TIME` partial unique index on `CASE WHEN PAYMENT_TYPE = 'YURAN_PENDAFTARAN' AND PAYMENT_STATUS <> 'DIBATALKAN' THEN STUDENT_ID END` + `CK_KOKU_PAYMENT_AMOUNT CHECK (AMOUNT > 0)`) and Page `81` server-side validations.
- Cancelled (`DIBATALKAN`) records are retained for audit history while permitting a replacement payment to be recorded.
- Exemption categories (e.g., B40/asnaf) and sequential receipt numbering remain open for school administration confirmation before production launch.

## 5. Oracle Physical Design Guidelines

- Use explicit named `PK`, `FK`, `CHECK`, and `UNIQUE` constraints; index frequently queried FKs.
- Match data types to the confirmed target Oracle version (e.g., `DATE` or timestamp types for schedule times; identity columns or sequences as confirmed).
- Use `CHECK` constraints for local status/value domains and PL/SQL packages/procedures for date-range and context-sensitive authorization rules.
- Apply least-privilege database grants; separate schema ownership from runtime privileges where deployment architecture permits.
- Deliver repeatable install and upgrade scripts tested on staging before production.

## 6. Proposed Reporting Views

Read-only views should support dashboards and reports for active memberships, upcoming schedules, attendance summaries by period, achievements, and (when approved) payment status. Keep definitions of "active", "current", and date windows consistent across all views. Note that views are **not** authorization controls by themselves; every query/report must still enforce server-side access checks.

## 7. Pending Schema Decisions

1. Cross-check entity names, columns, and subtypes against the original ICT501 proposal PDF.
2. Mandatory Malaysian MyKad `IC_NUMBER` (`YYMMDD-PB-###G`) is confirmed by the project owner as the natural unique identifier for `KOKU_STUDENT` and `KOKU_TEACHER`; exact PDPA masking/export rules, additional profile attributes, and data retention periods remain open.
3. Confirm whether teachers may advise multiple groups and whether groups may have multiple advisors.
4. Confirm whether only one active membership per category is allowed and how group transfers are recorded.
5. Confirm controlled value lists for attendance statuses and achievement levels.
6. Confirm the RM10 payment policy, scope of "one-time", receipt numbering, exemptions, and cancellations.
7. Confirm target Oracle Database and APEX versions before finalizing DDL syntax and deployment strategy.

## 8. Initial Physical Schema Scripts (`database/` vs `supporting-objects/`)

> **Current repository state:** Standalone SQL lifecycle scripts exist under `database/`, and `smkkj koku app/supporting-objects/` now mirrors `01_INSTALL.sql` (into `install-scripts.apx`, zero seed rows) and `03_DROP_ALL.sql` (into `deinstall-script.sql`, no `PURGE`) with `includeInAppExport: autoInstall`. `02_SEED_DATA.sql` is **never** wired into supporting objects. `apex validate` / APEX import has not been run from this workspace yet.

| Script | Scope | Notes |
| --- | --- | --- |
| `database/01_INSTALL.sql` | Dev / Staging / Production | Idempotent creation/upgrade of 12 `KOKU_` tables (mandatory unique `IC_NUMBER`, optional unique uppercase `KOKU_TEACHER.APEX_USERNAME`), 8 `IX_KOKU_` indexes + 1 partial unique index (`UQ_KOKU_PAYMENT_REG_ONE_TIME`), 4 triggers, 1 fail-closed role/group security package (`KOKU_SECURITY_PKG` with Admin-only preview persona support), and 2 role-scoped dashboard views. Inserts **zero** rows. |
| `database/02_SEED_DATA.sql` | **Dev / Staging only** | Idempotent (`MERGE` / existence check) expanded synthetic SMK Kampung Jawa test dataset: 8 teachers (`GURU_ROBOTIK`, `GURU_PENGAKAP` links preserved via `NVL`), 24 students across Tingkatan 1–5 (JPN-compliant synthetic MyKad ICs), 9 groups, 59 memberships, 9 activities, 14 schedules, 45 attendance records, 8 achievements, and 21 synthetic RM10 payment records (16 `DISAHKAN`, 4 `DIREKOD`, 1 historical `DIBATALKAN`, 4 unpaid). **Zero** real PII and **never** wired into APEX `supporting-objects`. |
| `database/03_DROP_ALL.sql` | **Dev / Staging reset only** | Idempotent teardown of views, `KOKU_SECURITY_PKG`, triggers, and tables in reverse dependency order without `PURGE` (preserves Oracle Recycle Bin recovery). |
| `database/04_VALIDATE.sql` | Dev / Staging / Production | Read-only inventory plus rollback-safe (`SAVEPOINT` / `ROLLBACK TO` + closing `ROLLBACK;`) structural and boundary-case test suite covering `BY DEFAULT ON NULL` identity columns, APEX-style NULL-PK CRUD across all 8 form tables, `IC_NUMBER`, membership overlap, attendance composite-FK, achievements, `APEX_USERNAME`, `KOKU_SECURITY_PKG` fail-closed (`-20030`), `UQ_KOKU_PAYMENT_REG_ONE_TIME`, and `AMOUNT <= 0` checks. |

Physical implementation conventions used in `database/01_INSTALL.sql`:

- **Table naming prefix:** `KOKU_` avoids collisions in shared APEX schemas (`KOKU_STUDENT`, `KOKU_TEACHER`, `KOKU_COCURRICULAR_GROUP`, `KOKU_CLUB`, `KOKU_UNIFORMED_BODY`, `KOKU_SPORTS_TEAM`, `KOKU_STUDENT_MEMBERSHIP`, `KOKU_ACTIVITY`, `KOKU_ACTIVITY_SCHEDULE`, `KOKU_ATTENDANCE_RECORD`, `KOKU_ACHIEVEMENT`, `KOKU_PAYMENT`).
- **Declarative + trigger subtype enforcement:** Each subtype table includes `CATEGORY_CODE` with a `CHECK` constraint and a composite FK `(GROUP_ID, CATEGORY_CODE)` referencing `KOKU_COCURRICULAR_GROUP`, paired with triggers (`-20001`, `-20002`, `-20003`) for clear Bahasa Melayu error messages. `category_code` on `KOKU_COCURRICULAR_GROUP` remains authoritative; APEX processes must insert the matching subtype row in the same transaction.
- **Technical keys & audit columns:** All 9 surrogate PK identity columns use `GENERATED BY DEFAULT ON NULL AS IDENTITY` (Oracle Database `19c+`, required for Oracle APEX `formAutoRowProcessing` explicit NULL-PK inserts; `01_INSTALL.sql` includes an idempotent `ALTER TABLE ... MODIFY` upgrade block). Tables include `CREATED_AT` / `CREATED_BY` (defaulting to `COALESCE(SYS_CONTEXT('APEX$SESSION', 'APP_USER'), USER)`) and nullable `UPDATED_AT` / `UPDATED_BY`.
- **Initial Bahasa Melayu domain codes (pending confirmation):**
  - Categories: `KELAB`, `BADAN_BERUNIFORM`, `SUKAN_PERMAINAN`
  - Record/lifecycle statuses: `AKTIF`, `TIDAK_AKTIF`, `TAMAT`, `SELESAI`, `BATAL`
  - Attendance statuses: `HADIR`, `TIDAK_HADIR`, `BERSEBAB`
  - Payment statuses: `DIREKOD`, `DISAHKAN`, `DIBATALKAN`
- **Next step:** See [IMPLEMENTATION-PLAN.md](./IMPLEMENTATION-PLAN.md) for the run order and how `01_INSTALL.sql` / `03_DROP_ALL.sql` will later be mirrored into `smkkj koku app/supporting-objects/`.
