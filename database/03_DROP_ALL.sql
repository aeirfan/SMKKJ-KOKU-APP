-- ============================================================================
-- SMKKJ KOKU — Schema Teardown Script (03_DROP_ALL.sql)
-- ============================================================================
-- WARNING: DESTRUCTIVE — DEV / STAGING RESET ONLY!
--          Before running, confirm you are connected to the intended schema,
--          verify backups exist, and check no active sessions hold locks.
--
-- Safety : Drops objects in strict dependency order WITHOUT permanent removal
--          so Oracle Recycle Bin recovery remains available when enabled.
-- Idempotent : Ignores ORA-00942 (table/view missing), ORA-04043 (package
--              missing), and ORA-04080 (trigger missing); re-raises all others.
-- ============================================================================

DECLARE
    PROCEDURE safe_drop(p_sql IN VARCHAR2) IS
    BEGIN
        EXECUTE IMMEDIATE p_sql;
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE IN (-942, -4043, -4080) THEN
                NULL; -- Object does not exist; safe to continue.
            ELSE
                RAISE;
            END IF;
    END safe_drop;
BEGIN
    -- 1. Views
    safe_drop('DROP VIEW KOKU_UPCOMING_ACTIVITY_V');
    safe_drop('DROP VIEW KOKU_DASHBOARD_SUMMARY_V');

    -- 2. Packages
    safe_drop('DROP PACKAGE KOKU_SECURITY_PKG');

    -- 3. Triggers
    safe_drop('DROP TRIGGER KOKU_MEMBERSHIP_NO_OVERLAP_TRG');
    safe_drop('DROP TRIGGER KOKU_SPORTS_CATEGORY_TRG');
    safe_drop('DROP TRIGGER KOKU_UNIFORMED_CATEGORY_TRG');
    safe_drop('DROP TRIGGER KOKU_CLUB_CATEGORY_TRG');

    -- 4. Child & Transactional Tables (reverse dependency order)
    safe_drop('DROP TABLE KOKU_PAYMENT');
    safe_drop('DROP TABLE KOKU_ACHIEVEMENT');
    safe_drop('DROP TABLE KOKU_ATTENDANCE_RECORD');
    safe_drop('DROP TABLE KOKU_ACTIVITY_SCHEDULE');
    safe_drop('DROP TABLE KOKU_ACTIVITY');
    safe_drop('DROP TABLE KOKU_STUDENT_MEMBERSHIP');

    -- 5. Category Subtype Tables
    safe_drop('DROP TABLE KOKU_SPORTS_TEAM');
    safe_drop('DROP TABLE KOKU_UNIFORMED_BODY');
    safe_drop('DROP TABLE KOKU_CLUB');

    -- 6. Parent Master Tables
    safe_drop('DROP TABLE KOKU_COCURRICULAR_GROUP');
    safe_drop('DROP TABLE KOKU_TEACHER');
    safe_drop('DROP TABLE KOKU_STUDENT');

    DBMS_OUTPUT.PUT_LINE('03_DROP_ALL.sql selesai. Semua objek KOKU_ telah digugurkan.');
END;
/

-- ============================================================================
-- End of 03_DROP_ALL.sql
-- ============================================================================
