-- ============================================================================
-- SMKKJ KOKU — Synthetic Development/Staging Seed Data (02_SEED_DATA.sql)
-- ============================================================================
-- WARNING: DEV / STAGING ONLY — DO NOT RUN IN PRODUCTION!
--          NEVER wire this script into APEX supporting-objects autoInstall.
--
-- Purpose     : Populates minimal synthetic SMK Kampung Jawa test records so
--               developers can verify pages, reports, and dashboard views in
--               non-production environments. Contains ZERO real student PII
--               and ZERO unrelated sample-app data.
-- Idempotent  : Safe to re-run (uses MERGE and existence checks on natural keys).
-- Payments    : Intentionally inserts NO KOKU_PAYMENT rows because the RM10
--               one-time fee policy is still an open decision (docs/PRD.md).
-- ============================================================================

-- Autonomous Database HIGH/MEDIUM services enable Parallel DML by default.
-- Disable it so sequential parent/child DML in one transaction avoids ORA-12839.
ALTER SESSION DISABLE PARALLEL DML;

DECLARE
    v_t1_id         NUMBER;
    v_t2_id         NUMBER;
    v_t3_id         NUMBER;

    v_s1_id         NUMBER;
    v_s2_id         NUMBER;
    v_s3_id         NUMBER;
    v_s4_id         NUMBER;

    v_g_robotik     NUMBER;
    v_g_bm          NUMBER;
    v_g_pengakap    NUMBER;
    v_g_bola        NUMBER;

    v_m_s1_bm_old   NUMBER;
    v_m_s1_rob      NUMBER;
    v_m_s1_peng     NUMBER;
    v_m_s2_rob      NUMBER;
    v_m_s3_peng     NUMBER;
    v_m_s4_bola     NUMBER;

    v_act_rob       NUMBER;
    v_act_peng      NUMBER;
    v_act_bola      NUMBER;

    v_sch_rob_past  NUMBER;

    PROCEDURE ensure_membership(
        p_student_id IN  NUMBER,
        p_group_id   IN  NUMBER,
        p_start      IN  DATE,
        p_end        IN  DATE,
        p_status     IN  VARCHAR2,
        p_id         OUT NUMBER
    ) IS
    BEGIN
        SELECT MEMBERSHIP_ID
          INTO p_id
          FROM KOKU_STUDENT_MEMBERSHIP
         WHERE STUDENT_ID = p_student_id
           AND GROUP_ID = p_group_id
           AND MEMBERSHIP_START = p_start;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_STUDENT_MEMBERSHIP (
                STUDENT_ID, GROUP_ID, MEMBERSHIP_START, MEMBERSHIP_END, RECORD_STATUS
            ) VALUES (
                p_student_id, p_group_id, p_start, p_end, p_status
            )
            RETURNING MEMBERSHIP_ID INTO p_id;
    END ensure_membership;

    PROCEDURE ensure_activity(
        p_group_id IN  NUMBER,
        p_name     IN  VARCHAR2,
        p_status   IN  VARCHAR2,
        p_id       OUT NUMBER
    ) IS
    BEGIN
        SELECT ACTIVITY_ID
          INTO p_id
          FROM KOKU_ACTIVITY
         WHERE GROUP_ID = p_group_id
           AND ACTIVITY_NAME = p_name;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ACTIVITY (GROUP_ID, ACTIVITY_NAME, RECORD_STATUS)
            VALUES (p_group_id, p_name, p_status)
            RETURNING ACTIVITY_ID INTO p_id;
    END ensure_activity;

    PROCEDURE ensure_schedule(
        p_activity_id IN  NUMBER,
        p_group_id    IN  NUMBER,
        p_starts_at   IN  DATE,
        p_ends_at     IN  DATE,
        p_location    IN  VARCHAR2,
        p_id          OUT NUMBER
    ) IS
    BEGIN
        SELECT SCHEDULE_ID
          INTO p_id
          FROM KOKU_ACTIVITY_SCHEDULE
         WHERE ACTIVITY_ID = p_activity_id
           AND GROUP_ID = p_group_id
           AND STARTS_AT = p_starts_at;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ACTIVITY_SCHEDULE (
                ACTIVITY_ID, GROUP_ID, STARTS_AT, ENDS_AT, LOCATION
            ) VALUES (
                p_activity_id, p_group_id, p_starts_at, p_ends_at, p_location
            )
            RETURNING SCHEDULE_ID INTO p_id;
    END ensure_schedule;
BEGIN
    -- 1. Teachers (3 synthetic advisors)
    MERGE /*+ DISABLE_PARALLEL_DML */ INTO KOKU_TEACHER t
    USING (
        SELECT 'G-DEV-001' AS STAFF_CODE, 'Cikgu Ahmad bin Ismail (DEV)' AS TEACHER_NAME FROM DUAL UNION ALL
        SELECT 'G-DEV-002', 'Cikgu Siti binti Rahman (DEV)' FROM DUAL UNION ALL
        SELECT 'G-DEV-003', 'Cikgu Bala a/l Krishnan (DEV)' FROM DUAL
    ) s
    ON (t.STAFF_CODE = s.STAFF_CODE)
    WHEN MATCHED THEN
        UPDATE SET t.TEACHER_NAME = s.TEACHER_NAME,
                   t.UPDATED_AT = SYSTIMESTAMP,
                   t.UPDATED_BY = COALESCE(SYS_CONTEXT('APEX$SESSION', 'APP_USER'), USER)
    WHEN NOT MATCHED THEN
        INSERT (STAFF_CODE, TEACHER_NAME, RECORD_STATUS)
        VALUES (s.STAFF_CODE, s.TEACHER_NAME, 'AKTIF');

    SELECT TEACHER_ID INTO v_t1_id FROM KOKU_TEACHER WHERE STAFF_CODE = 'G-DEV-001';
    SELECT TEACHER_ID INTO v_t2_id FROM KOKU_TEACHER WHERE STAFF_CODE = 'G-DEV-002';
    SELECT TEACHER_ID INTO v_t3_id FROM KOKU_TEACHER WHERE STAFF_CODE = 'G-DEV-003';

    -- 2. Students (4 synthetic students — NO real PII)
    MERGE /*+ DISABLE_PARALLEL_DML */ INTO KOKU_STUDENT t
    USING (
        SELECT 'M-DEV-001' AS STUDENT_CODE, 'Murid Ujian Satu'   AS STUDENT_NAME, '4 Arif'    AS CLASS_NAME FROM DUAL UNION ALL
        SELECT 'M-DEV-002', 'Murid Ujian Dua',   '4 Bestari' FROM DUAL UNION ALL
        SELECT 'M-DEV-003', 'Murid Ujian Tiga',  '5 Arif'    FROM DUAL UNION ALL
        SELECT 'M-DEV-004', 'Murid Ujian Empat', '5 Bestari' FROM DUAL
    ) s
    ON (t.STUDENT_CODE = s.STUDENT_CODE)
    WHEN MATCHED THEN
        UPDATE SET t.STUDENT_NAME = s.STUDENT_NAME,
                   t.CLASS_NAME = s.CLASS_NAME,
                   t.UPDATED_AT = SYSTIMESTAMP,
                   t.UPDATED_BY = COALESCE(SYS_CONTEXT('APEX$SESSION', 'APP_USER'), USER)
    WHEN NOT MATCHED THEN
        INSERT (STUDENT_CODE, STUDENT_NAME, CLASS_NAME, RECORD_STATUS)
        VALUES (s.STUDENT_CODE, s.STUDENT_NAME, s.CLASS_NAME, 'AKTIF');

    SELECT STUDENT_ID INTO v_s1_id FROM KOKU_STUDENT WHERE STUDENT_CODE = 'M-DEV-001';
    SELECT STUDENT_ID INTO v_s2_id FROM KOKU_STUDENT WHERE STUDENT_CODE = 'M-DEV-002';
    SELECT STUDENT_ID INTO v_s3_id FROM KOKU_STUDENT WHERE STUDENT_CODE = 'M-DEV-003';
    SELECT STUDENT_ID INTO v_s4_id FROM KOKU_STUDENT WHERE STUDENT_CODE = 'M-DEV-004';

    -- 3. Co-Curricular Groups (4 groups covering all 3 categories) + subtypes
    MERGE /*+ DISABLE_PARALLEL_DML */ INTO KOKU_COCURRICULAR_GROUP t
    USING (
        SELECT 'Kelab Robotik'        AS GROUP_NAME, 'KELAB'            AS CATEGORY_CODE, v_t1_id AS ADVISOR_TEACHER_ID FROM DUAL UNION ALL
        SELECT 'Kelab Bahasa Melayu',                'KELAB',                             v_t1_id                       FROM DUAL UNION ALL
        SELECT 'Pengakap',                           'BADAN_BERUNIFORM',                  v_t2_id                       FROM DUAL UNION ALL
        SELECT 'Bola Sepak',                         'SUKAN_PERMAINAN',                   v_t3_id                       FROM DUAL
    ) s
    ON (t.GROUP_NAME = s.GROUP_NAME AND t.CATEGORY_CODE = s.CATEGORY_CODE)
    WHEN MATCHED THEN
        UPDATE SET t.ADVISOR_TEACHER_ID = s.ADVISOR_TEACHER_ID,
                   t.UPDATED_AT = SYSTIMESTAMP,
                   t.UPDATED_BY = COALESCE(SYS_CONTEXT('APEX$SESSION', 'APP_USER'), USER)
    WHEN NOT MATCHED THEN
        INSERT (GROUP_NAME, CATEGORY_CODE, ADVISOR_TEACHER_ID, RECORD_STATUS)
        VALUES (s.GROUP_NAME, s.CATEGORY_CODE, s.ADVISOR_TEACHER_ID, 'AKTIF');

    SELECT GROUP_ID INTO v_g_robotik  FROM KOKU_COCURRICULAR_GROUP WHERE GROUP_NAME = 'Kelab Robotik'       AND CATEGORY_CODE = 'KELAB';
    SELECT GROUP_ID INTO v_g_bm       FROM KOKU_COCURRICULAR_GROUP WHERE GROUP_NAME = 'Kelab Bahasa Melayu' AND CATEGORY_CODE = 'KELAB';
    SELECT GROUP_ID INTO v_g_pengakap FROM KOKU_COCURRICULAR_GROUP WHERE GROUP_NAME = 'Pengakap'            AND CATEGORY_CODE = 'BADAN_BERUNIFORM';
    SELECT GROUP_ID INTO v_g_bola     FROM KOKU_COCURRICULAR_GROUP WHERE GROUP_NAME = 'Bola Sepak'          AND CATEGORY_CODE = 'SUKAN_PERMAINAN';

    MERGE /*+ DISABLE_PARALLEL_DML */ INTO KOKU_CLUB c
    USING (SELECT v_g_robotik AS GROUP_ID FROM DUAL UNION ALL SELECT v_g_bm FROM DUAL) s
    ON (c.GROUP_ID = s.GROUP_ID)
    WHEN NOT MATCHED THEN INSERT (GROUP_ID, CATEGORY_CODE) VALUES (s.GROUP_ID, 'KELAB');

    MERGE /*+ DISABLE_PARALLEL_DML */ INTO KOKU_UNIFORMED_BODY u
    USING (SELECT v_g_pengakap AS GROUP_ID FROM DUAL) s
    ON (u.GROUP_ID = s.GROUP_ID)
    WHEN NOT MATCHED THEN INSERT (GROUP_ID, CATEGORY_CODE) VALUES (s.GROUP_ID, 'BADAN_BERUNIFORM');

    MERGE /*+ DISABLE_PARALLEL_DML */ INTO KOKU_SPORTS_TEAM sp
    USING (SELECT v_g_bola AS GROUP_ID FROM DUAL) s
    ON (sp.GROUP_ID = s.GROUP_ID)
    WHEN NOT MATCHED THEN INSERT (GROUP_ID, CATEGORY_CODE) VALUES (s.GROUP_ID, 'SUKAN_PERMAINAN');

    -- 4. Student Memberships
    --    Demonstrates: (a) historical TAMAT + active AKTIF non-overlapping in KELAB
    --                  (b) concurrent active memberships across different categories
    ensure_membership(v_s1_id, v_g_bm,       DATE '2025-01-15', DATE '2025-12-31', 'TAMAT', v_m_s1_bm_old);
    ensure_membership(v_s1_id, v_g_robotik,  DATE '2026-01-15', NULL,              'AKTIF', v_m_s1_rob);
    ensure_membership(v_s1_id, v_g_pengakap, DATE '2026-01-15', NULL,              'AKTIF', v_m_s1_peng);
    ensure_membership(v_s2_id, v_g_robotik,  DATE '2026-01-15', NULL,              'AKTIF', v_m_s2_rob);
    ensure_membership(v_s3_id, v_g_pengakap, DATE '2026-01-15', NULL,              'AKTIF', v_m_s3_peng);
    ensure_membership(v_s4_id, v_g_bola,     DATE '2026-01-15', NULL,              'AKTIF', v_m_s4_bola);

    -- 5. Activities (3) and Schedules (1 recent past + 2 upcoming)
    ensure_activity(v_g_robotik,  'Latihan Asas Robotik', 'AKTIF', v_act_rob);
    ensure_activity(v_g_pengakap, 'Latihan Kawad Kaki',   'AKTIF', v_act_peng);
    ensure_activity(v_g_bola,     'Latihan Bola Sepak',   'AKTIF', v_act_bola);

    ensure_schedule(
        v_act_rob, v_g_robotik,
        TRUNC(SYSDATE) - 1 + (14 / 24),
        TRUNC(SYSDATE) - 1 + (16 / 24),
        'Makmal Komputer 1',
        v_sch_rob_past
    );

    DECLARE
        v_dummy_id NUMBER;
    BEGIN
        ensure_schedule(
            v_act_peng, v_g_pengakap,
            TRUNC(SYSDATE) + 7 + (14.5 / 24),
            TRUNC(SYSDATE) + 7 + (16.5 / 24),
            'Dataran Perhimpunan',
            v_dummy_id
        );
        ensure_schedule(
            v_act_bola, v_g_bola,
            TRUNC(SYSDATE) + 14 + (15 / 24),
            TRUNC(SYSDATE) + 14 + (17 / 24),
            'Padang Sekolah',
            v_dummy_id
        );
    END;

    -- 6. Attendance Records (2 rows on the past Robotik schedule)
    MERGE /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ATTENDANCE_RECORD r
    USING (
        SELECT v_m_s1_rob AS MEMBERSHIP_ID, v_sch_rob_past AS SCHEDULE_ID, v_g_robotik AS GROUP_ID, 'HADIR'    AS ATTENDANCE_STATUS, 'Hadir tepat masa (DEV)' AS REMARKS FROM DUAL UNION ALL
        SELECT v_m_s2_rob,                  v_sch_rob_past,                v_g_robotik,             'BERSEBAB',                      'Urusan keluarga (DEV)'             FROM DUAL
    ) s
    ON (r.MEMBERSHIP_ID = s.MEMBERSHIP_ID AND r.SCHEDULE_ID = s.SCHEDULE_ID)
    WHEN MATCHED THEN
        UPDATE SET r.ATTENDANCE_STATUS = s.ATTENDANCE_STATUS,
                   r.REMARKS = s.REMARKS
    WHEN NOT MATCHED THEN
        INSERT (MEMBERSHIP_ID, SCHEDULE_ID, GROUP_ID, ATTENDANCE_STATUS, REMARKS)
        VALUES (s.MEMBERSHIP_ID, s.SCHEDULE_ID, s.GROUP_ID, s.ATTENDANCE_STATUS, s.REMARKS);

    -- 7. Achievements (1 group-only without MEMBERSHIP_ID + 1 individual)
    MERGE /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ACHIEVEMENT a
    USING (
        SELECT v_g_robotik  AS GROUP_ID, CAST(NULL AS NUMBER) AS MEMBERSHIP_ID, 'Johan Pertandingan Robotik Daerah (DEV)' AS ACHIEVEMENT_TITLE, 'Daerah' AS ACHIEVEMENT_LEVEL, DATE '2026-06-15' AS ACHIEVED_ON, 'Pencapaian kumpulan tanpa keahlian individu.' AS NOTES FROM DUAL UNION ALL
        SELECT v_g_pengakap,             v_m_s1_peng,                           'Anugerah Pengakap Terbaik (DEV)',           'Sekolah',             DATE '2026-07-20',                 'Pencapaian individu murid.'                            FROM DUAL
    ) s
    ON (a.GROUP_ID = s.GROUP_ID AND a.ACHIEVEMENT_TITLE = s.ACHIEVEMENT_TITLE AND a.ACHIEVED_ON = s.ACHIEVED_ON)
    WHEN NOT MATCHED THEN
        INSERT (GROUP_ID, MEMBERSHIP_ID, ACHIEVEMENT_TITLE, ACHIEVEMENT_LEVEL, ACHIEVED_ON, NOTES)
        VALUES (s.GROUP_ID, s.MEMBERSHIP_ID, s.ACHIEVEMENT_TITLE, s.ACHIEVEMENT_LEVEL, s.ACHIEVED_ON, s.NOTES);

    -- 8. KOKU_PAYMENT: Intentionally NOT seeded (open policy decision).

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('02_SEED_DATA.sql selesai (DEV/STAGING sahaja; tiada rekod bayaran dimasukkan).');
END;
/

-- ============================================================================
-- End of 02_SEED_DATA.sql
-- ============================================================================
