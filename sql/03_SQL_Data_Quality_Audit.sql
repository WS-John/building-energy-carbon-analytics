-- PROJECT 01: INTEGRATED BUILDING ENERGY ANALYTICS
-- Mevic Consultants
-- Analyst: Winnie Schola John
-- Phase 3: SQL Server Analytics

IF DB_ID(N'EnergyAnalytics') IS NULL
    EXEC(N'CREATE DATABASE EnergyAnalytics');
GO

USE EnergyAnalytics;
GO

SELECT DB_NAME() AS CurrentDatabase;

/*SQL View all records */
SELECT *
FROM dbo.stg_EnergyMonthly;

/*SQL Count the records */
SELECT COUNT(*) AS TotalRecords
FROM dbo.stg_EnergyMonthly;

/*SQL Identify the available energy types */
SELECT DISTINCT EnergyType
FROM dbo.stg_EnergyMonthly;

/* SQL Count records by data status */
SELECT
    DataStatus,
    COUNT(*) AS TotalRecords
FROM dbo.stg_EnergyMonthly
GROUP BY DataStatus;

/*SQL Identify missing consumption values */
SELECT *
FROM dbo.stg_EnergyMonthly
WHERE Consumption_kWh IS NULL
   OR LTRIM(RTRIM(Consumption_kWh)) = '';

   /* SQL Data Profiling and Quality Auditing */
   --Data type assessment

   SELECT
    COLUMN_NAME,
    DATA_TYPE,
    CHARACTER_MAXIMUM_LENGTH,
    NUMERIC_PRECISION,
    NUMERIC_SCALE,
    IS_NULLABLE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dbo'
    AND TABLE_NAME = 'stg_EnergyMonthly'
ORDER BY ORDINAL_POSITION;

--Count unique buildings, meters and reporting months
SELECT
    COUNT(*) AS TotalRecords,
    COUNT(DISTINCT BuildingID) AS UniqueBuildings,
    COUNT(DISTINCT MeterID) AS UniqueMeters,
    COUNT(DISTINCT TRY_CONVERT(DATE, MonthStart))
        AS UniqueReportingMonths
FROM dbo.stg_EnergyMonthly;

--Determine the reporting period
SELECT
    MIN(TRY_CONVERT(DATE, MonthStart))
        AS EarliestReportingMonth,
    MAX(TRY_CONVERT(DATE, MonthStart))
        AS LatestReportingMonth
FROM dbo.stg_EnergyMonthly;

-- Count records by reporting year
SELECT
    YEAR(TRY_CONVERT(DATE, MonthStart)) AS ReportingYear,
    COUNT(*) AS TotalRecords
FROM dbo.stg_EnergyMonthly
GROUP BY YEAR(TRY_CONVERT(DATE, MonthStart))
ORDER BY ReportingYear;

-- Examine energy meter coverage
SELECT
    MeterID,
    BuildingID,
    EnergyType,
    COUNT(*) AS TotalRecords,
    COUNT(DISTINCT TRY_CONVERT(DATE, MonthStart))
        AS UniqueMonths
FROM dbo.stg_EnergyMonthly
GROUP BY
    MeterID,
    BuildingID,
    EnergyType
ORDER BY MeterID;

/* SQL Duplicate detection*/
--Detect duplicate business keys
SELECT
    MeterID,
    MonthStart,
    COUNT(*) AS RecordCount
FROM dbo.stg_EnergyMonthly
GROUP BY
    MeterID,
    MonthStart
HAVING COUNT(*) > 1;

-- Detect exact duplicate records
SELECT
    MeterID,
    BuildingID,
    MonthStart,
    EnergyType,
    Consumption_kWh,
    UnitCost_GBP_per_kWh,
    Unit,
    DataStatus,
    COUNT(*) AS DuplicateCount
FROM dbo.stg_EnergyMonthly
GROUP BY
    MeterID,
    BuildingID,
    MonthStart,
    EnergyType,
    Consumption_kWh,
    UnitCost_GBP_per_kWh,
    Unit,
    DataStatus
HAVING COUNT(*) > 1;

/* SQL Advanced SQL: CTE and ROW_NUMBER() */
WITH DuplicateAnalysis AS
(
    SELECT *,
        ROW_NUMBER() OVER
        (
            PARTITION BY
                MeterID,
                BuildingID,
                MonthStart,
                EnergyType,
                Consumption_kWh,
                UnitCost_GBP_per_kWh,
                Unit,
                DataStatus
            ORDER BY (SELECT NULL)
        ) AS RowNumber
    FROM dbo.stg_EnergyMonthly
)

SELECT *
FROM DuplicateAnalysis
WHERE RowNumber > 1;