-- ============================================================================
-- SMKKJ KOKU — Synthetic Development/Staging Seed Data (02_SEED_DATA.sql)
-- ============================================================================
-- WARNING: DEV / STAGING ONLY — DO NOT RUN IN PRODUCTION!
--          NEVER wire this script into APEX supporting-objects autoInstall.
--
-- Purpose     : Populates realistic, 100%-fictional SMK Kampung Jawa mock
--               data (8 teachers, 24 students, 9 groups, ~55 memberships,
--               9 activities, 14 schedules, ~45 attendance rows, and
--               8 achievements) so dashboards, charts, calendars, and reports
--               display meaningful non-production data.
--
-- NRIC Format : Malaysian MyKad YYMMDD-PB-###G (all synthetic, zero real PII)
--                 YYMMDD = Birth date (Students T1-T5: 13..09; Teachers: 78..94)
--                 PB     = JPN place-of-birth code (10/41-44 Selangor, plus
--                          01, 04, 05, 07, 08, 14 for variety)
--                 G      = Last digit (Odd = Lelaki, Even = Perempuan)
--
-- Idempotent  : Safe to re-run (MERGE / existence checks on natural keys).
-- Payments    : Intentionally inserts NO KOKU_PAYMENT rows (open policy).
-- ============================================================================

-- Autonomous Database HIGH/MEDIUM services enable Parallel DML by default.
-- Disable it so sequential parent/child DML in one transaction avoids ORA-12839.
SET DEFINE OFF;
ALTER SESSION DISABLE PARALLEL DML;

DECLARE
    TYPE t_num_map IS TABLE OF NUMBER INDEX BY VARCHAR2(100);

    v_t     t_num_map;
    v_s     t_num_map;
    v_g     t_num_map;
    v_act   t_num_map;
    v_sch   t_num_map;
    v_m     t_num_map;

    v_month_start DATE := TRUNC(SYSDATE, 'MM');

    FUNCTION get_teacher(p_ic IN VARCHAR2) RETURN NUMBER IS
        v_id NUMBER;
    BEGIN
        SELECT TEACHER_ID INTO v_id FROM KOKU_TEACHER WHERE IC_NUMBER = p_ic;
        RETURN v_id;
    END get_teacher;

    FUNCTION get_student(p_ic IN VARCHAR2) RETURN NUMBER IS
        v_id NUMBER;
    BEGIN
        SELECT STUDENT_ID INTO v_id FROM KOKU_STUDENT WHERE IC_NUMBER = p_ic;
        RETURN v_id;
    END get_student;

    FUNCTION get_group(p_name IN VARCHAR2, p_cat IN VARCHAR2) RETURN NUMBER IS
        v_id NUMBER;
    BEGIN
        SELECT GROUP_ID INTO v_id
          FROM KOKU_COCURRICULAR_GROUP
         WHERE GROUP_NAME = p_name
           AND CATEGORY_CODE = p_cat;
        RETURN v_id;
    END get_group;

    FUNCTION ensure_membership(
        p_student_id IN NUMBER,
        p_group_id   IN NUMBER,
        p_start      IN DATE,
        p_end        IN DATE,
        p_status     IN VARCHAR2
    ) RETURN NUMBER IS
        v_id NUMBER;
    BEGIN
        SELECT MEMBERSHIP_ID INTO v_id
          FROM KOKU_STUDENT_MEMBERSHIP
         WHERE STUDENT_ID = p_student_id
           AND GROUP_ID = p_group_id
           AND MEMBERSHIP_START = p_start;
        RETURN v_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_STUDENT_MEMBERSHIP (
                STUDENT_ID, GROUP_ID, MEMBERSHIP_START, MEMBERSHIP_END, RECORD_STATUS
            ) VALUES (
                p_student_id, p_group_id, p_start, p_end, p_status
            )
            RETURNING MEMBERSHIP_ID INTO v_id;
            RETURN v_id;
    END ensure_membership;

    FUNCTION ensure_activity(
        p_group_id IN NUMBER,
        p_name     IN VARCHAR2,
        p_status   IN VARCHAR2
    ) RETURN NUMBER IS
        v_id NUMBER;
    BEGIN
        SELECT ACTIVITY_ID INTO v_id
          FROM KOKU_ACTIVITY
         WHERE GROUP_ID = p_group_id
           AND ACTIVITY_NAME = p_name;
        RETURN v_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ACTIVITY (
                GROUP_ID, ACTIVITY_NAME, RECORD_STATUS
            ) VALUES (
                p_group_id, p_name, p_status
            )
            RETURNING ACTIVITY_ID INTO v_id;
            RETURN v_id;
    END ensure_activity;

    FUNCTION ensure_schedule(
        p_activity_id IN NUMBER,
        p_group_id    IN NUMBER,
        p_starts_at   IN DATE,
        p_ends_at     IN DATE,
        p_location    IN VARCHAR2
    ) RETURN NUMBER IS
        v_id NUMBER;
    BEGIN
        SELECT SCHEDULE_ID INTO v_id
          FROM KOKU_ACTIVITY_SCHEDULE
         WHERE ACTIVITY_ID = p_activity_id
           AND GROUP_ID = p_group_id
           AND STARTS_AT = p_starts_at;
        RETURN v_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            INSERT /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ACTIVITY_SCHEDULE (
                ACTIVITY_ID, GROUP_ID, STARTS_AT, ENDS_AT, LOCATION
            ) VALUES (
                p_activity_id, p_group_id, p_starts_at, p_ends_at, p_location
            )
            RETURNING SCHEDULE_ID INTO v_id;
            RETURN v_id;
    END ensure_schedule;

    PROCEDURE ensure_attendance(
        p_membership_id IN NUMBER,
        p_schedule_id   IN NUMBER,
        p_group_id      IN NUMBER,
        p_status        IN VARCHAR2,
        p_remarks       IN VARCHAR2
    ) IS
    BEGIN
        MERGE /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ATTENDANCE_RECORD r
        USING (
            SELECT p_membership_id AS MEMBERSHIP_ID,
                   p_schedule_id   AS SCHEDULE_ID,
                   p_group_id      AS GROUP_ID,
                   p_status        AS ATTENDANCE_STATUS,
                   p_remarks       AS REMARKS
              FROM DUAL
        ) s
        ON (r.MEMBERSHIP_ID = s.MEMBERSHIP_ID AND r.SCHEDULE_ID = s.SCHEDULE_ID)
        WHEN MATCHED THEN
            UPDATE SET r.ATTENDANCE_STATUS = s.ATTENDANCE_STATUS,
                       r.REMARKS           = s.REMARKS
        WHEN NOT MATCHED THEN
            INSERT (MEMBERSHIP_ID, SCHEDULE_ID, GROUP_ID, ATTENDANCE_STATUS, REMARKS)
            VALUES (s.MEMBERSHIP_ID, s.SCHEDULE_ID, s.GROUP_ID, s.ATTENDANCE_STATUS, s.REMARKS);
    END ensure_attendance;

    PROCEDURE ensure_achievement(
        p_group_id      IN NUMBER,
        p_membership_id IN NUMBER,
        p_title         IN VARCHAR2,
        p_level         IN VARCHAR2,
        p_achieved_on   IN DATE,
        p_notes         IN VARCHAR2
    ) IS
    BEGIN
        MERGE /*+ DISABLE_PARALLEL_DML */ INTO KOKU_ACHIEVEMENT a
        USING (
            SELECT p_group_id      AS GROUP_ID,
                   p_membership_id AS MEMBERSHIP_ID,
                   p_title         AS ACHIEVEMENT_TITLE,
                   p_level         AS ACHIEVEMENT_LEVEL,
                   p_achieved_on   AS ACHIEVED_ON,
                   p_notes         AS NOTES
              FROM DUAL
        ) s
        ON (a.GROUP_ID = s.GROUP_ID
            AND a.ACHIEVEMENT_TITLE = s.ACHIEVEMENT_TITLE
            AND a.ACHIEVED_ON = s.ACHIEVED_ON)
        WHEN NOT MATCHED THEN
            INSERT (GROUP_ID, MEMBERSHIP_ID, ACHIEVEMENT_TITLE, ACHIEVEMENT_LEVEL, ACHIEVED_ON, NOTES)
            VALUES (s.GROUP_ID, s.MEMBERSHIP_ID, s.ACHIEVEMENT_TITLE, s.ACHIEVEMENT_LEVEL, s.ACHIEVED_ON, s.NOTES);
    END ensure_achievement;

    PROCEDURE ensure_payment(
        p_student_id      IN NUMBER,
        p_payment_type    IN VARCHAR2,
        p_amount          IN NUMBER,
        p_paid_on         IN DATE,
        p_payment_status  IN VARCHAR2,
        p_receipt_ref     IN VARCHAR2
    ) IS
    BEGIN
        MERGE /*+ DISABLE_PARALLEL_DML */ INTO KOKU_PAYMENT p
        USING (
            SELECT p_student_id     AS STUDENT_ID,
                   p_payment_type   AS PAYMENT_TYPE,
                   p_amount         AS AMOUNT,
                   p_paid_on        AS PAID_ON,
                   p_payment_status AS PAYMENT_STATUS,
                   p_receipt_ref    AS RECEIPT_REFERENCE
              FROM DUAL
        ) s
        ON (p.STUDENT_ID = s.STUDENT_ID
            AND p.PAYMENT_TYPE = s.PAYMENT_TYPE
            AND p.RECEIPT_REFERENCE = s.RECEIPT_REFERENCE)
        WHEN NOT MATCHED THEN
            INSERT (STUDENT_ID, PAYMENT_TYPE, AMOUNT, PAID_ON, PAYMENT_STATUS, RECEIPT_REFERENCE)
            VALUES (s.STUDENT_ID, s.PAYMENT_TYPE, s.AMOUNT, s.PAID_ON, s.PAYMENT_STATUS, s.RECEIPT_REFERENCE);
    END ensure_payment;
BEGIN
    -- ------------------------------------------------------------------------
    -- 1. Teachers (8 synthetic Malaysian advisors)
    -- ------------------------------------------------------------------------
    MERGE /*+ DISABLE_PARALLEL_DML */ INTO KOKU_TEACHER t
    USING (
        SELECT '780412-10-5123' AS IC_NUMBER, 'Cikgu Ahmad Fairuz bin Ismail'     AS TEACHER_NAME, 'GURU_ROBOTIK'  AS APEX_USERNAME FROM DUAL UNION ALL
        SELECT '800724-10-5214',              'Cikgu Siti Nurhaliza binti Rahman',                 NULL                             FROM DUAL UNION ALL
        SELECT '820905-08-5341',              'Cikgu Mohd Hafiz bin Zainal',                       'GURU_PENGAKAP'                  FROM DUAL UNION ALL
        SELECT '851120-10-5487',              'Cikgu Bala a/l Krishnan',                           NULL                             FROM DUAL UNION ALL
        SELECT '870615-01-5528',              'Cikgu Noraini binti Hassan',                        NULL                             FROM DUAL UNION ALL
        SELECT '900209-10-5732',              'Cikgu Tan Mei Ling',                                NULL                             FROM DUAL UNION ALL
        SELECT '910318-14-5615',              'Cikgu Lim Wei Ming',                                NULL                             FROM DUAL UNION ALL
        SELECT '940830-05-5846',              'Cikgu Kavitha a/p Subramaniam',                     NULL                             FROM DUAL
    ) s
    ON (t.IC_NUMBER = s.IC_NUMBER)
    WHEN MATCHED THEN
        UPDATE SET t.TEACHER_NAME  = s.TEACHER_NAME,
                   t.APEX_USERNAME = NVL(t.APEX_USERNAME, s.APEX_USERNAME),
                   t.UPDATED_AT    = SYSTIMESTAMP,
                   t.UPDATED_BY    = COALESCE(SYS_CONTEXT('APEX$SESSION', 'APP_USER'), USER)
    WHEN NOT MATCHED THEN
        INSERT (IC_NUMBER, TEACHER_NAME, APEX_USERNAME, RECORD_STATUS)
        VALUES (s.IC_NUMBER, s.TEACHER_NAME, s.APEX_USERNAME, 'AKTIF');

    v_t('T1') := get_teacher('780412-10-5123');
    v_t('T2') := get_teacher('800724-10-5214');
    v_t('T3') := get_teacher('820905-08-5341');
    v_t('T4') := get_teacher('851120-10-5487');
    v_t('T5') := get_teacher('870615-01-5528');
    v_t('T6') := get_teacher('900209-10-5732');
    v_t('T7') := get_teacher('910318-14-5615');
    v_t('T8') := get_teacher('940830-05-5846');

    -- ------------------------------------------------------------------------
    -- 2. Students (24 synthetic Malaysian students across Tingkatan 1-5)
    -- ------------------------------------------------------------------------
    MERGE /*+ DISABLE_PARALLEL_DML */ INTO KOKU_STUDENT t
    USING (
        -- Tingkatan 5 (born 2009)
        SELECT '090214-10-0311' AS IC_NUMBER, 'Muhammad Aiman Hakim bin Razak'    AS STUDENT_NAME, '5 Arif'      AS CLASS_NAME FROM DUAL UNION ALL
        SELECT '090522-10-0428',              'Nurul Izzah binti Kamarudin',                       '5 Arif'                    FROM DUAL UNION ALL
        SELECT '090819-14-0513',              'Tan Wei Jie',                                       '5 Cemerlang'               FROM DUAL UNION ALL
        SELECT '091103-10-0642',              'Priya Devi a/p Rajendran',                          '5 Cemerlang'               FROM DUAL UNION ALL
        SELECT '090407-08-0719',              'Amirul Syafiq bin Azman',                           '5 Bestari'                 FROM DUAL UNION ALL
        -- Tingkatan 4 (born 2010)
        SELECT '100118-10-0215',              'Ahmad Danial bin Roslan',                           '4 Arif'                    FROM DUAL UNION ALL
        SELECT '100325-43-0324',              'Siti Aisyah binti Mohd Noor',                       '4 Arif'                    FROM DUAL UNION ALL
        SELECT '100612-10-0437',              'Chong Jun Hao',                                     '4 Bestari'                 FROM DUAL UNION ALL
        SELECT '100908-01-0562',              'Nur Damia Qistina binti Firdaus',                   '4 Bestari'                 FROM DUAL UNION ALL
        SELECT '101115-10-0681',              'Harish a/l Murugan',                                '4 Cemerlang'               FROM DUAL UNION ALL
        -- Tingkatan 3 (born 2011)
        SELECT '110228-10-0193',              'Muhammad Irfan bin Zulkifli',                       '3 Arif'                    FROM DUAL UNION ALL
        SELECT '110514-41-0286',              'Nur Alya Batrisyia binti Shamsul',                  '3 Arif'                    FROM DUAL UNION ALL
        SELECT '110721-14-0392',              'Lee Xin Yi',                                        '3 Bestari'                 FROM DUAL UNION ALL
        SELECT '111004-04-0475',              'Syazwan Haikal bin Nazri',                          '3 Bestari'                 FROM DUAL UNION ALL
        SELECT '111219-10-0584',              'Ananya a/p Selvam',                                 '3 Cemerlang'               FROM DUAL UNION ALL
        -- Tingkatan 2 (born 2012)
        SELECT '120310-10-0147',              'Muhammad Faris bin Halim',                          '2 Arif'                    FROM DUAL UNION ALL
        SELECT '120605-42-0250',              'Nurul Hana binti Yusof',                            '2 Arif'                    FROM DUAL UNION ALL
        SELECT '120829-07-0369',              'Wong Kai Xuan',                                     '2 Bestari'                 FROM DUAL UNION ALL
        SELECT '121111-10-0478',              'Puteri Balqis binti Azhar',                         '2 Cemerlang'               FROM DUAL UNION ALL
        SELECT '120423-10-0512',              'Sharmila a/p Ganesan',                              '2 Cemerlang'               FROM DUAL UNION ALL
        -- Tingkatan 1 (born 2013)
        SELECT '130127-10-0111',              'Muhammad Rayyan bin Hisham',                        '1 Arif'                    FROM DUAL UNION ALL
        SELECT '130509-44-0226',              'Nur Sofia Humaira binti Karim',                     '1 Arif'                    FROM DUAL UNION ALL
        SELECT '130816-10-0335',              'Kevin Teoh Jia Wei',                                '1 Bestari'                 FROM DUAL UNION ALL
        SELECT '131022-05-0444',              'Aina Sofea binti Ridzuan',                          '1 Bestari'                 FROM DUAL
    ) s
    ON (t.IC_NUMBER = s.IC_NUMBER)
    WHEN MATCHED THEN
        UPDATE SET t.STUDENT_NAME = s.STUDENT_NAME,
                   t.CLASS_NAME   = s.CLASS_NAME,
                   t.UPDATED_AT   = SYSTIMESTAMP,
                   t.UPDATED_BY   = COALESCE(SYS_CONTEXT('APEX$SESSION', 'APP_USER'), USER)
    WHEN NOT MATCHED THEN
        INSERT (IC_NUMBER, STUDENT_NAME, CLASS_NAME, RECORD_STATUS)
        VALUES (s.IC_NUMBER, s.STUDENT_NAME, s.CLASS_NAME, 'AKTIF');

    v_s('S01') := get_student('090214-10-0311');
    v_s('S02') := get_student('090522-10-0428');
    v_s('S03') := get_student('090819-14-0513');
    v_s('S04') := get_student('091103-10-0642');
    v_s('S05') := get_student('090407-08-0719');
    v_s('S06') := get_student('100118-10-0215');
    v_s('S07') := get_student('100325-43-0324');
    v_s('S08') := get_student('100612-10-0437');
    v_s('S09') := get_student('100908-01-0562');
    v_s('S10') := get_student('101115-10-0681');
    v_s('S11') := get_student('110228-10-0193');
    v_s('S12') := get_student('110514-41-0286');
    v_s('S13') := get_student('110721-14-0392');
    v_s('S14') := get_student('111004-04-0475');
    v_s('S15') := get_student('111219-10-0584');
    v_s('S16') := get_student('120310-10-0147');
    v_s('S17') := get_student('120605-42-0250');
    v_s('S18') := get_student('120829-07-0369');
    v_s('S19') := get_student('121111-10-0478');
    v_s('S20') := get_student('120423-10-0512');
    v_s('S21') := get_student('130127-10-0111');
    v_s('S22') := get_student('130509-44-0226');
    v_s('S23') := get_student('130816-10-0335');
    v_s('S24') := get_student('131022-05-0444');

    -- ------------------------------------------------------------------------
    -- 3. Co-Curricular Groups (9 groups: 3 per category) + subtype rows
    -- ------------------------------------------------------------------------
    MERGE /*+ DISABLE_PARALLEL_DML */ INTO KOKU_COCURRICULAR_GROUP t
    USING (
        SELECT 'Kelab Robotik'                    AS GROUP_NAME, 'KELAB'            AS CATEGORY_CODE, v_t('T1') AS ADVISOR_TEACHER_ID FROM DUAL UNION ALL
        SELECT 'Kelab Bahasa Melayu',                            'KELAB',                             v_t('T2')                       FROM DUAL UNION ALL
        SELECT 'Persatuan Sains dan Matematik',                  'KELAB',                             v_t('T6')                       FROM DUAL UNION ALL
        SELECT 'Pengakap',                                       'BADAN_BERUNIFORM',                  v_t('T3')                       FROM DUAL UNION ALL
        SELECT 'Kadet Remaja Sekolah (KRS)',                     'BADAN_BERUNIFORM',                  v_t('T5')                       FROM DUAL UNION ALL
        SELECT 'Bulan Sabit Merah Malaysia (BSMM)',              'BADAN_BERUNIFORM',                  v_t('T8')                       FROM DUAL UNION ALL
        SELECT 'Bola Sepak',                                     'SUKAN_PERMAINAN',                   v_t('T4')                       FROM DUAL UNION ALL
        SELECT 'Badminton',                                      'SUKAN_PERMAINAN',                   v_t('T7')                       FROM DUAL UNION ALL
        SELECT 'Bola Jaring',                                    'SUKAN_PERMAINAN',                   v_t('T2')                       FROM DUAL
    ) s
    ON (t.GROUP_NAME = s.GROUP_NAME AND t.CATEGORY_CODE = s.CATEGORY_CODE)
    WHEN MATCHED THEN
        UPDATE SET t.ADVISOR_TEACHER_ID = s.ADVISOR_TEACHER_ID,
                   t.UPDATED_AT         = SYSTIMESTAMP,
                   t.UPDATED_BY         = COALESCE(SYS_CONTEXT('APEX$SESSION', 'APP_USER'), USER)
    WHEN NOT MATCHED THEN
        INSERT (GROUP_NAME, CATEGORY_CODE, ADVISOR_TEACHER_ID, RECORD_STATUS)
        VALUES (s.GROUP_NAME, s.CATEGORY_CODE, s.ADVISOR_TEACHER_ID, 'AKTIF');

    v_g('ROB')  := get_group('Kelab Robotik', 'KELAB');
    v_g('BM')   := get_group('Kelab Bahasa Melayu', 'KELAB');
    v_g('SM')   := get_group('Persatuan Sains dan Matematik', 'KELAB');
    v_g('PENG') := get_group('Pengakap', 'BADAN_BERUNIFORM');
    v_g('KRS')  := get_group('Kadet Remaja Sekolah (KRS)', 'BADAN_BERUNIFORM');
    v_g('BSMM') := get_group('Bulan Sabit Merah Malaysia (BSMM)', 'BADAN_BERUNIFORM');
    v_g('BOLA') := get_group('Bola Sepak', 'SUKAN_PERMAINAN');
    v_g('BADM') := get_group('Badminton', 'SUKAN_PERMAINAN');
    v_g('BJAR') := get_group('Bola Jaring', 'SUKAN_PERMAINAN');

    MERGE /*+ DISABLE_PARALLEL_DML */ INTO KOKU_CLUB c
    USING (
        SELECT v_g('ROB') AS GROUP_ID FROM DUAL UNION ALL
        SELECT v_g('BM')  FROM DUAL UNION ALL
        SELECT v_g('SM')  FROM DUAL
    ) s
    ON (c.GROUP_ID = s.GROUP_ID)
    WHEN NOT MATCHED THEN INSERT (GROUP_ID, CATEGORY_CODE) VALUES (s.GROUP_ID, 'KELAB');

    MERGE /*+ DISABLE_PARALLEL_DML */ INTO KOKU_UNIFORMED_BODY u
    USING (
        SELECT v_g('PENG') AS GROUP_ID FROM DUAL UNION ALL
        SELECT v_g('KRS')  FROM DUAL UNION ALL
        SELECT v_g('BSMM') FROM DUAL
    ) s
    ON (u.GROUP_ID = s.GROUP_ID)
    WHEN NOT MATCHED THEN INSERT (GROUP_ID, CATEGORY_CODE) VALUES (s.GROUP_ID, 'BADAN_BERUNIFORM');

    MERGE /*+ DISABLE_PARALLEL_DML */ INTO KOKU_SPORTS_TEAM sp
    USING (
        SELECT v_g('BOLA') AS GROUP_ID FROM DUAL UNION ALL
        SELECT v_g('BADM') FROM DUAL UNION ALL
        SELECT v_g('BJAR') FROM DUAL
    ) s
    ON (sp.GROUP_ID = s.GROUP_ID)
    WHEN NOT MATCHED THEN INSERT (GROUP_ID, CATEGORY_CODE) VALUES (s.GROUP_ID, 'SUKAN_PERMAINAN');

    -- ------------------------------------------------------------------------
    -- 4. Student Memberships (~55 rows: 4 historical TAMAT 2025 + active 2026)
    --    Strictly non-overlapping within each category.
    -- ------------------------------------------------------------------------
    -- Historical 2025 memberships (category transfers in 2026)
    v_m('H1') := ensure_membership(v_s('S01'), v_g('BM'),   DATE '2025-01-15', DATE '2025-12-31', 'TAMAT');
    v_m('H2') := ensure_membership(v_s('S06'), v_g('SM'),   DATE '2025-01-15', DATE '2025-12-31', 'TAMAT');
    v_m('H3') := ensure_membership(v_s('S11'), v_g('KRS'),  DATE '2025-01-15', DATE '2025-12-31', 'TAMAT');
    v_m('H4') := ensure_membership(v_s('S07'), v_g('BADM'), DATE '2025-01-15', DATE '2025-12-31', 'TAMAT');

    -- Active KELAB (20 students)
    v_m('S01_ROB') := ensure_membership(v_s('S01'), v_g('ROB'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S03_ROB') := ensure_membership(v_s('S03'), v_g('ROB'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S06_ROB') := ensure_membership(v_s('S06'), v_g('ROB'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S08_ROB') := ensure_membership(v_s('S08'), v_g('ROB'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S11_ROB') := ensure_membership(v_s('S11'), v_g('ROB'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S16_ROB') := ensure_membership(v_s('S16'), v_g('ROB'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S21_ROB') := ensure_membership(v_s('S21'), v_g('ROB'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S23_ROB') := ensure_membership(v_s('S23'), v_g('ROB'), DATE '2026-01-15', NULL, 'AKTIF');

    v_m('S02_BM')  := ensure_membership(v_s('S02'), v_g('BM'),  DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S07_BM')  := ensure_membership(v_s('S07'), v_g('BM'),  DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S12_BM')  := ensure_membership(v_s('S12'), v_g('BM'),  DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S17_BM')  := ensure_membership(v_s('S17'), v_g('BM'),  DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S19_BM')  := ensure_membership(v_s('S19'), v_g('BM'),  DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S22_BM')  := ensure_membership(v_s('S22'), v_g('BM'),  DATE '2026-01-15', NULL, 'AKTIF');

    v_m('S04_SM')  := ensure_membership(v_s('S04'), v_g('SM'),  DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S09_SM')  := ensure_membership(v_s('S09'), v_g('SM'),  DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S10_SM')  := ensure_membership(v_s('S10'), v_g('SM'),  DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S13_SM')  := ensure_membership(v_s('S13'), v_g('SM'),  DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S15_SM')  := ensure_membership(v_s('S15'), v_g('SM'),  DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S20_SM')  := ensure_membership(v_s('S20'), v_g('SM'),  DATE '2026-01-15', NULL, 'AKTIF');

    -- Active BADAN_BERUNIFORM (19 students)
    v_m('S01_PENG') := ensure_membership(v_s('S01'), v_g('PENG'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S05_PENG') := ensure_membership(v_s('S05'), v_g('PENG'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S08_PENG') := ensure_membership(v_s('S08'), v_g('PENG'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S11_PENG') := ensure_membership(v_s('S11'), v_g('PENG'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S14_PENG') := ensure_membership(v_s('S14'), v_g('PENG'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S18_PENG') := ensure_membership(v_s('S18'), v_g('PENG'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S21_PENG') := ensure_membership(v_s('S21'), v_g('PENG'), DATE '2026-01-15', NULL, 'AKTIF');

    v_m('S02_KRS')  := ensure_membership(v_s('S02'), v_g('KRS'),  DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S06_KRS')  := ensure_membership(v_s('S06'), v_g('KRS'),  DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S10_KRS')  := ensure_membership(v_s('S10'), v_g('KRS'),  DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S16_KRS')  := ensure_membership(v_s('S16'), v_g('KRS'),  DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S19_KRS')  := ensure_membership(v_s('S19'), v_g('KRS'),  DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S24_KRS')  := ensure_membership(v_s('S24'), v_g('KRS'),  DATE '2026-01-15', NULL, 'AKTIF');

    v_m('S03_BSMM') := ensure_membership(v_s('S03'), v_g('BSMM'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S04_BSMM') := ensure_membership(v_s('S04'), v_g('BSMM'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S09_BSMM') := ensure_membership(v_s('S09'), v_g('BSMM'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S12_BSMM') := ensure_membership(v_s('S12'), v_g('BSMM'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S15_BSMM') := ensure_membership(v_s('S15'), v_g('BSMM'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S22_BSMM') := ensure_membership(v_s('S22'), v_g('BSMM'), DATE '2026-01-15', NULL, 'AKTIF');

    -- Active SUKAN_PERMAINAN (16 students)
    v_m('S01_BOLA') := ensure_membership(v_s('S01'), v_g('BOLA'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S05_BOLA') := ensure_membership(v_s('S05'), v_g('BOLA'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S06_BOLA') := ensure_membership(v_s('S06'), v_g('BOLA'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S14_BOLA') := ensure_membership(v_s('S14'), v_g('BOLA'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S16_BOLA') := ensure_membership(v_s('S16'), v_g('BOLA'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S21_BOLA') := ensure_membership(v_s('S21'), v_g('BOLA'), DATE '2026-01-15', NULL, 'AKTIF');

    v_m('S03_BADM') := ensure_membership(v_s('S03'), v_g('BADM'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S08_BADM') := ensure_membership(v_s('S08'), v_g('BADM'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S10_BADM') := ensure_membership(v_s('S10'), v_g('BADM'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S18_BADM') := ensure_membership(v_s('S18'), v_g('BADM'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S23_BADM') := ensure_membership(v_s('S23'), v_g('BADM'), DATE '2026-01-15', NULL, 'AKTIF');

    v_m('S02_BJAR') := ensure_membership(v_s('S02'), v_g('BJAR'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S07_BJAR') := ensure_membership(v_s('S07'), v_g('BJAR'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S13_BJAR') := ensure_membership(v_s('S13'), v_g('BJAR'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S17_BJAR') := ensure_membership(v_s('S17'), v_g('BJAR'), DATE '2026-01-15', NULL, 'AKTIF');
    v_m('S24_BJAR') := ensure_membership(v_s('S24'), v_g('BJAR'), DATE '2026-01-15', NULL, 'AKTIF');

    -- ------------------------------------------------------------------------
    -- 5. Activities (9) and Schedules (8 current-month past + 6 upcoming)
    -- ------------------------------------------------------------------------
    v_act('ROB')  := ensure_activity(v_g('ROB'),  'Latihan Pengaturcaraan Robotik', 'AKTIF');
    v_act('BM')   := ensure_activity(v_g('BM'),   'Bengkel Debat Bahasa Melayu',    'AKTIF');
    v_act('SM')   := ensure_activity(v_g('SM'),   'Eksperimen Sains STEM',          'AKTIF');
    v_act('PENG') := ensure_activity(v_g('PENG'), 'Latihan Kawad dan Ikatan',       'AKTIF');
    v_act('KRS')  := ensure_activity(v_g('KRS'),  'Latihan Kawad Kaki KRS',         'AKTIF');
    v_act('BSMM') := ensure_activity(v_g('BSMM'), 'Latihan Pertolongan Cemas',      'AKTIF');
    v_act('BOLA') := ensure_activity(v_g('BOLA'), 'Latihan Taktikal Bola Sepak',    'AKTIF');
    v_act('BADM') := ensure_activity(v_g('BADM'), 'Sesi Latihan Gelanggang',        'AKTIF');
    v_act('BJAR') := ensure_activity(v_g('BJAR'), 'Latihan Hantaran Bola Jaring',   'AKTIF');

    -- Past schedules inside the current month so KPI/charts stay populated
    v_sch('ROB_P')  := ensure_schedule(v_act('ROB'),  v_g('ROB'),  GREATEST(v_month_start, TRUNC(SYSDATE) - 10) + 14/24, GREATEST(v_month_start, TRUNC(SYSDATE) - 10) + 16/24, 'Makmal Komputer 1');
    v_sch('BM_P')   := ensure_schedule(v_act('BM'),   v_g('BM'),   GREATEST(v_month_start, TRUNC(SYSDATE) - 9)  + 14/24, GREATEST(v_month_start, TRUNC(SYSDATE) - 9)  + 16/24, 'Dewan Kuliah');
    v_sch('SM_P')   := ensure_schedule(v_act('SM'),   v_g('SM'),   GREATEST(v_month_start, TRUNC(SYSDATE) - 8)  + 14/24, GREATEST(v_month_start, TRUNC(SYSDATE) - 8)  + 16/24, 'Makmal Sains 2');
    v_sch('PENG_P') := ensure_schedule(v_act('PENG'), v_g('PENG'), GREATEST(v_month_start, TRUNC(SYSDATE) - 7)  + 14.5/24, GREATEST(v_month_start, TRUNC(SYSDATE) - 7)  + 16.5/24, 'Dataran Perhimpunan');
    v_sch('KRS_P')  := ensure_schedule(v_act('KRS'),  v_g('KRS'),  GREATEST(v_month_start, TRUNC(SYSDATE) - 6)  + 14.5/24, GREATEST(v_month_start, TRUNC(SYSDATE) - 6)  + 16.5/24, 'Padang Kawad');
    v_sch('BSMM_P') := ensure_schedule(v_act('BSMM'), v_g('BSMM'), GREATEST(v_month_start, TRUNC(SYSDATE) - 5)  + 14/24, GREATEST(v_month_start, TRUNC(SYSDATE) - 5)  + 16/24, 'Bilik Kesihatan');
    v_sch('BOLA_P') := ensure_schedule(v_act('BOLA'), v_g('BOLA'), GREATEST(v_month_start, TRUNC(SYSDATE) - 4)  + 15/24, GREATEST(v_month_start, TRUNC(SYSDATE) - 4)  + 17/24, 'Padang Sekolah');
    v_sch('BADM_P') := ensure_schedule(v_act('BADM'), v_g('BADM'), GREATEST(v_month_start, TRUNC(SYSDATE) - 3)  + 15/24, GREATEST(v_month_start, TRUNC(SYSDATE) - 3)  + 17/24, 'Gelanggang Badminton');

    -- Upcoming schedules (next 3 weeks)
    v_sch('ROB_U')  := ensure_schedule(v_act('ROB'),  v_g('ROB'),  TRUNC(SYSDATE) + 3  + 14/24,   TRUNC(SYSDATE) + 3  + 16/24,   'Makmal Komputer 1');
    v_sch('PENG_U') := ensure_schedule(v_act('PENG'), v_g('PENG'), TRUNC(SYSDATE) + 7  + 14.5/24, TRUNC(SYSDATE) + 7  + 16.5/24, 'Dataran Perhimpunan');
    v_sch('BOLA_U') := ensure_schedule(v_act('BOLA'), v_g('BOLA'), TRUNC(SYSDATE) + 10 + 15/24,   TRUNC(SYSDATE) + 10 + 17/24,   'Padang Sekolah');
    v_sch('BSMM_U') := ensure_schedule(v_act('BSMM'), v_g('BSMM'), TRUNC(SYSDATE) + 14 + 14/24,   TRUNC(SYSDATE) + 14 + 16/24,   'Bilik Kesihatan');
    v_sch('BADM_U') := ensure_schedule(v_act('BADM'), v_g('BADM'), TRUNC(SYSDATE) + 17 + 15/24,   TRUNC(SYSDATE) + 17 + 17/24,   'Gelanggang Badminton');
    v_sch('BJAR_U') := ensure_schedule(v_act('BJAR'), v_g('BJAR'), TRUNC(SYSDATE) + 21 + 15/24,   TRUNC(SYSDATE) + 21 + 17/24,   'Gelanggang Bola Jaring');

    -- ------------------------------------------------------------------------
    -- 6. Attendance Records (45 rows across HADIR / TIDAK_HADIR / BERSEBAB)
    -- ------------------------------------------------------------------------
    -- Kelab Robotik (8)
    ensure_attendance(v_m('S01_ROB'), v_sch('ROB_P'), v_g('ROB'), 'HADIR',       'Hadir tepat masa');
    ensure_attendance(v_m('S03_ROB'), v_sch('ROB_P'), v_g('ROB'), 'HADIR',       'Aktif dalam kumpulan');
    ensure_attendance(v_m('S06_ROB'), v_sch('ROB_P'), v_g('ROB'), 'HADIR',       NULL);
    ensure_attendance(v_m('S08_ROB'), v_sch('ROB_P'), v_g('ROB'), 'BERSEBAB',    'Temujanji klinik');
    ensure_attendance(v_m('S11_ROB'), v_sch('ROB_P'), v_g('ROB'), 'HADIR',       NULL);
    ensure_attendance(v_m('S16_ROB'), v_sch('ROB_P'), v_g('ROB'), 'HADIR',       NULL);
    ensure_attendance(v_m('S21_ROB'), v_sch('ROB_P'), v_g('ROB'), 'TIDAK_HADIR', 'Tiada makluman');
    ensure_attendance(v_m('S23_ROB'), v_sch('ROB_P'), v_g('ROB'), 'HADIR',       NULL);

    -- Kelab Bahasa Melayu (6)
    ensure_attendance(v_m('S02_BM'), v_sch('BM_P'), v_g('BM'), 'HADIR',    'Pembentangan cemerlang');
    ensure_attendance(v_m('S07_BM'), v_sch('BM_P'), v_g('BM'), 'HADIR',    NULL);
    ensure_attendance(v_m('S12_BM'), v_sch('BM_P'), v_g('BM'), 'BERSEBAB', 'Urusan keluarga');
    ensure_attendance(v_m('S17_BM'), v_sch('BM_P'), v_g('BM'), 'HADIR',    NULL);
    ensure_attendance(v_m('S19_BM'), v_sch('BM_P'), v_g('BM'), 'HADIR',    NULL);
    ensure_attendance(v_m('S22_BM'), v_sch('BM_P'), v_g('BM'), 'HADIR',    NULL);

    -- Persatuan Sains dan Matematik (6)
    ensure_attendance(v_m('S04_SM'), v_sch('SM_P'), v_g('SM'), 'HADIR',       NULL);
    ensure_attendance(v_m('S09_SM'), v_sch('SM_P'), v_g('SM'), 'HADIR',       NULL);
    ensure_attendance(v_m('S10_SM'), v_sch('SM_P'), v_g('SM'), 'TIDAK_HADIR', 'Tidak hadir tanpa sebab');
    ensure_attendance(v_m('S13_SM'), v_sch('SM_P'), v_g('SM'), 'HADIR',       NULL);
    ensure_attendance(v_m('S15_SM'), v_sch('SM_P'), v_g('SM'), 'HADIR',       NULL);
    ensure_attendance(v_m('S20_SM'), v_sch('SM_P'), v_g('SM'), 'BERSEBAB',    'Wakil sekolah');

    -- Pengakap (7)
    ensure_attendance(v_m('S01_PENG'), v_sch('PENG_P'), v_g('PENG'), 'HADIR',    NULL);
    ensure_attendance(v_m('S05_PENG'), v_sch('PENG_P'), v_g('PENG'), 'HADIR',    NULL);
    ensure_attendance(v_m('S08_PENG'), v_sch('PENG_P'), v_g('PENG'), 'HADIR',    NULL);
    ensure_attendance(v_m('S11_PENG'), v_sch('PENG_P'), v_g('PENG'), 'BERSEBAB', 'Sakit demam');
    ensure_attendance(v_m('S14_PENG'), v_sch('PENG_P'), v_g('PENG'), 'HADIR',    NULL);
    ensure_attendance(v_m('S18_PENG'), v_sch('PENG_P'), v_g('PENG'), 'HADIR',    NULL);
    ensure_attendance(v_m('S21_PENG'), v_sch('PENG_P'), v_g('PENG'), 'HADIR',    NULL);

    -- KRS (6)
    ensure_attendance(v_m('S02_KRS'), v_sch('KRS_P'), v_g('KRS'), 'HADIR',       NULL);
    ensure_attendance(v_m('S06_KRS'), v_sch('KRS_P'), v_g('KRS'), 'HADIR',       NULL);
    ensure_attendance(v_m('S10_KRS'), v_sch('KRS_P'), v_g('KRS'), 'HADIR',       NULL);
    ensure_attendance(v_m('S16_KRS'), v_sch('KRS_P'), v_g('KRS'), 'TIDAK_HADIR', 'Tiada surat tunjuk sebab');
    ensure_attendance(v_m('S19_KRS'), v_sch('KRS_P'), v_g('KRS'), 'HADIR',       NULL);
    ensure_attendance(v_m('S24_KRS'), v_sch('KRS_P'), v_g('KRS'), 'HADIR',       NULL);

    -- BSMM (6)
    ensure_attendance(v_m('S03_BSMM'), v_sch('BSMM_P'), v_g('BSMM'), 'HADIR',    NULL);
    ensure_attendance(v_m('S04_BSMM'), v_sch('BSMM_P'), v_g('BSMM'), 'HADIR',    NULL);
    ensure_attendance(v_m('S09_BSMM'), v_sch('BSMM_P'), v_g('BSMM'), 'HADIR',    NULL);
    ensure_attendance(v_m('S12_BSMM'), v_sch('BSMM_P'), v_g('BSMM'), 'BERSEBAB', 'Urusan rasmi');
    ensure_attendance(v_m('S15_BSMM'), v_sch('BSMM_P'), v_g('BSMM'), 'HADIR',    NULL);
    ensure_attendance(v_m('S22_BSMM'), v_sch('BSMM_P'), v_g('BSMM'), 'HADIR',    NULL);

    -- Bola Sepak (6)
    ensure_attendance(v_m('S01_BOLA'), v_sch('BOLA_P'), v_g('BOLA'), 'HADIR',       'Kapten pasukan');
    ensure_attendance(v_m('S05_BOLA'), v_sch('BOLA_P'), v_g('BOLA'), 'HADIR',       NULL);
    ensure_attendance(v_m('S06_BOLA'), v_sch('BOLA_P'), v_g('BOLA'), 'BERSEBAB',    'Kecederaan ringan');
    ensure_attendance(v_m('S14_BOLA'), v_sch('BOLA_P'), v_g('BOLA'), 'HADIR',       NULL);
    ensure_attendance(v_m('S16_BOLA'), v_sch('BOLA_P'), v_g('BOLA'), 'HADIR',       NULL);
    ensure_attendance(v_m('S21_BOLA'), v_sch('BOLA_P'), v_g('BOLA'), 'TIDAK_HADIR', 'Tiada makluman');

    -- ------------------------------------------------------------------------
    -- 7. Achievements (3 group-only + 5 individual)
    -- ------------------------------------------------------------------------
    ensure_achievement(v_g('ROB'),  NULL,            'Johan Pertandingan Robotik MSSD Klang',      'Daerah',     DATE '2026-06-15', 'Pencapaian berpasukan tanpa keahlian individu.');
    ensure_achievement(v_g('PENG'), NULL,            'Kumpulan Pengakap Contoh Daerah Klang',      'Daerah',     DATE '2026-07-10', 'Anugerah kumpulan cemerlang.');
    ensure_achievement(v_g('BOLA'), NULL,            'Naib Johan Liga Bola Sepak Remaja Selangor', 'Negeri',     DATE '2026-08-22', 'Pencapaian pasukan sekolah.');
    ensure_achievement(v_g('ROB'),  v_m('S03_ROB'),  'Pingat Emas Inovasi STEM Kebangsaan',        'Kebangsaan', DATE '2026-09-05', 'Kategori pengaturcaraan mikropengawal.');
    ensure_achievement(v_g('BM'),   v_m('S02_BM'),   'Pendebat Terbaik Bahasa Melayu',             'Negeri',     DATE '2026-05-18', 'Peringkat negeri Selangor.');
    ensure_achievement(v_g('BSMM'), v_m('S04_BSMM'), 'Anugerah Sukarelawan Muda BSMM',             'Sekolah',    DATE '2026-04-28', 'Komitmen tinggi sepanjang semester.');
    ensure_achievement(v_g('BADM'), v_m('S08_BADM'), 'Tempat Ketiga Perseorangan Lelaki B-18',     'Daerah',     DATE '2026-07-30', 'Kejohanan Badminton MSSD Klang.');
    ensure_achievement(v_g('BJAR'), v_m('S07_BJAR'), 'Penjaring Terbanyak Bola Jaring Sekolah',    'Sekolah',    DATE '2026-08-14', 'Kejohanan Antara Rumah Sukan.');

    -- ------------------------------------------------------------------------
    -- 8. Synthetic RM10 Registration Fee Records (DEV/STAGING ONLY)
    --    16 DISAHKAN + 4 DIREKOD + 1 historical DIBATALKAN; 4 unpaid (S21-S24)
    -- ------------------------------------------------------------------------
    ensure_payment(v_s('S01'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-12', 'DIBATALKAN', 'RESIT-2026-BATAL-01');
    ensure_payment(v_s('S01'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-14', 'DISAHKAN',   'RESIT-2026-0001');
    ensure_payment(v_s('S02'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-14', 'DISAHKAN',   'RESIT-2026-0002');
    ensure_payment(v_s('S03'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-15', 'DISAHKAN',   'RESIT-2026-0003');
    ensure_payment(v_s('S04'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-15', 'DISAHKAN',   'RESIT-2026-0004');
    ensure_payment(v_s('S05'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-16', 'DISAHKAN',   'RESIT-2026-0005');
    ensure_payment(v_s('S06'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-16', 'DISAHKAN',   'RESIT-2026-0006');
    ensure_payment(v_s('S07'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-17', 'DISAHKAN',   'RESIT-2026-0007');
    ensure_payment(v_s('S08'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-18', 'DISAHKAN',   'RESIT-2026-0008');
    ensure_payment(v_s('S09'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-19', 'DISAHKAN',   'RESIT-2026-0009');
    ensure_payment(v_s('S10'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-19', 'DISAHKAN',   'RESIT-2026-0010');
    ensure_payment(v_s('S11'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-20', 'DISAHKAN',   'RESIT-2026-0011');
    ensure_payment(v_s('S12'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-20', 'DISAHKAN',   'RESIT-2026-0012');
    ensure_payment(v_s('S13'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-21', 'DISAHKAN',   'RESIT-2026-0013');
    ensure_payment(v_s('S14'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-21', 'DISAHKAN',   'RESIT-2026-0014');
    ensure_payment(v_s('S15'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-22', 'DISAHKAN',   'RESIT-2026-0015');
    ensure_payment(v_s('S16'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-22', 'DISAHKAN',   'RESIT-2026-0016');
    ensure_payment(v_s('S17'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-25', 'DIREKOD',    'RESIT-2026-0017');
    ensure_payment(v_s('S18'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-25', 'DIREKOD',    'RESIT-2026-0018');
    ensure_payment(v_s('S19'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-26', 'DIREKOD',    'RESIT-2026-0019');
    ensure_payment(v_s('S20'), 'YURAN_PENDAFTARAN', 10.00, DATE '2026-01-26', 'DIREKOD',    'RESIT-2026-0020');

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('02_SEED_DATA.sql selesai (8 guru, 24 murid, 9 kumpulan, 59 keahlian, 9 aktiviti, 14 jadual, 45 kehadiran, 8 pencapaian, 21 bayaran).');
END;
/

-- ============================================================================
-- End of 02_SEED_DATA.sql
-- ============================================================================
