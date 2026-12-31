-- ============================================================================
-- SMKKJ KOKU — Database Schema Installation Script (01_INSTALL.sql)
-- ============================================================================
-- Application : SMKKJ_KOKU_APP (App ID 109, Workspace SMKKJ_KOKU)
-- Target DB   : Oracle Database 19c or newer
-- Environment : Development, Staging, Production
-- Seed Data   : NONE (inserts zero rows; see 02_SEED_DATA.sql for DEV/STAGING)
-- Idempotent  : Safe to re-run (ignores ORA-00955 / ORA-01408; uses
--               CREATE OR REPLACE for triggers and views)
--
-- Scope       : 12 logical ICT501 entities prefixed with KOKU_, 8 indexes,
--               4 integrity triggers, 1 security package (KOKU_SECURITY_PKG),
--               and 2 role-scoped read-only dashboard views.
--
-- Open Decisions (not hardcoded here; verify before production):
--   * KOKU_PAYMENT RM10 fee amount, one-time uniqueness, exemptions, receipts
--   * Teacher-to-group cardinality (default 1:N via ADVISOR_TEACHER_ID)
--   * Final controlled status / level codes and school ID formats
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Core Master Tables
-- ----------------------------------------------------------------------------

BEGIN
    EXECUTE IMMEDIATE q'[
        CREATE TABLE KOKU_STUDENT (
            STUDENT_ID      NUMBER          GENERATED ALWAYS AS IDENTITY,
            IC_NUMBER       VARCHAR2(14)    NOT NULL,
            STUDENT_NAME    VARCHAR2(150)   NOT NULL,
            CLASS_NAME      VARCHAR2(30)    NOT NULL,
            RECORD_STATUS   VARCHAR2(12)    DEFAULT 'AKTIF' NOT NULL,
            CREATED_AT      TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
            CREATED_BY      VARCHAR2(255)   DEFAULT COALESCE(SYS_CONTEXT('APEX$SESSION', 'APP_USER'), USER) NOT NULL,
            UPDATED_AT      TIMESTAMP,
            UPDATED_BY      VARCHAR2(255),
            CONSTRAINT PK_KOKU_STUDENT      PRIMARY KEY (STUDENT_ID),
            CONSTRAINT UQ_KOKU_STUDENT_IC   UNIQUE (IC_NUMBER),
            CONSTRAINT CK_KOKU_STUDENT_IC
                CHECK (REGEXP_LIKE(IC_NUMBER, '^[0-9]{6}-[0-9]{2}-[0-9]{4}$')),
            CONSTRAINT CK_KOKU_STUDENT_STATUS
                CHECK (RECORD_STATUS IN ('AKTIF', 'TIDAK_AKTIF'))
        )
    ]';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -955 THEN NULL; -- ORA-00955: name already used
        ELSE RAISE;
        END IF;
END;
/

BEGIN
    EXECUTE IMMEDIATE q'[
        CREATE TABLE KOKU_TEACHER (
            TEACHER_ID      NUMBER          GENERATED ALWAYS AS IDENTITY,
            IC_NUMBER       VARCHAR2(14)    NOT NULL,
            TEACHER_NAME    VARCHAR2(150)   NOT NULL,
            APEX_USERNAME   VARCHAR2(255),
            RECORD_STATUS   VARCHAR2(12)    DEFAULT 'AKTIF' NOT NULL,
            CREATED_AT      TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
            CREATED_BY      VARCHAR2(255)   DEFAULT COALESCE(SYS_CONTEXT('APEX$SESSION', 'APP_USER'), USER) NOT NULL,
            UPDATED_AT      TIMESTAMP,
            UPDATED_BY      VARCHAR2(255),
            CONSTRAINT PK_KOKU_TEACHER          PRIMARY KEY (TEACHER_ID),
            CONSTRAINT UQ_KOKU_TEACHER_IC       UNIQUE (IC_NUMBER),
            CONSTRAINT UQ_KOKU_TEACHER_APEX_USER UNIQUE (APEX_USERNAME),
            CONSTRAINT CK_KOKU_TEACHER_IC
                CHECK (REGEXP_LIKE(IC_NUMBER, '^[0-9]{6}-[0-9]{2}-[0-9]{4}$')),
            CONSTRAINT CK_KOKU_TEACHER_APEX_USER
                CHECK (APEX_USERNAME IS NULL OR APEX_USERNAME = UPPER(TRIM(APEX_USERNAME))),
            CONSTRAINT CK_KOKU_TEACHER_STATUS
                CHECK (RECORD_STATUS IN ('AKTIF', 'TIDAK_AKTIF'))
        )
    ]';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -955 THEN NULL;
        ELSE RAISE;
        END IF;
END;
/

-- Idempotent upgrade path for existing schemas created prior to APEX_USERNAME
DECLARE
    PROCEDURE safe_alter(p_ddl IN VARCHAR2) IS
    BEGIN
        EXECUTE IMMEDIATE p_ddl;
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE IN (-1430, -2261, -2264) THEN NULL; -- column/constraint already exists
            ELSE RAISE;
            END IF;
    END safe_alter;
BEGIN
    safe_alter('ALTER TABLE KOKU_TEACHER ADD (APEX_USERNAME VARCHAR2(255))');
    safe_alter('ALTER TABLE KOKU_TEACHER ADD CONSTRAINT UQ_KOKU_TEACHER_APEX_USER UNIQUE (APEX_USERNAME)');
    safe_alter('ALTER TABLE KOKU_TEACHER ADD CONSTRAINT CK_KOKU_TEACHER_APEX_USER CHECK (APEX_USERNAME IS NULL OR APEX_USERNAME = UPPER(TRIM(APEX_USERNAME)))');
END;
/

-- Proposed default: one primary advisor teacher per group (1:N).
-- If multi-advisor (M:N) is approved later, add a junction table in a migration.
BEGIN
    EXECUTE IMMEDIATE q'[
        CREATE TABLE KOKU_COCURRICULAR_GROUP (
            GROUP_ID            NUMBER          GENERATED ALWAYS AS IDENTITY,
            GROUP_NAME          VARCHAR2(150)   NOT NULL,
            CATEGORY_CODE       VARCHAR2(24)    NOT NULL,
            ADVISOR_TEACHER_ID  NUMBER,
            RECORD_STATUS       VARCHAR2(12)    DEFAULT 'AKTIF' NOT NULL,
            CREATED_AT          TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
            CREATED_BY          VARCHAR2(255)   DEFAULT COALESCE(SYS_CONTEXT('APEX$SESSION', 'APP_USER'), USER) NOT NULL,
            UPDATED_AT          TIMESTAMP,
            UPDATED_BY          VARCHAR2(255),
            CONSTRAINT PK_KOKU_COCURRICULAR_GROUP   PRIMARY KEY (GROUP_ID),
            CONSTRAINT UQ_KOKU_GROUP_NAME_CATEGORY  UNIQUE (GROUP_NAME, CATEGORY_CODE),
            CONSTRAINT UQ_KOKU_GROUP_CATEGORY       UNIQUE (GROUP_ID, CATEGORY_CODE),
            CONSTRAINT FK_KOKU_GROUP_TEACHER        FOREIGN KEY (ADVISOR_TEACHER_ID)
                REFERENCES KOKU_TEACHER (TEACHER_ID),
            CONSTRAINT CK_KOKU_GROUP_CATEGORY
                CHECK (CATEGORY_CODE IN ('KELAB', 'BADAN_BERUNIFORM', 'SUKAN_PERMAINAN')),
            CONSTRAINT CK_KOKU_GROUP_STATUS
                CHECK (RECORD_STATUS IN ('AKTIF', 'TIDAK_AKTIF'))
        )
    ]';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -955 THEN NULL;
        ELSE RAISE;
        END IF;
END;
/

-- ----------------------------------------------------------------------------
-- 2. Category Subtype Tables (Declarative Composite FK + Trigger Hardening)
--    APEX processes must create the matching subtype row in the same
--    transaction as KOKU_COCURRICULAR_GROUP.
-- ----------------------------------------------------------------------------

BEGIN
    EXECUTE IMMEDIATE q'[
        CREATE TABLE KOKU_CLUB (
            GROUP_ID        NUMBER          NOT NULL,
            CATEGORY_CODE   VARCHAR2(24)    DEFAULT 'KELAB' NOT NULL,
            CONSTRAINT PK_KOKU_CLUB         PRIMARY KEY (GROUP_ID),
            CONSTRAINT CK_KOKU_CLUB_CAT     CHECK (CATEGORY_CODE = 'KELAB'),
            CONSTRAINT FK_KOKU_CLUB_GROUP   FOREIGN KEY (GROUP_ID, CATEGORY_CODE)
                REFERENCES KOKU_COCURRICULAR_GROUP (GROUP_ID, CATEGORY_CODE)
        )
    ]';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -955 THEN NULL;
        ELSE RAISE;
        END IF;
END;
/

BEGIN
    EXECUTE IMMEDIATE q'[
        CREATE TABLE KOKU_UNIFORMED_BODY (
            GROUP_ID        NUMBER          NOT NULL,
            CATEGORY_CODE   VARCHAR2(24)    DEFAULT 'BADAN_BERUNIFORM' NOT NULL,
            CONSTRAINT PK_KOKU_UNIFORMED_BODY   PRIMARY KEY (GROUP_ID),
            CONSTRAINT CK_KOKU_UNIFORMED_CAT    CHECK (CATEGORY_CODE = 'BADAN_BERUNIFORM'),
            CONSTRAINT FK_KOKU_UNIFORMED_GROUP  FOREIGN KEY (GROUP_ID, CATEGORY_CODE)
                REFERENCES KOKU_COCURRICULAR_GROUP (GROUP_ID, CATEGORY_CODE)
        )
    ]';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -955 THEN NULL;
        ELSE RAISE;
        END IF;
END;
/

BEGIN
    EXECUTE IMMEDIATE q'[
        CREATE TABLE KOKU_SPORTS_TEAM (
            GROUP_ID        NUMBER          NOT NULL,
            CATEGORY_CODE   VARCHAR2(24)    DEFAULT 'SUKAN_PERMAINAN' NOT NULL,
            CONSTRAINT PK_KOKU_SPORTS_TEAM      PRIMARY KEY (GROUP_ID),
            CONSTRAINT CK_KOKU_SPORTS_CAT       CHECK (CATEGORY_CODE = 'SUKAN_PERMAINAN'),
            CONSTRAINT FK_KOKU_SPORTS_GROUP     FOREIGN KEY (GROUP_ID, CATEGORY_CODE)
                REFERENCES KOKU_COCURRICULAR_GROUP (GROUP_ID, CATEGORY_CODE)
        )
    ]';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -955 THEN NULL;
        ELSE RAISE;
        END IF;
END;
/

-- ----------------------------------------------------------------------------
-- 3. Transactional & Activity Tables
-- ----------------------------------------------------------------------------

BEGIN
    EXECUTE IMMEDIATE q'[
        CREATE TABLE KOKU_STUDENT_MEMBERSHIP (
            MEMBERSHIP_ID       NUMBER          GENERATED ALWAYS AS IDENTITY,
            STUDENT_ID          NUMBER          NOT NULL,
            GROUP_ID            NUMBER          NOT NULL,
            MEMBERSHIP_START    DATE            NOT NULL,
            MEMBERSHIP_END      DATE,
            RECORD_STATUS       VARCHAR2(12)    DEFAULT 'AKTIF' NOT NULL,
            CREATED_AT          TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
            CREATED_BY          VARCHAR2(255)   DEFAULT COALESCE(SYS_CONTEXT('APEX$SESSION', 'APP_USER'), USER) NOT NULL,
            UPDATED_AT          TIMESTAMP,
            UPDATED_BY          VARCHAR2(255),
            CONSTRAINT PK_KOKU_STUDENT_MEMBERSHIP   PRIMARY KEY (MEMBERSHIP_ID),
            CONSTRAINT UQ_KOKU_MEMBERSHIP_GROUP     UNIQUE (MEMBERSHIP_ID, GROUP_ID),
            CONSTRAINT FK_KOKU_MEMBERSHIP_STUDENT   FOREIGN KEY (STUDENT_ID)
                REFERENCES KOKU_STUDENT (STUDENT_ID),
            CONSTRAINT FK_KOKU_MEMBERSHIP_GROUP     FOREIGN KEY (GROUP_ID)
                REFERENCES KOKU_COCURRICULAR_GROUP (GROUP_ID),
            CONSTRAINT CK_KOKU_MEMBERSHIP_DATES
                CHECK (MEMBERSHIP_END IS NULL OR MEMBERSHIP_END >= MEMBERSHIP_START),
            CONSTRAINT CK_KOKU_MEMBERSHIP_STATUS
                CHECK (RECORD_STATUS IN ('AKTIF', 'TAMAT', 'BATAL'))
        )
    ]';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -955 THEN NULL;
        ELSE RAISE;
        END IF;
END;
/

BEGIN
    EXECUTE IMMEDIATE q'[
        CREATE TABLE KOKU_ACTIVITY (
            ACTIVITY_ID     NUMBER          GENERATED ALWAYS AS IDENTITY,
            GROUP_ID        NUMBER          NOT NULL,
            ACTIVITY_NAME   VARCHAR2(150)   NOT NULL,
            RECORD_STATUS   VARCHAR2(12)    DEFAULT 'AKTIF' NOT NULL,
            CREATED_AT      TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
            CREATED_BY      VARCHAR2(255)   DEFAULT COALESCE(SYS_CONTEXT('APEX$SESSION', 'APP_USER'), USER) NOT NULL,
            UPDATED_AT      TIMESTAMP,
            UPDATED_BY      VARCHAR2(255),
            CONSTRAINT PK_KOKU_ACTIVITY         PRIMARY KEY (ACTIVITY_ID),
            CONSTRAINT UQ_KOKU_ACTIVITY_GROUP   UNIQUE (ACTIVITY_ID, GROUP_ID),
            CONSTRAINT FK_KOKU_ACTIVITY_GROUP   FOREIGN KEY (GROUP_ID)
                REFERENCES KOKU_COCURRICULAR_GROUP (GROUP_ID),
            CONSTRAINT CK_KOKU_ACTIVITY_STATUS
                CHECK (RECORD_STATUS IN ('AKTIF', 'SELESAI', 'BATAL'))
        )
    ]';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -955 THEN NULL;
        ELSE RAISE;
        END IF;
END;
/

BEGIN
    EXECUTE IMMEDIATE q'[
        CREATE TABLE KOKU_ACTIVITY_SCHEDULE (
            SCHEDULE_ID     NUMBER          GENERATED ALWAYS AS IDENTITY,
            ACTIVITY_ID     NUMBER          NOT NULL,
            GROUP_ID        NUMBER          NOT NULL,
            STARTS_AT       DATE            NOT NULL,
            ENDS_AT         DATE            NOT NULL,
            LOCATION        VARCHAR2(200),
            CREATED_AT      TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
            CREATED_BY      VARCHAR2(255)   DEFAULT COALESCE(SYS_CONTEXT('APEX$SESSION', 'APP_USER'), USER) NOT NULL,
            UPDATED_AT      TIMESTAMP,
            UPDATED_BY      VARCHAR2(255),
            CONSTRAINT PK_KOKU_ACTIVITY_SCHEDULE    PRIMARY KEY (SCHEDULE_ID),
            CONSTRAINT UQ_KOKU_SCHEDULE_GROUP       UNIQUE (SCHEDULE_ID, GROUP_ID),
            CONSTRAINT FK_KOKU_SCHEDULE_ACTIVITY    FOREIGN KEY (ACTIVITY_ID, GROUP_ID)
                REFERENCES KOKU_ACTIVITY (ACTIVITY_ID, GROUP_ID),
            CONSTRAINT CK_KOKU_SCHEDULE_TIMES       CHECK (ENDS_AT > STARTS_AT)
        )
    ]';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -955 THEN NULL;
        ELSE RAISE;
        END IF;
END;
/

BEGIN
    EXECUTE IMMEDIATE q'[
        CREATE TABLE KOKU_ATTENDANCE_RECORD (
            ATTENDANCE_ID       NUMBER          GENERATED ALWAYS AS IDENTITY,
            MEMBERSHIP_ID       NUMBER          NOT NULL,
            SCHEDULE_ID         NUMBER          NOT NULL,
            GROUP_ID            NUMBER          NOT NULL,
            ATTENDANCE_STATUS   VARCHAR2(20)    NOT NULL,
            RECORDED_BY         VARCHAR2(255)   DEFAULT COALESCE(SYS_CONTEXT('APEX$SESSION', 'APP_USER'), USER) NOT NULL,
            RECORDED_AT         TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
            REMARKS             VARCHAR2(500),
            CONSTRAINT PK_KOKU_ATTENDANCE_RECORD    PRIMARY KEY (ATTENDANCE_ID),
            CONSTRAINT UQ_KOKU_ATTENDANCE_PAIR      UNIQUE (MEMBERSHIP_ID, SCHEDULE_ID),
            CONSTRAINT FK_KOKU_ATTENDANCE_MEMBER    FOREIGN KEY (MEMBERSHIP_ID, GROUP_ID)
                REFERENCES KOKU_STUDENT_MEMBERSHIP (MEMBERSHIP_ID, GROUP_ID),
            CONSTRAINT FK_KOKU_ATTENDANCE_SCHEDULE  FOREIGN KEY (SCHEDULE_ID, GROUP_ID)
                REFERENCES KOKU_ACTIVITY_SCHEDULE (SCHEDULE_ID, GROUP_ID),
            CONSTRAINT CK_KOKU_ATTENDANCE_STATUS
                CHECK (ATTENDANCE_STATUS IN ('HADIR', 'TIDAK_HADIR', 'BERSEBAB'))
        )
    ]';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -955 THEN NULL;
        ELSE RAISE;
        END IF;
END;
/

BEGIN
    EXECUTE IMMEDIATE q'[
        CREATE TABLE KOKU_ACHIEVEMENT (
            ACHIEVEMENT_ID      NUMBER          GENERATED ALWAYS AS IDENTITY,
            GROUP_ID            NUMBER          NOT NULL,
            MEMBERSHIP_ID       NUMBER,
            ACHIEVEMENT_TITLE   VARCHAR2(200)   NOT NULL,
            ACHIEVEMENT_LEVEL   VARCHAR2(100),
            ACHIEVED_ON         DATE            NOT NULL,
            NOTES               VARCHAR2(1000),
            CREATED_AT          TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
            CREATED_BY          VARCHAR2(255)   DEFAULT COALESCE(SYS_CONTEXT('APEX$SESSION', 'APP_USER'), USER) NOT NULL,
            UPDATED_AT          TIMESTAMP,
            UPDATED_BY          VARCHAR2(255),
            CONSTRAINT PK_KOKU_ACHIEVEMENT          PRIMARY KEY (ACHIEVEMENT_ID),
            CONSTRAINT FK_KOKU_ACHIEVEMENT_GROUP    FOREIGN KEY (GROUP_ID)
                REFERENCES KOKU_COCURRICULAR_GROUP (GROUP_ID),
            CONSTRAINT FK_KOKU_ACHIEVEMENT_MEMBER   FOREIGN KEY (MEMBERSHIP_ID, GROUP_ID)
                REFERENCES KOKU_STUDENT_MEMBERSHIP (MEMBERSHIP_ID, GROUP_ID)
        )
    ]';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -955 THEN NULL;
        ELSE RAISE;
        END IF;
END;
/

-- CONDITIONAL MODULE: RM10 one-time registration fee policy is pending
-- school confirmation (see docs/PRD.md Section 8). No card/gateway fields.
BEGIN
    EXECUTE IMMEDIATE q'[
        CREATE TABLE KOKU_PAYMENT (
            PAYMENT_ID          NUMBER          GENERATED ALWAYS AS IDENTITY,
            STUDENT_ID          NUMBER          NOT NULL,
            PAYMENT_TYPE        VARCHAR2(30)    NOT NULL,
            AMOUNT              NUMBER(10, 2)   NOT NULL,
            PAID_ON             DATE            NOT NULL,
            PAYMENT_STATUS      VARCHAR2(12)    DEFAULT 'DIREKOD' NOT NULL,
            RECEIPT_REFERENCE   VARCHAR2(100),
            CREATED_AT          TIMESTAMP       DEFAULT SYSTIMESTAMP NOT NULL,
            CREATED_BY          VARCHAR2(255)   DEFAULT COALESCE(SYS_CONTEXT('APEX$SESSION', 'APP_USER'), USER) NOT NULL,
            UPDATED_AT          TIMESTAMP,
            UPDATED_BY          VARCHAR2(255),
            CONSTRAINT PK_KOKU_PAYMENT          PRIMARY KEY (PAYMENT_ID),
            CONSTRAINT FK_KOKU_PAYMENT_STUDENT  FOREIGN KEY (STUDENT_ID)
                REFERENCES KOKU_STUDENT (STUDENT_ID),
            CONSTRAINT CK_KOKU_PAYMENT_AMOUNT   CHECK (AMOUNT > 0),
            CONSTRAINT CK_KOKU_PAYMENT_STATUS
                CHECK (PAYMENT_STATUS IN ('DIREKOD', 'DISAHKAN', 'DIBATALKAN'))
        )
    ]';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -955 THEN NULL;
        ELSE RAISE;
        END IF;
END;
/

-- ----------------------------------------------------------------------------
-- 4. Indexes (8 Performance & Foreign Key Indexes)
-- ----------------------------------------------------------------------------

DECLARE
    PROCEDURE ensure_index(p_ddl IN VARCHAR2) IS
    BEGIN
        EXECUTE IMMEDIATE p_ddl;
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE IN (-955, -1408) THEN NULL; -- already exists / already indexed
            ELSE RAISE;
            END IF;
    END ensure_index;
BEGIN
    ensure_index('CREATE INDEX IX_KOKU_MEMBERSHIP_STUDENT ON KOKU_STUDENT_MEMBERSHIP (STUDENT_ID, GROUP_ID, MEMBERSHIP_START)');
    ensure_index('CREATE INDEX IX_KOKU_MEMBERSHIP_GROUP   ON KOKU_STUDENT_MEMBERSHIP (GROUP_ID, MEMBERSHIP_START)');
    ensure_index('CREATE INDEX IX_KOKU_GROUP_ADVISOR      ON KOKU_COCURRICULAR_GROUP (ADVISOR_TEACHER_ID)');
    ensure_index('CREATE INDEX IX_KOKU_ACTIVITY_GROUP     ON KOKU_ACTIVITY (GROUP_ID, RECORD_STATUS)');
    ensure_index('CREATE INDEX IX_KOKU_SCHEDULE_START     ON KOKU_ACTIVITY_SCHEDULE (STARTS_AT, GROUP_ID)');
    ensure_index('CREATE INDEX IX_KOKU_ATTENDANCE_SCHEDULE ON KOKU_ATTENDANCE_RECORD (SCHEDULE_ID, ATTENDANCE_STATUS)');
    ensure_index('CREATE INDEX IX_KOKU_ACHIEVEMENT_GROUP  ON KOKU_ACHIEVEMENT (GROUP_ID, ACHIEVED_ON)');
    ensure_index('CREATE INDEX IX_KOKU_PAYMENT_STUDENT    ON KOKU_PAYMENT (STUDENT_ID, PAYMENT_STATUS)');
    ensure_index('CREATE UNIQUE INDEX UQ_KOKU_PAYMENT_REG_ONE_TIME ON KOKU_PAYMENT (CASE WHEN PAYMENT_TYPE = ''YURAN_PENDAFTARAN'' AND PAYMENT_STATUS <> ''DIBATALKAN'' THEN STUDENT_ID END)');
END;
/

-- ----------------------------------------------------------------------------
-- 5. Business-Rule & Integrity Triggers (4 Triggers)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE TRIGGER KOKU_CLUB_CATEGORY_TRG
BEFORE INSERT OR UPDATE OF GROUP_ID ON KOKU_CLUB
FOR EACH ROW
DECLARE
    L_CATEGORY KOKU_COCURRICULAR_GROUP.CATEGORY_CODE%TYPE;
BEGIN
    BEGIN
        SELECT CATEGORY_CODE
          INTO L_CATEGORY
          FROM KOKU_COCURRICULAR_GROUP
         WHERE GROUP_ID = :NEW.GROUP_ID;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN; -- Let FK_KOKU_CLUB_GROUP report the missing parent group cleanly.
    END;

    IF L_CATEGORY <> 'KELAB' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Kumpulan ini bukan kategori kelab.');
    END IF;
END;
/

CREATE OR REPLACE TRIGGER KOKU_UNIFORMED_CATEGORY_TRG
BEFORE INSERT OR UPDATE OF GROUP_ID ON KOKU_UNIFORMED_BODY
FOR EACH ROW
DECLARE
    L_CATEGORY KOKU_COCURRICULAR_GROUP.CATEGORY_CODE%TYPE;
BEGIN
    BEGIN
        SELECT CATEGORY_CODE
          INTO L_CATEGORY
          FROM KOKU_COCURRICULAR_GROUP
         WHERE GROUP_ID = :NEW.GROUP_ID;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN; -- Let FK_KOKU_UNIFORMED_GROUP report the missing parent group cleanly.
    END;

    IF L_CATEGORY <> 'BADAN_BERUNIFORM' THEN
        RAISE_APPLICATION_ERROR(-20002, 'Kumpulan ini bukan kategori badan beruniform.');
    END IF;
END;
/

CREATE OR REPLACE TRIGGER KOKU_SPORTS_CATEGORY_TRG
BEFORE INSERT OR UPDATE OF GROUP_ID ON KOKU_SPORTS_TEAM
FOR EACH ROW
DECLARE
    L_CATEGORY KOKU_COCURRICULAR_GROUP.CATEGORY_CODE%TYPE;
BEGIN
    BEGIN
        SELECT CATEGORY_CODE
          INTO L_CATEGORY
          FROM KOKU_COCURRICULAR_GROUP
         WHERE GROUP_ID = :NEW.GROUP_ID;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN; -- Let FK_KOKU_SPORTS_GROUP report the missing parent group cleanly.
    END;

    IF L_CATEGORY <> 'SUKAN_PERMAINAN' THEN
        RAISE_APPLICATION_ERROR(-20003, 'Kumpulan ini bukan kategori sukan/permainan.');
    END IF;
END;
/

-- Enforces non-overlapping membership date ranges per student per category.
-- Locks the parent KOKU_STUDENT row to serialize concurrent enrollments.
CREATE OR REPLACE TRIGGER KOKU_MEMBERSHIP_NO_OVERLAP_TRG
FOR INSERT OR UPDATE OF STUDENT_ID, GROUP_ID, MEMBERSHIP_START, MEMBERSHIP_END, RECORD_STATUS
ON KOKU_STUDENT_MEMBERSHIP
COMPOUND TRIGGER
    BEFORE EACH ROW IS
        L_LOCKED_STUDENT_ID KOKU_STUDENT.STUDENT_ID%TYPE;
    BEGIN
        BEGIN
            SELECT STUDENT_ID
              INTO L_LOCKED_STUDENT_ID
              FROM KOKU_STUDENT
             WHERE STUDENT_ID = :NEW.STUDENT_ID
               FOR UPDATE;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                NULL; -- Let FK_KOKU_MEMBERSHIP_STUDENT report the missing student cleanly.
        END;
    END BEFORE EACH ROW;

    AFTER STATEMENT IS
        L_OVERLAP_COUNT PLS_INTEGER;
    BEGIN
        SELECT COUNT(*)
          INTO L_OVERLAP_COUNT
          FROM KOKU_STUDENT_MEMBERSHIP M1
          JOIN KOKU_COCURRICULAR_GROUP G1 ON G1.GROUP_ID = M1.GROUP_ID
          JOIN KOKU_STUDENT_MEMBERSHIP M2
            ON M2.STUDENT_ID = M1.STUDENT_ID
           AND M2.MEMBERSHIP_ID > M1.MEMBERSHIP_ID
          JOIN KOKU_COCURRICULAR_GROUP G2 ON G2.GROUP_ID = M2.GROUP_ID
         WHERE M1.RECORD_STATUS <> 'BATAL'
           AND M2.RECORD_STATUS <> 'BATAL'
           AND G1.CATEGORY_CODE = G2.CATEGORY_CODE
           AND M1.MEMBERSHIP_START <= NVL(M2.MEMBERSHIP_END, DATE '9999-12-31')
           AND M2.MEMBERSHIP_START <= NVL(M1.MEMBERSHIP_END, DATE '9999-12-31');

        IF L_OVERLAP_COUNT > 0 THEN
            RAISE_APPLICATION_ERROR(
                -20004,
                'Tempoh keahlian murid bertindih dalam kategori kokurikulum yang sama.'
            );
        END IF;
    END AFTER STATEMENT;
END;
/

-- ----------------------------------------------------------------------------
-- 6. Role & Group Security Package (KOKU_SECURITY_PKG)
--    Single source of truth for fail-closed role and assigned-group scoping
--    across APEX pages, LOVs, reports, dashboard views, and DML guards.
--    NOTE: Functions are intentionally NOT marked DETERMINISTIC because they
--    depend on SYS_CONTEXT('APEX$SESSION', ...) and live table/ACL state.
-- ----------------------------------------------------------------------------

CREATE OR REPLACE PACKAGE KOKU_SECURITY_PKG AS
    FUNCTION is_real_admin (
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2;

    FUNCTION is_preview_active (
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2;

    FUNCTION effective_role_label (
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2;

    FUNCTION preview_banner_text (
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2;

    FUNCTION is_admin (
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2;

    FUNCTION has_advisor_or_admin_rights (
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2;

    FUNCTION has_school_read_scope (
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2;

    FUNCTION is_group_advisor (
        p_group_id IN NUMBER,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2;

    FUNCTION can_view_group (
        p_group_id IN NUMBER,
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2;

    FUNCTION can_manage_group (
        p_group_id IN NUMBER,
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2;

    FUNCTION can_view_student (
        p_student_id IN NUMBER,
        p_app_id     IN NUMBER   DEFAULT NULL,
        p_username   IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2;

    FUNCTION is_unlinked_advisor (
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2;

    PROCEDURE assert_can_manage_group (
        p_group_id IN NUMBER,
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    );
END KOKU_SECURITY_PKG;
/

CREATE OR REPLACE PACKAGE BODY KOKU_SECURITY_PKG AS

    FUNCTION resolve_app_id (
        p_app_id IN NUMBER
    ) RETURN NUMBER IS
    BEGIN
        RETURN COALESCE(p_app_id, TO_NUMBER(SYS_CONTEXT('APEX$SESSION', 'APP_ID')));
    EXCEPTION
        WHEN OTHERS THEN
            RETURN NULL;
    END resolve_app_id;

    FUNCTION resolve_username (
        p_username IN VARCHAR2
    ) RETURN VARCHAR2 IS
    BEGIN
        RETURN UPPER(TRIM(COALESCE(p_username, SYS_CONTEXT('APEX$SESSION', 'APP_USER'))));
    END resolve_username;

    FUNCTION has_role (
        p_app_id         IN NUMBER,
        p_username       IN VARCHAR2,
        p_role_static_id IN VARCHAR2
    ) RETURN BOOLEAN IS
    BEGIN
        IF p_app_id IS NULL OR p_username IS NULL THEN
            RETURN FALSE;
        END IF;

        RETURN APEX_ACL.HAS_USER_ROLE(
            p_application_id => p_app_id,
            p_user_name      => p_username,
            p_role_static_id => p_role_static_id
        );
    EXCEPTION
        WHEN OTHERS THEN
            RETURN FALSE; -- Fail closed outside valid APEX workspace context.
    END has_role;

    -- Returns active preview persona ONLY when the real caller is PENTADBIR.
    -- Non-admin callers can never spoof G_PREVIEW_PERSONA.
    FUNCTION resolve_preview_persona (
        p_app_id   IN NUMBER,
        p_username IN VARCHAR2
    ) RETURN VARCHAR2 IS
        l_raw VARCHAR2(255);
    BEGIN
        IF p_username IS NOT NULL AND p_username <> UPPER(TRIM(SYS_CONTEXT('APEX$SESSION', 'APP_USER'))) THEN
            RETURN NULL; -- Explicit username checks evaluate real identity, not caller preview.
        END IF;

        IF NOT has_role(p_app_id, p_username, 'PENTADBIR') THEN
            RETURN NULL;
        END IF;

        l_raw := UPPER(TRIM(V('G_PREVIEW_PERSONA')));
        IF l_raw = 'PEMBACA' THEN
            RETURN 'PEMBACA';
        ELSIF l_raw LIKE 'ADVISOR:%' AND LENGTH(l_raw) > 8 THEN
            RETURN l_raw;
        END IF;

        RETURN NULL;
    EXCEPTION
        WHEN OTHERS THEN
            RETURN NULL;
    END resolve_preview_persona;

    FUNCTION is_real_admin (
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2 IS
        l_app_id NUMBER        := resolve_app_id(p_app_id);
        l_user   VARCHAR2(255) := resolve_username(p_username);
    BEGIN
        RETURN CASE WHEN has_role(l_app_id, l_user, 'PENTADBIR') THEN 'Y' ELSE 'N' END;
    END is_real_admin;

    FUNCTION is_preview_active (
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2 IS
        l_app_id NUMBER        := resolve_app_id(p_app_id);
        l_user   VARCHAR2(255) := resolve_username(p_username);
    BEGIN
        RETURN CASE WHEN resolve_preview_persona(l_app_id, l_user) IS NOT NULL THEN 'Y' ELSE 'N' END;
    END is_preview_active;

    FUNCTION effective_role_label (
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2 IS
        l_app_id  NUMBER        := resolve_app_id(p_app_id);
        l_user    VARCHAR2(255) := resolve_username(p_username);
        l_persona VARCHAR2(255) := resolve_preview_persona(l_app_id, l_user);
        l_adv     VARCHAR2(255);
        l_tname   KOKU_TEACHER.TEACHER_NAME%TYPE;
    BEGIN
        IF l_persona = 'PEMBACA' THEN
            RETURN 'Pembaca (Pratonton)';
        ELSIF l_persona LIKE 'ADVISOR:%' THEN
            l_adv := SUBSTR(l_persona, 9);
            BEGIN
                SELECT TEACHER_NAME
                  INTO l_tname
                  FROM KOKU_TEACHER
                 WHERE APEX_USERNAME = l_adv
                   AND ROWNUM = 1;
                RETURN 'Guru Penasihat — ' || l_tname || ' (' || l_adv || ', Pratonton)';
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    RETURN 'Guru Penasihat (' || l_adv || ', Pratonton)';
            END;
        END IF;

        IF has_role(l_app_id, l_user, 'PENTADBIR') THEN
            RETURN 'Pentadbir Kokurikulum';
        ELSIF has_role(l_app_id, l_user, 'GURU_PENASIHAT') THEN
            RETURN 'Guru Penasihat';
        ELSIF has_role(l_app_id, l_user, 'PEMBACA') THEN
            RETURN 'Pembaca';
        END IF;

        RETURN 'Tiada Peranan';
    END effective_role_label;

    FUNCTION preview_banner_text (
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2 IS
    BEGIN
        IF is_preview_active(p_app_id, p_username) <> 'Y' THEN
            RETURN NULL;
        END IF;
        RETURN 'Mod Pratonton Aktif: ' || effective_role_label(p_app_id, p_username)
               || '. Klik Tukar / Kembali ke Pentadbir untuk menamatkan sesi pratonton.';
    END preview_banner_text;

    FUNCTION is_admin (
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2 IS
        l_app_id  NUMBER        := resolve_app_id(p_app_id);
        l_user    VARCHAR2(255) := resolve_username(p_username);
        l_persona VARCHAR2(255) := resolve_preview_persona(l_app_id, l_user);
    BEGIN
        IF l_persona IS NOT NULL THEN
            RETURN 'N';
        END IF;
        RETURN CASE WHEN has_role(l_app_id, l_user, 'PENTADBIR') THEN 'Y' ELSE 'N' END;
    END is_admin;

    FUNCTION has_advisor_or_admin_rights (
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2 IS
        l_app_id  NUMBER        := resolve_app_id(p_app_id);
        l_user    VARCHAR2(255) := resolve_username(p_username);
        l_persona VARCHAR2(255) := resolve_preview_persona(l_app_id, l_user);
    BEGIN
        IF l_persona = 'PEMBACA' THEN
            RETURN 'N';
        ELSIF l_persona LIKE 'ADVISOR:%' THEN
            RETURN 'Y';
        END IF;

        IF has_role(l_app_id, l_user, 'PENTADBIR')
           OR has_role(l_app_id, l_user, 'GURU_PENASIHAT') THEN
            RETURN 'Y';
        END IF;
        RETURN 'N';
    END has_advisor_or_admin_rights;

    FUNCTION has_school_read_scope (
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2 IS
        l_app_id  NUMBER        := resolve_app_id(p_app_id);
        l_user    VARCHAR2(255) := resolve_username(p_username);
        l_persona VARCHAR2(255) := resolve_preview_persona(l_app_id, l_user);
    BEGIN
        IF l_persona = 'PEMBACA' THEN
            RETURN 'Y';
        ELSIF l_persona LIKE 'ADVISOR:%' THEN
            RETURN 'N';
        END IF;

        IF has_role(l_app_id, l_user, 'PENTADBIR')
           OR has_role(l_app_id, l_user, 'PEMBACA') THEN
            RETURN 'Y';
        END IF;
        RETURN 'N';
    END has_school_read_scope;

    FUNCTION is_group_advisor (
        p_group_id IN NUMBER,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2 IS
        l_user VARCHAR2(255) := resolve_username(p_username);
        l_cnt  PLS_INTEGER;
    BEGIN
        IF p_group_id IS NULL OR l_user IS NULL THEN
            RETURN 'N';
        END IF;

        SELECT COUNT(*)
          INTO l_cnt
          FROM KOKU_COCURRICULAR_GROUP g
          JOIN KOKU_TEACHER t ON t.TEACHER_ID = g.ADVISOR_TEACHER_ID
         WHERE g.GROUP_ID      = p_group_id
           AND t.RECORD_STATUS = 'AKTIF'
           AND t.APEX_USERNAME = l_user;

        RETURN CASE WHEN l_cnt > 0 THEN 'Y' ELSE 'N' END;
    END is_group_advisor;

    FUNCTION can_view_group (
        p_group_id IN NUMBER,
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2 IS
        l_app_id  NUMBER        := resolve_app_id(p_app_id);
        l_user    VARCHAR2(255) := resolve_username(p_username);
        l_persona VARCHAR2(255) := resolve_preview_persona(l_app_id, l_user);
    BEGIN
        IF p_group_id IS NULL OR l_app_id IS NULL OR l_user IS NULL THEN
            RETURN 'N';
        END IF;

        IF l_persona = 'PEMBACA' THEN
            RETURN 'Y';
        ELSIF l_persona LIKE 'ADVISOR:%' THEN
            RETURN is_group_advisor(p_group_id, SUBSTR(l_persona, 9));
        END IF;

        IF has_role(l_app_id, l_user, 'PENTADBIR')
           OR has_role(l_app_id, l_user, 'PEMBACA') THEN
            RETURN 'Y';
        END IF;

        IF has_role(l_app_id, l_user, 'GURU_PENASIHAT')
           AND is_group_advisor(p_group_id, l_user) = 'Y' THEN
            RETURN 'Y';
        END IF;

        RETURN 'N';
    END can_view_group;

    FUNCTION can_manage_group (
        p_group_id IN NUMBER,
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2 IS
        l_app_id  NUMBER        := resolve_app_id(p_app_id);
        l_user    VARCHAR2(255) := resolve_username(p_username);
        l_persona VARCHAR2(255) := resolve_preview_persona(l_app_id, l_user);
    BEGIN
        IF p_group_id IS NULL OR l_app_id IS NULL OR l_user IS NULL THEN
            RETURN 'N';
        END IF;

        IF l_persona = 'PEMBACA' THEN
            RETURN 'N';
        ELSIF l_persona LIKE 'ADVISOR:%' THEN
            RETURN is_group_advisor(p_group_id, SUBSTR(l_persona, 9));
        END IF;

        IF has_role(l_app_id, l_user, 'PENTADBIR') THEN
            RETURN 'Y';
        END IF;

        IF has_role(l_app_id, l_user, 'GURU_PENASIHAT')
           AND is_group_advisor(p_group_id, l_user) = 'Y' THEN
            RETURN 'Y';
        END IF;

        RETURN 'N';
    END can_manage_group;

    FUNCTION can_view_student (
        p_student_id IN NUMBER,
        p_app_id     IN NUMBER   DEFAULT NULL,
        p_username   IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2 IS
        l_app_id   NUMBER        := resolve_app_id(p_app_id);
        l_user     VARCHAR2(255) := resolve_username(p_username);
        l_persona  VARCHAR2(255) := resolve_preview_persona(l_app_id, l_user);
        l_adv_user VARCHAR2(255);
        l_cnt      PLS_INTEGER;
    BEGIN
        IF p_student_id IS NULL OR l_app_id IS NULL OR l_user IS NULL THEN
            RETURN 'N';
        END IF;

        IF l_persona = 'PEMBACA' THEN
            RETURN 'Y';
        ELSIF l_persona LIKE 'ADVISOR:%' THEN
            l_adv_user := SUBSTR(l_persona, 9);
            SELECT COUNT(*)
              INTO l_cnt
              FROM KOKU_STUDENT_MEMBERSHIP m
              JOIN KOKU_COCURRICULAR_GROUP g ON g.GROUP_ID = m.GROUP_ID
              JOIN KOKU_TEACHER t ON t.TEACHER_ID = g.ADVISOR_TEACHER_ID
             WHERE m.STUDENT_ID    = p_student_id
               AND m.RECORD_STATUS <> 'BATAL'
               AND t.RECORD_STATUS = 'AKTIF'
               AND t.APEX_USERNAME = l_adv_user;

            RETURN CASE WHEN l_cnt > 0 THEN 'Y' ELSE 'N' END;
        END IF;

        IF has_role(l_app_id, l_user, 'PENTADBIR')
           OR has_role(l_app_id, l_user, 'PEMBACA') THEN
            RETURN 'Y';
        END IF;

        IF has_role(l_app_id, l_user, 'GURU_PENASIHAT') THEN
            SELECT COUNT(*)
              INTO l_cnt
              FROM KOKU_STUDENT_MEMBERSHIP m
              JOIN KOKU_COCURRICULAR_GROUP g ON g.GROUP_ID = m.GROUP_ID
              JOIN KOKU_TEACHER t ON t.TEACHER_ID = g.ADVISOR_TEACHER_ID
             WHERE m.STUDENT_ID    = p_student_id
               AND m.RECORD_STATUS <> 'BATAL'
               AND t.RECORD_STATUS = 'AKTIF'
               AND t.APEX_USERNAME = l_user;

            RETURN CASE WHEN l_cnt > 0 THEN 'Y' ELSE 'N' END;
        END IF;

        RETURN 'N';
    END can_view_student;

    FUNCTION is_unlinked_advisor (
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) RETURN VARCHAR2 IS
        l_app_id   NUMBER        := resolve_app_id(p_app_id);
        l_user     VARCHAR2(255) := resolve_username(p_username);
        l_persona  VARCHAR2(255) := resolve_preview_persona(l_app_id, l_user);
        l_adv_user VARCHAR2(255);
        l_cnt      PLS_INTEGER;
    BEGIN
        IF l_app_id IS NULL OR l_user IS NULL THEN
            RETURN 'N';
        END IF;

        IF l_persona = 'PEMBACA' THEN
            RETURN 'N';
        ELSIF l_persona LIKE 'ADVISOR:%' THEN
            l_adv_user := SUBSTR(l_persona, 9);
            SELECT COUNT(*)
              INTO l_cnt
              FROM KOKU_COCURRICULAR_GROUP g
              JOIN KOKU_TEACHER t ON t.TEACHER_ID = g.ADVISOR_TEACHER_ID
             WHERE g.RECORD_STATUS = 'AKTIF'
               AND t.RECORD_STATUS = 'AKTIF'
               AND t.APEX_USERNAME = l_adv_user;

            RETURN CASE WHEN l_cnt = 0 THEN 'Y' ELSE 'N' END;
        END IF;

        IF has_role(l_app_id, l_user, 'PENTADBIR')
           OR has_role(l_app_id, l_user, 'PEMBACA') THEN
            RETURN 'N';
        END IF;

        IF NOT has_role(l_app_id, l_user, 'GURU_PENASIHAT') THEN
            RETURN 'N';
        END IF;

        SELECT COUNT(*)
          INTO l_cnt
          FROM KOKU_COCURRICULAR_GROUP g
          JOIN KOKU_TEACHER t ON t.TEACHER_ID = g.ADVISOR_TEACHER_ID
         WHERE g.RECORD_STATUS = 'AKTIF'
           AND t.RECORD_STATUS = 'AKTIF'
           AND t.APEX_USERNAME = l_user;

        RETURN CASE WHEN l_cnt = 0 THEN 'Y' ELSE 'N' END;
    END is_unlinked_advisor;

    PROCEDURE assert_can_manage_group (
        p_group_id IN NUMBER,
        p_app_id   IN NUMBER   DEFAULT NULL,
        p_username IN VARCHAR2 DEFAULT NULL
    ) IS
    BEGIN
        IF can_manage_group(p_group_id, p_app_id, p_username) <> 'Y' THEN
            RAISE_APPLICATION_ERROR(
                -20030,
                'Akses ditolak. Anda hanya dibenarkan mengurus rekod bagi kumpulan kokurikulum yang ditugaskan kepada anda.'
            );
        END IF;
    END assert_can_manage_group;

END KOKU_SECURITY_PKG;
/

-- ----------------------------------------------------------------------------
-- 7. Read-Only Dashboard Views (2 Role-Scoped Views)
--    SECURITY NOTE: Views filter via KOKU_SECURITY_PKG (fail-closed outside
--    APEX). APEX pages and DML processes must still bind authorization schemes.
-- ----------------------------------------------------------------------------

CREATE OR REPLACE VIEW KOKU_DASHBOARD_SUMMARY_V AS
    SELECT 'Murid Aktif' AS METRIC_LABEL, COUNT(*) AS METRIC_VALUE, 10 AS DISPLAY_ORDER
      FROM KOKU_STUDENT S
     WHERE S.RECORD_STATUS = 'AKTIF'
       AND KOKU_SECURITY_PKG.can_view_student(S.STUDENT_ID) = 'Y'
    UNION ALL
    SELECT 'Kumpulan Aktif', COUNT(*), 20
      FROM KOKU_COCURRICULAR_GROUP G
     WHERE G.RECORD_STATUS = 'AKTIF'
       AND KOKU_SECURITY_PKG.can_view_group(G.GROUP_ID) = 'Y'
    UNION ALL
    SELECT 'Aktiviti Akan Datang', COUNT(*), 30
      FROM KOKU_ACTIVITY_SCHEDULE S
      JOIN KOKU_ACTIVITY A ON A.ACTIVITY_ID = S.ACTIVITY_ID
      JOIN KOKU_COCURRICULAR_GROUP G ON G.GROUP_ID = S.GROUP_ID
     WHERE S.STARTS_AT >= SYSDATE
       AND A.RECORD_STATUS = 'AKTIF'
       AND G.RECORD_STATUS = 'AKTIF'
       AND KOKU_SECURITY_PKG.can_view_group(G.GROUP_ID) = 'Y'
    UNION ALL
    SELECT 'Hadir Bulan Ini', COUNT(*), 40
      FROM KOKU_ATTENDANCE_RECORD R
      JOIN KOKU_ACTIVITY_SCHEDULE S ON S.SCHEDULE_ID = R.SCHEDULE_ID
     WHERE R.ATTENDANCE_STATUS = 'HADIR'
       AND S.STARTS_AT >= TRUNC(SYSDATE, 'MM')
       AND S.STARTS_AT < ADD_MONTHS(TRUNC(SYSDATE, 'MM'), 1)
       AND KOKU_SECURITY_PKG.can_view_group(R.GROUP_ID) = 'Y';

CREATE OR REPLACE VIEW KOKU_UPCOMING_ACTIVITY_V AS
    SELECT S.SCHEDULE_ID,
           S.GROUP_ID,
           A.ACTIVITY_NAME,
           G.GROUP_NAME,
           G.CATEGORY_CODE,
           S.STARTS_AT,
           S.ENDS_AT,
           S.LOCATION,
           G.GROUP_NAME || ' - ' || TO_CHAR(S.STARTS_AT, 'DD-MM-YYYY HH24:MI') AS CARD_BODY
      FROM KOKU_ACTIVITY_SCHEDULE S
      JOIN KOKU_ACTIVITY A ON A.ACTIVITY_ID = S.ACTIVITY_ID
      JOIN KOKU_COCURRICULAR_GROUP G ON G.GROUP_ID = S.GROUP_ID
     WHERE S.STARTS_AT >= SYSDATE
       AND A.RECORD_STATUS = 'AKTIF'
       AND G.RECORD_STATUS = 'AKTIF'
       AND KOKU_SECURITY_PKG.can_view_group(G.GROUP_ID) = 'Y';

-- ============================================================================
-- End of 01_INSTALL.sql
-- ============================================================================
