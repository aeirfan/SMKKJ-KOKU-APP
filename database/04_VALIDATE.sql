-- ============================================================================
-- SMKKJ KOKU — Schema & Integrity Validation Script (04_VALIDATE.sql)
-- ============================================================================
-- Purpose     : Verifies installed KOKU_ objects and exercises all documented
--               integrity/boundary rules safely without leaving test data.
-- Safety      : Part 1 is strictly read-only.
--               Part 2 uses SAVEPOINT + guaranteed ROLLBACK TO SAVEPOINT so
--               zero __VAL_% synthetic rows remain in the schema.
-- Enable Output: In SQLcl / SQL Developer, run: SET SERVEROUTPUT ON
-- ============================================================================

-- ----------------------------------------------------------------------------
-- PART 1: Read-Only Object Inventory
-- ----------------------------------------------------------------------------

SELECT TABLE_NAME, NUM_ROWS, STATUS
  FROM USER_TABLES
 WHERE TABLE_NAME LIKE 'KOKU\_%' ESCAPE '\'
 ORDER BY TABLE_NAME;

SELECT VIEW_NAME, TEXT_LENGTH
  FROM USER_VIEWS
 WHERE VIEW_NAME LIKE 'KOKU\_%' ESCAPE '\'
 ORDER BY VIEW_NAME;

SELECT TRIGGER_NAME, TABLE_NAME, STATUS
  FROM USER_TRIGGERS
 WHERE TRIGGER_NAME LIKE 'KOKU\_%' ESCAPE '\'
 ORDER BY TRIGGER_NAME;

SELECT INDEX_NAME, TABLE_NAME, UNIQUENESS, STATUS
  FROM USER_INDEXES
 WHERE INDEX_NAME LIKE 'IX\_KOKU\_%' ESCAPE '\'
 ORDER BY INDEX_NAME;

SELECT OBJECT_TYPE, OBJECT_NAME, STATUS
  FROM USER_OBJECTS
 WHERE OBJECT_NAME = 'KOKU_SECURITY_PKG'
   AND OBJECT_TYPE IN ('PACKAGE', 'PACKAGE BODY')
 ORDER BY OBJECT_TYPE;

SELECT OBJECT_TYPE, OBJECT_NAME, STATUS
  FROM USER_OBJECTS
 WHERE OBJECT_NAME LIKE 'KOKU\_%' ESCAPE '\'
   AND STATUS <> 'VALID'
 ORDER BY OBJECT_TYPE, OBJECT_NAME;

-- ----------------------------------------------------------------------------
-- PART 2: Automated Structural & Boundary-Case Assertions (Rollback-Safe)
-- ----------------------------------------------------------------------------

-- Autonomous Database HIGH/MEDIUM services enable Parallel DML by default.
-- Disable it so sequential parent/child DML in one transaction avoids ORA-12839.
ALTER SESSION DISABLE PARALLEL DML;

DECLARE
    v_pass          PLS_INTEGER := 0;
    v_fail          PLS_INTEGER := 0;
    v_count         PLS_INTEGER;

    v_student_id    NUMBER;
    v_teacher_id    NUMBER;
    v_g_kelab_1     NUMBER;
    v_g_kelab_2     NUMBER;
    v_g_sukan       NUMBER;

    v_m_kelab_1     NUMBER;
    v_m_sukan       NUMBER;
    v_act_kelab_1   NUMBER;
    v_act_sukan     NUMBER;
    v_sch_kelab_1   NUMBER;
    v_sch_sukan     NUMBER;

    PROCEDURE record_pass(p_label IN VARCHAR2) IS
    BEGIN
        v_pass := v_pass + 1;
        DBMS_OUTPUT.PUT_LINE('[PASS] ' || p_label);
    END record_pass;

    PROCEDURE record_fail(p_label IN VARCHAR2, p_detail IN VARCHAR2) IS
    BEGIN
        v_fail := v_fail + 1;
        DBMS_OUTPUT.PUT_LINE('[FAIL] ' || p_label || ' -> ' || p_detail);
    END record_fail;

    PROCEDURE assert_count(p_label IN VARCHAR2, p_actual IN NUMBER, p_expected IN NUMBER) IS
    BEGIN
        IF p_actual = p_expected THEN
            record_pass(p_label || ' (' || p_actual || ')');
        ELSE
            record_fail(p_label, 'expected ' || p_expected || ', got ' || p_actual);
        END IF;
    END assert_count;
BEGIN
    -- Structural checks (before SAVEPOINT)
    SELECT COUNT(*) INTO v_count FROM USER_TABLES WHERE TABLE_NAME LIKE 'KOKU\_%' ESCAPE '\';
    assert_count('12 KOKU_ tables exist', v_count, 12);

    SELECT COUNT(*) INTO v_count FROM USER_VIEWS WHERE VIEW_NAME LIKE 'KOKU\_%' ESCAPE '\';
    assert_count('2 KOKU_ views exist', v_count, 2);

    SELECT COUNT(*) INTO v_count
      FROM USER_TRIGGERS
     WHERE TRIGGER_NAME LIKE 'KOKU\_%' ESCAPE '\'
       AND STATUS = 'ENABLED';
    assert_count('4 KOKU_ triggers enabled', v_count, 4);

    SELECT COUNT(*) INTO v_count FROM USER_INDEXES WHERE INDEX_NAME LIKE 'IX\_KOKU\_%' ESCAPE '\';
    assert_count('8 IX_KOKU_ indexes exist', v_count, 8);

    SELECT COUNT(*) INTO v_count
      FROM USER_INDEXES
     WHERE INDEX_NAME = 'UQ_KOKU_PAYMENT_REG_ONE_TIME'
       AND UNIQUENESS = 'UNIQUE';
    assert_count('UQ_KOKU_PAYMENT_REG_ONE_TIME unique index exists', v_count, 1);

    SELECT COUNT(*) INTO v_count
      FROM USER_OBJECTS
     WHERE OBJECT_NAME = 'KOKU_SECURITY_PKG'
       AND OBJECT_TYPE IN ('PACKAGE', 'PACKAGE BODY')
       AND STATUS = 'VALID';
    assert_count('2 KOKU_SECURITY_PKG objects valid', v_count, 2);

    SELECT COUNT(*) INTO v_count
      FROM USER_OBJECTS
     WHERE (OBJECT_NAME LIKE 'KOKU\_%' ESCAPE '\' OR OBJECT_NAME LIKE 'IX\_KOKU\_%' ESCAPE '\')
       AND STATUS <> 'VALID';
    assert_count('0 invalid KOKU_ objects', v_count, 0);

    SELECT COUNT(*) INTO v_count
      FROM USER_TAB_IDENTITY_COLS
     WHERE TABLE_NAME LIKE 'KOKU\_%' ESCAPE '\'
       AND GENERATION_TYPE = 'ALWAYS';
    assert_count('0 KOKU_ GENERATED ALWAYS identity columns', v_count, 0);

    SELECT COUNT(*) INTO v_count
      FROM USER_TAB_IDENTITY_COLS i
      JOIN USER_TAB_COLUMNS c
        ON c.TABLE_NAME = i.TABLE_NAME
       AND c.COLUMN_NAME = i.COLUMN_NAME
     WHERE i.TABLE_NAME LIKE 'KOKU\_%' ESCAPE '\'
       AND i.GENERATION_TYPE = 'BY DEFAULT'
       AND c.DEFAULT_ON_NULL = 'YES';
    assert_count('9 KOKU_ BY DEFAULT ON NULL identity columns', v_count, 9);

    -- Functional & boundary-case checks (isolated under SAVEPOINT)
    SAVEPOINT sp_koku_validate;

    BEGIN
        INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_STUDENT (IC_NUMBER, STUDENT_NAME, CLASS_NAME)
        VALUES ('100101-10-0991', 'Validation Student', '4 Val')
        RETURNING STUDENT_ID INTO v_student_id;

        INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_COCURRICULAR_GROUP (GROUP_NAME, CATEGORY_CODE)
        VALUES ('__VAL_KELAB_1', 'KELAB')
        RETURNING GROUP_ID INTO v_g_kelab_1;
        INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_CLUB (GROUP_ID, CATEGORY_CODE) VALUES (v_g_kelab_1, 'KELAB');

        INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_COCURRICULAR_GROUP (GROUP_NAME, CATEGORY_CODE)
        VALUES ('__VAL_KELAB_2', 'KELAB')
        RETURNING GROUP_ID INTO v_g_kelab_2;
        INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_CLUB (GROUP_ID, CATEGORY_CODE) VALUES (v_g_kelab_2, 'KELAB');

        INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_COCURRICULAR_GROUP (GROUP_NAME, CATEGORY_CODE)
        VALUES ('__VAL_SUKAN_1', 'SUKAN_PERMAINAN')
        RETURNING GROUP_ID INTO v_g_sukan;
        INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_SPORTS_TEAM (GROUP_ID, CATEGORY_CODE) VALUES (v_g_sukan, 'SUKAN_PERMAINAN');

        INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_STUDENT_MEMBERSHIP (STUDENT_ID, GROUP_ID, MEMBERSHIP_START, MEMBERSHIP_END, RECORD_STATUS)
        VALUES (v_student_id, v_g_kelab_1, DATE '2026-01-01', DATE '2026-06-30', 'TAMAT')
        RETURNING MEMBERSHIP_ID INTO v_m_kelab_1;

        INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ACTIVITY (GROUP_ID, ACTIVITY_NAME)
        VALUES (v_g_kelab_1, '__VAL_ACT_K1')
        RETURNING ACTIVITY_ID INTO v_act_kelab_1;

        INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ACTIVITY (GROUP_ID, ACTIVITY_NAME)
        VALUES (v_g_sukan, '__VAL_ACT_S1')
        RETURNING ACTIVITY_ID INTO v_act_sukan;

        INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ACTIVITY_SCHEDULE (ACTIVITY_ID, GROUP_ID, STARTS_AT, ENDS_AT, LOCATION)
        VALUES (v_act_kelab_1, v_g_kelab_1, DATE '2026-02-01' + 14/24, DATE '2026-02-01' + 16/24, 'Val Room')
        RETURNING SCHEDULE_ID INTO v_sch_kelab_1;

        INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ACTIVITY_SCHEDULE (ACTIVITY_ID, GROUP_ID, STARTS_AT, ENDS_AT, LOCATION)
        VALUES (v_act_sukan, v_g_sukan, DATE '2026-02-02' + 14/24, DATE '2026-02-02' + 16/24, 'Val Field')
        RETURNING SCHEDULE_ID INTO v_sch_sukan;

        -- Test 1: Overlapping membership in the SAME category must fail with -20004
        BEGIN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_STUDENT_MEMBERSHIP (STUDENT_ID, GROUP_ID, MEMBERSHIP_START, MEMBERSHIP_END, RECORD_STATUS)
            VALUES (v_student_id, v_g_kelab_2, DATE '2026-06-01', NULL, 'AKTIF');
            record_fail('Test 1: Overlapping same-category membership rejected', 'insert unexpectedly succeeded');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = -20004 THEN
                    record_pass('Test 1: Overlapping same-category membership rejected (-20004)');
                ELSE
                    record_fail('Test 1: Overlapping same-category membership rejected', 'unexpected SQLCODE ' || SQLCODE);
                END IF;
        END;

        -- Test 2: Non-overlapping same category AND concurrent different category must succeed
        BEGIN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_STUDENT_MEMBERSHIP (STUDENT_ID, GROUP_ID, MEMBERSHIP_START, MEMBERSHIP_END, RECORD_STATUS)
            VALUES (v_student_id, v_g_kelab_2, DATE '2026-07-01', NULL, 'AKTIF');

            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_STUDENT_MEMBERSHIP (STUDENT_ID, GROUP_ID, MEMBERSHIP_START, MEMBERSHIP_END, RECORD_STATUS)
            VALUES (v_student_id, v_g_sukan, DATE '2026-01-01', NULL, 'AKTIF')
            RETURNING MEMBERSHIP_ID INTO v_m_sukan;

            record_pass('Test 2: Non-overlapping same-category and concurrent cross-category memberships allowed');
        EXCEPTION
            WHEN OTHERS THEN
                record_fail('Test 2: Valid memberships allowed', SQLERRM);
        END;

        -- Test 3: Cross-group attendance (KELAB membership + SUKAN schedule) must fail with -2291
        BEGIN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ATTENDANCE_RECORD (MEMBERSHIP_ID, SCHEDULE_ID, GROUP_ID, ATTENDANCE_STATUS)
            VALUES (v_m_kelab_1, v_sch_sukan, v_g_sukan, 'HADIR');
            record_fail('Test 3: Cross-group attendance rejected', 'insert unexpectedly succeeded');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = -2291 THEN
                    record_pass('Test 3: Cross-group attendance rejected (-2291)');
                ELSE
                    record_fail('Test 3: Cross-group attendance rejected', 'unexpected SQLCODE ' || SQLCODE);
                END IF;
        END;

        -- Test 4: Valid attendance accepted, then duplicate (MEMBERSHIP_ID, SCHEDULE_ID) fails with -1
        BEGIN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ATTENDANCE_RECORD (MEMBERSHIP_ID, SCHEDULE_ID, GROUP_ID, ATTENDANCE_STATUS)
            VALUES (v_m_kelab_1, v_sch_kelab_1, v_g_kelab_1, 'HADIR');

            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ATTENDANCE_RECORD (MEMBERSHIP_ID, SCHEDULE_ID, GROUP_ID, ATTENDANCE_STATUS)
            VALUES (v_m_kelab_1, v_sch_kelab_1, v_g_kelab_1, 'BERSEBAB');

            record_fail('Test 4: Duplicate attendance rejected', 'second insert unexpectedly succeeded');
        EXCEPTION
            WHEN DUP_VAL_ON_INDEX THEN
                record_pass('Test 4: Duplicate attendance rejected (-1)');
            WHEN OTHERS THEN
                record_fail('Test 4: Duplicate attendance rejected', 'unexpected SQLCODE ' || SQLCODE);
        END;

        -- Test 5a: Group achievement without MEMBERSHIP_ID allowed
        BEGIN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ACHIEVEMENT (GROUP_ID, MEMBERSHIP_ID, ACHIEVEMENT_TITLE, ACHIEVED_ON)
            VALUES (v_g_kelab_1, NULL, '__VAL_GRP_ACH', DATE '2026-03-01');
            record_pass('Test 5a: Group achievement without MEMBERSHIP_ID allowed');
        EXCEPTION
            WHEN OTHERS THEN
                record_fail('Test 5a: Group achievement without MEMBERSHIP_ID allowed', SQLERRM);
        END;

        -- Test 5b: Cross-group MEMBERSHIP_ID achievement must fail with -2291
        BEGIN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ACHIEVEMENT (GROUP_ID, MEMBERSHIP_ID, ACHIEVEMENT_TITLE, ACHIEVED_ON)
            VALUES (v_g_kelab_1, v_m_sukan, '__VAL_BAD_ACH', DATE '2026-03-01');
            record_fail('Test 5b: Cross-group achievement membership rejected', 'insert unexpectedly succeeded');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = -2291 THEN
                    record_pass('Test 5b: Cross-group achievement membership rejected (-2291)');
                ELSE
                    record_fail('Test 5b: Cross-group achievement membership rejected', 'unexpected SQLCODE ' || SQLCODE);
                END IF;
        END;

        -- Test 6a: Mismatched subtype insert (KELAB group into KOKU_SPORTS_TEAM) fails with -20003
        BEGIN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_SPORTS_TEAM (GROUP_ID, CATEGORY_CODE)
            VALUES (v_g_kelab_1, 'SUKAN_PERMAINAN');
            record_fail('Test 6a: Mismatched subtype insert rejected', 'insert unexpectedly succeeded');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = -20003 THEN
                    record_pass('Test 6a: Mismatched subtype insert rejected (-20003)');
                ELSE
                    record_fail('Test 6a: Mismatched subtype insert rejected', 'unexpected SQLCODE ' || SQLCODE);
                END IF;
        END;

        -- Test 6b: Schedule with ENDS_AT <= STARTS_AT must fail with -2290
        BEGIN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ACTIVITY_SCHEDULE (ACTIVITY_ID, GROUP_ID, STARTS_AT, ENDS_AT)
            VALUES (v_act_kelab_1, v_g_kelab_1, DATE '2026-04-01' + 16/24, DATE '2026-04-01' + 14/24);
            record_fail('Test 6b: Invalid schedule time range rejected', 'insert unexpectedly succeeded');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = -2290 THEN
                    record_pass('Test 6b: Invalid schedule time range rejected (-2290)');
                ELSE
                    record_fail('Test 6b: Invalid schedule time range rejected', 'unexpected SQLCODE ' || SQLCODE);
                END IF;
        END;

        -- Test 7a: Invalid IC_NUMBER format must fail with -2290
        BEGIN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_STUDENT (IC_NUMBER, STUDENT_NAME, CLASS_NAME)
            VALUES ('12345', 'Invalid IC Student', '4 Val');
            record_fail('Test 7a: Invalid IC_NUMBER format rejected', 'insert unexpectedly succeeded');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = -2290 THEN
                    record_pass('Test 7a: Invalid IC_NUMBER format rejected (-2290)');
                ELSE
                    record_fail('Test 7a: Invalid IC_NUMBER format rejected', 'unexpected SQLCODE ' || SQLCODE);
                END IF;
        END;

        -- Test 7b: Duplicate IC_NUMBER must fail with -1
        BEGIN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_STUDENT (IC_NUMBER, STUDENT_NAME, CLASS_NAME)
            VALUES ('100101-10-0991', 'Duplicate IC Student', '4 Val');
            record_fail('Test 7b: Duplicate IC_NUMBER rejected', 'insert unexpectedly succeeded');
        EXCEPTION
            WHEN DUP_VAL_ON_INDEX THEN
                record_pass('Test 7b: Duplicate IC_NUMBER rejected (-1)');
            WHEN OTHERS THEN
                record_fail('Test 7b: Duplicate IC_NUMBER rejected', 'unexpected SQLCODE ' || SQLCODE);
        END;

        -- Test 8a: KOKU_TEACHER.APEX_USERNAME rejects lowercase (-2290) and duplicates (-1)
        BEGIN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_TEACHER (IC_NUMBER, TEACHER_NAME, APEX_USERNAME)
            VALUES ('800101-10-0991', 'Lowercase User Teacher', 'cikgu_val');
            record_fail('Test 8a: Lowercase APEX_USERNAME rejected', 'insert unexpectedly succeeded');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = -2290 THEN
                    record_pass('Test 8a-i: Lowercase APEX_USERNAME rejected (-2290)');
                ELSE
                    record_fail('Test 8a-i: Lowercase APEX_USERNAME rejected', 'unexpected SQLCODE ' || SQLCODE);
                END IF;
        END;

        BEGIN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_TEACHER (IC_NUMBER, TEACHER_NAME, APEX_USERNAME)
            VALUES ('800101-10-0991', 'Validation Advisor', '__VAL_ADV1')
            RETURNING TEACHER_ID INTO v_teacher_id;

            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_TEACHER (IC_NUMBER, TEACHER_NAME, APEX_USERNAME)
            VALUES ('800102-10-0993', 'Duplicate User Teacher', '__VAL_ADV1');
            record_fail('Test 8a-ii: Duplicate APEX_USERNAME rejected', 'second insert unexpectedly succeeded');
        EXCEPTION
            WHEN DUP_VAL_ON_INDEX THEN
                record_pass('Test 8a-ii: Duplicate APEX_USERNAME rejected (-1)');
            WHEN OTHERS THEN
                record_fail('Test 8a-ii: Duplicate APEX_USERNAME rejected', 'unexpected SQLCODE ' || SQLCODE);
        END;

        -- Test 8b: KOKU_SECURITY_PKG.is_group_advisor scopes strictly to assigned active teacher
        BEGIN
            UPDATE /*+ DISABLE_PARALLEL_DML */ KOKU_COCURRICULAR_GROUP
               SET ADVISOR_TEACHER_ID = v_teacher_id
             WHERE GROUP_ID = v_g_kelab_1;

            IF KOKU_SECURITY_PKG.is_group_advisor(v_g_kelab_1, '__VAL_ADV1') = 'Y'
               AND KOKU_SECURITY_PKG.is_group_advisor(v_g_sukan, '__VAL_ADV1') = 'N'
               AND KOKU_SECURITY_PKG.is_group_advisor(v_g_kelab_1, '__VAL_OTHER') = 'N' THEN
                UPDATE /*+ DISABLE_PARALLEL_DML */ KOKU_TEACHER
                   SET RECORD_STATUS = 'TIDAK_AKTIF'
                 WHERE TEACHER_ID = v_teacher_id;

                IF KOKU_SECURITY_PKG.is_group_advisor(v_g_kelab_1, '__VAL_ADV1') = 'N' THEN
                    record_pass('Test 8b: KOKU_SECURITY_PKG.is_group_advisor enforces assigned group and AKTIF status');
                ELSE
                    record_fail('Test 8b: Inactive teacher denied', 'returned Y for TIDAK_AKTIF teacher');
                END IF;
            ELSE
                record_fail('Test 8b: Advisor group scoping', 'unexpected is_group_advisor return value');
            END IF;
        EXCEPTION
            WHEN OTHERS THEN
                record_fail('Test 8b: Advisor group scoping', SQLERRM);
        END;

        -- Test 8c: Outside APEX session, can_view_group / can_manage_group fail closed & assert raises -20030
        BEGIN
            IF KOKU_SECURITY_PKG.can_view_group(v_g_kelab_1) = 'N'
               AND KOKU_SECURITY_PKG.can_manage_group(v_g_kelab_1) = 'N' THEN
                BEGIN
                    KOKU_SECURITY_PKG.assert_can_manage_group(v_g_kelab_1);
                    record_fail('Test 8c: assert_can_manage_group fail-closed', 'did not raise -20030');
                EXCEPTION
                    WHEN OTHERS THEN
                        IF SQLCODE = -20030 THEN
                            record_pass('Test 8c: KOKU_SECURITY_PKG fails closed outside APEX session (-20030)');
                        ELSE
                            record_fail('Test 8c: assert_can_manage_group fail-closed', 'unexpected SQLCODE ' || SQLCODE);
                        END IF;
                END;
            ELSE
                record_fail('Test 8c: Fail-closed outside APEX', 'can_view_group or can_manage_group did not return N');
            END IF;
        END;

        -- Test 9a: Duplicate active RM10 YURAN_PENDAFTARAN must fail with -1
        DECLARE
            v_pay_id NUMBER;
        BEGIN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_PAYMENT (STUDENT_ID, PAYMENT_TYPE, AMOUNT, PAID_ON, PAYMENT_STATUS, RECEIPT_REFERENCE)
            VALUES (v_student_id, 'YURAN_PENDAFTARAN', 10.00, DATE '2026-02-01', 'DIREKOD', '__VAL_R1')
            RETURNING PAYMENT_ID INTO v_pay_id;

            BEGIN
                INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_PAYMENT (STUDENT_ID, PAYMENT_TYPE, AMOUNT, PAID_ON, PAYMENT_STATUS, RECEIPT_REFERENCE)
                VALUES (v_student_id, 'YURAN_PENDAFTARAN', 10.00, DATE '2026-02-02', 'DISAHKAN', '__VAL_R2');
                record_fail('Test 9a: Duplicate active registration payment rejected', 'second insert unexpectedly succeeded');
            EXCEPTION
                WHEN DUP_VAL_ON_INDEX THEN
                    record_pass('Test 9a: Duplicate active YURAN_PENDAFTARAN rejected (-1)');
                WHEN OTHERS THEN
                    record_fail('Test 9a: Duplicate active registration payment rejected', 'unexpected SQLCODE ' || SQLCODE);
            END;

            -- Test 9b: Cancelling prior fee allows re-recording; AMOUNT <= 0 fails with -2290
            UPDATE /*+ DISABLE_PARALLEL_DML */ KOKU_PAYMENT
               SET PAYMENT_STATUS = 'DIBATALKAN'
             WHERE PAYMENT_ID = v_pay_id;

            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_PAYMENT (STUDENT_ID, PAYMENT_TYPE, AMOUNT, PAID_ON, PAYMENT_STATUS, RECEIPT_REFERENCE)
            VALUES (v_student_id, 'YURAN_PENDAFTARAN', 10.00, DATE '2026-02-03', 'DISAHKAN', '__VAL_R3');

            BEGIN
                INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_PAYMENT (STUDENT_ID, PAYMENT_TYPE, AMOUNT, PAID_ON, PAYMENT_STATUS)
                VALUES (v_student_id, 'LAIN_LAIN', 0, DATE '2026-02-04', 'DIREKOD');
                record_fail('Test 9b: Zero amount payment rejected', 'insert unexpectedly succeeded');
            EXCEPTION
                WHEN OTHERS THEN
                    IF SQLCODE = -2290 THEN
                        record_pass('Test 9b: Re-record after DIBATALKAN allowed and AMOUNT <= 0 rejected (-2290)');
                    ELSE
                        record_fail('Test 9b: Zero amount payment rejected', 'unexpected SQLCODE ' || SQLCODE);
                    END IF;
            END;
        EXCEPTION
            WHEN OTHERS THEN
                record_fail('Test 9a/9b: Payment rules', SQLERRM);
        END;

        -- Test 9c: Real admin & preview mode fail closed outside APEX session
        IF KOKU_SECURITY_PKG.is_real_admin = 'N'
           AND KOKU_SECURITY_PKG.is_preview_active = 'N'
           AND KOKU_SECURITY_PKG.has_advisor_or_admin_rights = 'N' THEN
            record_pass('Test 9c: Preview mode & real admin checks fail closed outside APEX');
        ELSE
            record_fail('Test 9c: Preview mode fail-closed', 'expected all N outside APEX session');
        END IF;

        -- Test 10: Simulate APEX formAutoRowProcessing (explicit NULL PK INSERT + UPDATE + DELETE)
        DECLARE
            v_c_student NUMBER;
            v_c_teacher NUMBER;
            v_c_group   NUMBER;
            v_c_member  NUMBER;
            v_c_act     NUMBER;
            v_c_sch     NUMBER;
            v_c_ach     NUMBER;
            v_c_pay     NUMBER;
        BEGIN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_STUDENT (STUDENT_ID, IC_NUMBER, STUDENT_NAME, CLASS_NAME, RECORD_STATUS)
            VALUES (NULL, '110202-10-0999', '__VAL_CRUD_MURID', '4 Val', 'AKTIF')
            RETURNING STUDENT_ID INTO v_c_student;
            UPDATE /*+ DISABLE_PARALLEL_DML */ KOKU_STUDENT SET CLASS_NAME = '5 Val' WHERE STUDENT_ID = v_c_student;

            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_TEACHER (TEACHER_ID, IC_NUMBER, TEACHER_NAME, RECORD_STATUS)
            VALUES (NULL, '810202-10-0997', '__VAL_CRUD_GURU', 'AKTIF')
            RETURNING TEACHER_ID INTO v_c_teacher;
            UPDATE /*+ DISABLE_PARALLEL_DML */ KOKU_TEACHER SET TEACHER_NAME = '__VAL_CRUD_GURU2' WHERE TEACHER_ID = v_c_teacher;

            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_COCURRICULAR_GROUP (GROUP_ID, GROUP_NAME, CATEGORY_CODE, ADVISOR_TEACHER_ID, RECORD_STATUS)
            VALUES (NULL, '__VAL_CRUD_KUMP', 'SUKAN_PERMAINAN', v_c_teacher, 'AKTIF')
            RETURNING GROUP_ID INTO v_c_group;
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_SPORTS_TEAM (GROUP_ID, CATEGORY_CODE) VALUES (v_c_group, 'SUKAN_PERMAINAN');
            UPDATE /*+ DISABLE_PARALLEL_DML */ KOKU_COCURRICULAR_GROUP SET GROUP_NAME = '__VAL_CRUD_KUMP2' WHERE GROUP_ID = v_c_group;

            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_STUDENT_MEMBERSHIP (MEMBERSHIP_ID, STUDENT_ID, GROUP_ID, MEMBERSHIP_START, RECORD_STATUS)
            VALUES (NULL, v_c_student, v_c_group, DATE '2026-01-01', 'AKTIF')
            RETURNING MEMBERSHIP_ID INTO v_c_member;
            UPDATE /*+ DISABLE_PARALLEL_DML */ KOKU_STUDENT_MEMBERSHIP SET RECORD_STATUS = 'TAMAT' WHERE MEMBERSHIP_ID = v_c_member;

            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ACTIVITY (ACTIVITY_ID, GROUP_ID, ACTIVITY_NAME, RECORD_STATUS)
            VALUES (NULL, v_c_group, '__VAL_CRUD_AKT', 'AKTIF')
            RETURNING ACTIVITY_ID INTO v_c_act;
            UPDATE /*+ DISABLE_PARALLEL_DML */ KOKU_ACTIVITY SET ACTIVITY_NAME = '__VAL_CRUD_AKT2' WHERE ACTIVITY_ID = v_c_act;

            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ACTIVITY_SCHEDULE (SCHEDULE_ID, ACTIVITY_ID, GROUP_ID, STARTS_AT, ENDS_AT, LOCATION)
            VALUES (NULL, v_c_act, v_c_group, DATE '2026-05-01' + 14/24, DATE '2026-05-01' + 16/24, 'Val')
            RETURNING SCHEDULE_ID INTO v_c_sch;
            UPDATE /*+ DISABLE_PARALLEL_DML */ KOKU_ACTIVITY_SCHEDULE SET LOCATION = 'Val 2' WHERE SCHEDULE_ID = v_c_sch;

            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ACHIEVEMENT (ACHIEVEMENT_ID, GROUP_ID, MEMBERSHIP_ID, ACHIEVEMENT_TITLE, ACHIEVED_ON)
            VALUES (NULL, v_c_group, v_c_member, '__VAL_CRUD_ACH', DATE '2026-05-02')
            RETURNING ACHIEVEMENT_ID INTO v_c_ach;
            UPDATE /*+ DISABLE_PARALLEL_DML */ KOKU_ACHIEVEMENT SET ACHIEVEMENT_LEVEL = 'Daerah' WHERE ACHIEVEMENT_ID = v_c_ach;

            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_PAYMENT (PAYMENT_ID, STUDENT_ID, PAYMENT_TYPE, AMOUNT, PAID_ON, PAYMENT_STATUS)
            VALUES (NULL, v_c_student, 'YURAN_PENDAFTARAN', 10.00, DATE '2026-05-03', 'DIREKOD')
            RETURNING PAYMENT_ID INTO v_c_pay;
            UPDATE /*+ DISABLE_PARALLEL_DML */ KOKU_PAYMENT SET PAYMENT_STATUS = 'DISAHKAN' WHERE PAYMENT_ID = v_c_pay;

            DELETE /*+ DISABLE_PARALLEL_DML */ FROM KOKU_PAYMENT            WHERE PAYMENT_ID     = v_c_pay;
            DELETE /*+ DISABLE_PARALLEL_DML */ FROM KOKU_ACHIEVEMENT        WHERE ACHIEVEMENT_ID = v_c_ach;
            DELETE /*+ DISABLE_PARALLEL_DML */ FROM KOKU_ACTIVITY_SCHEDULE  WHERE SCHEDULE_ID    = v_c_sch;
            DELETE /*+ DISABLE_PARALLEL_DML */ FROM KOKU_ACTIVITY           WHERE ACTIVITY_ID    = v_c_act;
            DELETE /*+ DISABLE_PARALLEL_DML */ FROM KOKU_STUDENT_MEMBERSHIP WHERE MEMBERSHIP_ID  = v_c_member;
            DELETE /*+ DISABLE_PARALLEL_DML */ FROM KOKU_SPORTS_TEAM        WHERE GROUP_ID       = v_c_group;
            DELETE /*+ DISABLE_PARALLEL_DML */ FROM KOKU_COCURRICULAR_GROUP WHERE GROUP_ID       = v_c_group;
            DELETE /*+ DISABLE_PARALLEL_DML */ FROM KOKU_TEACHER            WHERE TEACHER_ID     = v_c_teacher;
            DELETE /*+ DISABLE_PARALLEL_DML */ FROM KOKU_STUDENT            WHERE STUDENT_ID     = v_c_student;

            record_pass('Test 10: APEX-style NULL PK INSERT + UPDATE + DELETE succeeded across all 8 form tables');
        EXCEPTION
            WHEN OTHERS THEN
                record_fail('Test 10: APEX-style NULL PK CRUD', SQLERRM);
        END;

        ROLLBACK TO sp_koku_validate;
        ROLLBACK; -- End validation transaction cleanly so subsequent ALTER SESSION commands succeed
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_koku_validate;
            ROLLBACK;
            record_fail('Unexpected validation harness error', SQLERRM);
    END;

    DBMS_OUTPUT.PUT_LINE('--- SUMMARY: ' || v_pass || ' passed, ' || v_fail || ' failed (all test rows rolled back) ---');

    IF v_fail > 0 THEN
        RAISE_APPLICATION_ERROR(-20999, 'SMKKJ KOKU validation failed: ' || v_fail || ' check(s) failed.');
    END IF;
END;
/

-- ============================================================================
-- End of 04_VALIDATE.sql
-- ============================================================================
