-- =====================================================
-- Healthcare Data Analysis Project
-- Author: Farah
-- Purpose: Analyze patient data for chronic disease prevalence, quality metrics, and patient summaries
-- Language: SQL (SQLite)
-- =====================================================

-- =====================================================
-- 1️⃣ Setup & Exploration
-- Description: Inspect tables, columns, and data samples
-- =====================================================

-- List all user tables
SELECT name 
FROM pragma_table_list 
WHERE type='table' AND name NOT LIKE 'sqlite_%';

-- Inspect table structure
PRAGMA table_info(conditions);
PRAGMA table_info(encounters);
PRAGMA table_info(medications);

-- Preview sample data
SELECT * FROM encounters LIMIT 5;
SELECT DISTINCT DESCRIPTION FROM conditions LIMIT 10;

-- Check top 10 conditions by patient count
SELECT DESCRIPTION, COUNT(*) AS patient_count
FROM conditions
GROUP BY DESCRIPTION
ORDER BY patient_count DESC
LIMIT 10;

-- =====================================================
-- 2️⃣ Data Quality Checks
-- Description: Check missing values, date ranges, uniqueness, and consistency
-- =====================================================

-- Missing values in key columns
SELECT 'encounters' AS table_name,
       SUM(CASE WHEN PATIENT IS NULL THEN 1 ELSE 0 END) AS missing_patient,
       SUM(CASE WHEN START IS NULL THEN 1 ELSE 0 END) AS missing_start_date
FROM encounters
UNION ALL
SELECT 'conditions',
       SUM(CASE WHEN PATIENT IS NULL THEN 1 ELSE 0 END),
       SUM(CASE WHEN START IS NULL THEN 1 ELSE 0 END)
FROM conditions
UNION ALL
SELECT 'medications',
       SUM(CASE WHEN PATIENT IS NULL THEN 1 ELSE 0 END),
       SUM(CASE WHEN START IS NULL THEN 1 ELSE 0 END)
FROM medications;

-- Check uniqueness of encounter IDs
SELECT CASE WHEN COUNT(*) = COUNT(DISTINCT ID) THEN 'PASS' ELSE 'FAIL' END AS encounters_id_uniqueness
FROM encounters;

-- Check date ranges for conditions
SELECT CASE WHEN MIN(START) >= '1900-01-01' AND MAX(START) <= '2024-12-31' THEN 'PASS' ELSE 'FAIL' END AS date_range_validity,
       MIN(START) AS earliest_date,
       MAX(START) AS latest_date
FROM conditions;

-- Conditions without associated encounters (orphan records)
SELECT COUNT(*) AS orphaned_conditions
FROM conditions c
LEFT JOIN encounters e ON c.ENCOUNTER = e.ID
WHERE e.ID IS NULL;

-- Consistency of unique patients across main tables
SELECT 'conditions' AS table_name, COUNT(DISTINCT PATIENT) AS unique_patients FROM conditions
UNION ALL
SELECT 'encounters', COUNT(DISTINCT PATIENT) FROM encounters
UNION ALL
SELECT 'medications', COUNT(DISTINCT PATIENT) FROM medications;

-- =====================================================
-- 3️⃣ Descriptive & Distribution Analysis
-- Description: Count records, patient numbers, and chronic disease distribution
-- =====================================================

-- Total records and unique patients per table
SELECT 'encounters' AS table_name, COUNT(*) AS total_records, COUNT(DISTINCT PATIENT) AS unique_patients FROM encounters
UNION ALL SELECT 'conditions', COUNT(*), COUNT(DISTINCT PATIENT) FROM conditions
UNION ALL SELECT 'medications', COUNT(*), COUNT(DISTINCT PATIENT) FROM medications
UNION ALL SELECT 'observations', COUNT(*), COUNT(DISTINCT PATIENT) FROM observations
UNION ALL SELECT 'procedures', COUNT(*), COUNT(DISTINCT PATIENT) FROM procedures
UNION ALL SELECT 'immunizations', COUNT(*), COUNT(DISTINCT PATIENT) FROM immunizations
UNION ALL SELECT 'careplans', COUNT(*), COUNT(DISTINCT PATIENT) FROM careplans
UNION ALL SELECT 'allergies', COUNT(*), COUNT(DISTINCT PATIENT) FROM allergies;

-- Chronic disease prevalence
SELECT DESCRIPTION AS chronic_condition,
       COUNT(DISTINCT PATIENT) AS patient_count,
       ROUND(COUNT(DISTINCT PATIENT)*100.0 / (SELECT COUNT(DISTINCT PATIENT) FROM conditions), 2) AS percentage_of_patients
FROM conditions
WHERE DESCRIPTION IN ('Hypertension', 'Prediabetes', 'Coronary Heart Disease', 'Diabetes')
GROUP BY DESCRIPTION
ORDER BY patient_count DESC;

-- =====================================================
-- 4️⃣ Analytical Insights / Quality Metrics
-- Description: Measure monitoring, care plan coverage, medications, vaccinations
-- =====================================================

-- Chronic patients monitoring rate
SELECT c.DESCRIPTION AS condition,
       COUNT(DISTINCT c.PATIENT) AS total_patients,
       COUNT(DISTINCT o.PATIENT) AS patients_with_observations,
       ROUND(COUNT(DISTINCT o.PATIENT)*100.0/COUNT(DISTINCT c.PATIENT),2) AS monitoring_rate
FROM conditions c
LEFT JOIN observations o ON c.PATIENT = o.PATIENT
WHERE c.DESCRIPTION IN ('Hypertension','Prediabetes','Diabetes','Coronary Heart Disease')
GROUP BY c.DESCRIPTION;

-- Average medications per chronic patient
SELECT c.DESCRIPTION AS condition,
       ROUND(AVG(med_count),1) AS avg_medications_per_patient
FROM conditions c
JOIN (
    SELECT PATIENT, COUNT(*) AS med_count
    FROM medications
    GROUP BY PATIENT
) m ON c.PATIENT = m.PATIENT
WHERE c.DESCRIPTION IN ('Hypertension','Prediabetes','Diabetes')
GROUP BY c.DESCRIPTION;

-- Vaccination coverage for chronic patients
SELECT COUNT(DISTINCT i.PATIENT) * 100.0 / COUNT(DISTINCT c.PATIENT) AS vaccination_rate
FROM conditions c
LEFT JOIN immunizations i ON c.PATIENT = i.PATIENT
WHERE c.DESCRIPTION IN ('Hypertension','Diabetes','Prediabetes');

-- Diabetes A1c screening
SELECT COUNT(DISTINCT o.PATIENT) * 100.0 / COUNT(DISTINCT c.PATIENT) AS screening_rate
FROM conditions c
LEFT JOIN observations o ON c.PATIENT = o.PATIENT AND o.DESCRIPTION LIKE '%A1c%'
WHERE c.DESCRIPTION = 'Diabetes';

-- Polypharmacy risk: patients taking more than 5 medications
SELECT COUNT(*) * 100.0 / (SELECT COUNT(DISTINCT PATIENT) FROM medications) AS percentage_high_risk_patients
FROM (
    SELECT PATIENT, COUNT(*) AS medication_count
    FROM medications
    GROUP BY PATIENT
    HAVING COUNT(*) > 5
);

-- =====================================================
-- 5️⃣ Patient-level Summary
-- Description: Aggregate key metrics per patient
-- =====================================================

CREATE TEMPORARY TABLE patient_summary AS
SELECT p.PATIENT AS patient_id,
       COUNT(DISTINCT e.ID) AS total_encounters,
       COUNT(DISTINCT c.DESCRIPTION) AS total_conditions,
       COUNT(DISTINCT m.DESCRIPTION) AS total_medications,
       COUNT(DISTINCT pr.CODE) AS total_procedures,
       COUNT(DISTINCT o.DESCRIPTION) AS total_observations,
       CASE WHEN MAX(cp.PATIENT) IS NOT NULL THEN 'Yes' ELSE 'No' END AS has_careplan,
       CASE WHEN MAX(a.PATIENT) IS NOT NULL THEN 'Yes' ELSE 'No' END AS has_allergy,
       COUNT(DISTINCT i.CODE) AS total_immunizations
FROM (SELECT DISTINCT PATIENT FROM conditions) p
LEFT JOIN encounters e ON p.PATIENT = e.PATIENT
LEFT JOIN conditions c ON p.PATIENT = c.PATIENT
LEFT JOIN medications m ON p.PATIENT = m.PATIENT
LEFT JOIN procedures pr ON p.PATIENT = pr.PATIENT
LEFT JOIN observations o ON p.PATIENT = o.PATIENT
LEFT JOIN careplans cp ON p.PATIENT = cp.PATIENT
LEFT JOIN allergies a ON p.PATIENT = a.PATIENT
LEFT JOIN immunizations i ON p.PATIENT = i.PATIENT
GROUP BY p.PATIENT;

-- =====================================================
-- 6️⃣ Reporting / Executive Summary
-- Description: Generate high-level summary for leadership
-- =====================================================

-- Final executive report template
SELECT '1. Disease Prevalence' AS section, 'Prediabetes' AS metric, '34,280 patients (29.99%)' AS value
UNION ALL SELECT '1. Disease Prevalence', 'Hypertension', '30,068 patients (26.3%)'
UNION ALL SELECT '1. Disease Prevalence', 'Coronary Heart Disease', '8,507 patients (7.44%)'
UNION ALL SELECT '1. Disease Prevalence', 'Diabetes', '7,245 patients (6.34%)'
UNION ALL SELECT '2. Quality of Care', 'Hypertension Monitoring Rate', '99.78% of patients'
UNION ALL SELECT '2. Quality of Care', 'Prediabetes Monitoring Rate', '99.77% of patients'
UNION ALL SELECT '2. Quality of Care', 'Diabetes Monitoring Rate', '99.61% of patients'
UNION ALL SELECT '3. Monitoring Intensity', 'Prediabetes - A1c Tests', '289,904 tests (avg 9.8 per patient)'
UNION ALL SELECT '3. Monitoring Intensity', 'Prediabetes - BP Measurements', '301,692 measurements'
UNION ALL SELECT '3. Monitoring Intensity', 'Hypertension - A1c Tests', '109,256 tests';
