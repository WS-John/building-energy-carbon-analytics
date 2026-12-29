USE EnergyAnalytics;
GO

-- typed view
CREATE OR ALTER VIEW dbo.vw_EnergyMonthly_Typed
AS
WITH Standardised AS
(
    SELECT
        NULLIF(LTRIM(RTRIM(MeterID)), '') AS MeterID,

        NULLIF(LTRIM(RTRIM(BuildingID)), '') AS BuildingID,

        NULLIF(LTRIM(RTRIM(MonthStart)), '') AS MonthStart_Raw,

        NULLIF(LTRIM(RTRIM(EnergyType)), '') AS EnergyType,

        NULLIF(LTRIM(RTRIM(Consumption_kWh)), '')
            AS Consumption_Raw,

        NULLIF(LTRIM(RTRIM(UnitCost_GBP_per_kWh)), '')
            AS Tariff_Raw,

        NULLIF(LTRIM(RTRIM(Unit)), '') AS Unit,

        NULLIF(LTRIM(RTRIM(DataStatus)), '') AS DataStatus

    FROM dbo.stg_EnergyMonthly
)

SELECT
    MeterID,
    BuildingID,

    COALESCE(
        TRY_CONVERT(DATE, MonthStart_Raw, 111),
        TRY_CONVERT(DATE, MonthStart_Raw, 23),
        TRY_CONVERT(DATE, MonthStart_Raw, 120)
    ) AS MonthStart,

    EnergyType,

    TRY_CONVERT(DECIMAL(18,3), Consumption_Raw)
        AS Consumption_kWh,

    TRY_CONVERT(DECIMAL(18,6), Tariff_Raw)
        AS UnitCost_GBP_per_kWh,

    Unit,
    DataStatus,
    MonthStart_Raw,
    Consumption_Raw,
    Tariff_Raw

FROM Standardised;
GO

-- Validate the view

SELECT *
FROM dbo.vw_EnergyMonthly_Typed;

-- Perform data quality validation
SELECT
    COUNT(*) AS TotalRecords,

    SUM(CASE
        WHEN MeterID IS NULL OR BuildingID IS NULL
        THEN 1 ELSE 0
    END) AS MissingIDs,

    SUM(CASE
        WHEN MonthStart IS NULL
        THEN 1 ELSE 0
    END) AS InvalidDates,

    SUM(CASE
        WHEN Consumption_Raw IS NULL
        THEN 1 ELSE 0
    END) AS MissingConsumption,

    SUM(CASE
        WHEN Consumption_Raw IS NOT NULL
        AND Consumption_kWh IS NULL
        THEN 1 ELSE 0
    END) AS ConsumptionConversionErrors,

    SUM(CASE
        WHEN Consumption_kWh < 0
        THEN 1 ELSE 0
    END) AS NegativeConsumption,

    SUM(CASE
        WHEN Tariff_Raw IS NULL
        THEN 1 ELSE 0
    END) AS MissingTariffs,

    SUM(CASE
        WHEN Tariff_Raw IS NOT NULL
        AND UnitCost_GBP_per_kWh IS NULL
        THEN 1 ELSE 0
    END) AS TariffConversionErrors,

    SUM(CASE
        WHEN UnitCost_GBP_per_kWh <= 0
        THEN 1 ELSE 0
    END) AS InvalidTariffs,

    SUM(CASE
        WHEN Unit IS NULL OR Unit <> 'kWh'
        THEN 1 ELSE 0
    END) AS InvalidUnits,

    SUM(CASE
        WHEN EnergyType IS NULL
        OR EnergyType NOT IN ('Electricity', 'Natural Gas')
        THEN 1 ELSE 0
    END) AS InvalidEnergyTypes,

    SUM(CASE
        WHEN DataStatus IS NULL
        OR DataStatus NOT IN ('Actual', 'Estimated')
        THEN 1 ELSE 0
    END) AS InvalidDataStatus

FROM dbo.vw_EnergyMonthly_Typed;

-- Reporting period validation
SELECT *
FROM dbo.vw_EnergyMonthly_Typed
WHERE MonthStart IS NULL
   OR DAY(MonthStart) <> 1
   OR MonthStart < '20230101'
   OR MonthStart >= '20260101';

   /* SQL Create the clean energy table */

   -- Create a table with appropriate data types
CREATE TABLE dbo.FactEnergyMonthly_Clean
(
    MeterID NVARCHAR(30) NOT NULL,
    BuildingID NVARCHAR(10) NOT NULL,
    MonthStart DATE NOT NULL,
    EnergyType NVARCHAR(30) NOT NULL,
    Consumption_kWh DECIMAL(18,3) NULL,
    UnitCost_GBP_per_kWh DECIMAL(18,6) NOT NULL,
    Unit NVARCHAR(10) NOT NULL,
    DataStatus NVARCHAR(20) NOT NULL,

    CONSTRAINT PK_EnergyMonthly_Clean
        PRIMARY KEY (MeterID, MonthStart)
);

-- Insert the unique standardised records
INSERT INTO dbo.FactEnergyMonthly_Clean
(
    MeterID,
    BuildingID,
    MonthStart,
    EnergyType,
    Consumption_kWh,
    UnitCost_GBP_per_kWh,
    Unit,
    DataStatus
)

SELECT DISTINCT
    MeterID,
    BuildingID,
    MonthStart,
    EnergyType,
    Consumption_kWh,
    UnitCost_GBP_per_kWh,
    Unit,
    DataStatus

FROM dbo.vw_EnergyMonthly_Typed;

-- Reconcile the clean dataset
SELECT
    COUNT(*) AS TotalRecords,

    COUNT(Consumption_kWh) AS NumericConsumptionRecords,

    COUNT(*) - COUNT(Consumption_kWh)
        AS MissingConsumption,

    COUNT(DISTINCT BuildingID) AS UniqueBuildings,

    COUNT(DISTINCT MeterID) AS UniqueMeters,

    SUM(Consumption_kWh) AS TotalConsumption_kWh,

    SUM(Consumption_kWh * UnitCost_GBP_per_kWh)
        AS TotalEnergyCost_GBP

FROM dbo.FactEnergyMonthly_Clean;

-- Compare raw and clean record counts
SELECT
    'Raw Dataset' AS DataLayer,
    COUNT(*) AS TotalRecords
FROM dbo.stg_EnergyMonthly

UNION ALL

SELECT
    'Clean Dataset',
    COUNT(*)
FROM dbo.FactEnergyMonthly_Clean;


/* SQL Investigate the reconciliation discrepancy */
-- Compare the typed view and clean table

SELECT
    'Typed Raw View' AS DataLayer,
    COUNT(*) AS TotalRecords,
    SUM(Consumption_kWh) AS TotalConsumption,
    CAST(
        SUM(Consumption_kWh * UnitCost_GBP_per_kWh)
        AS DECIMAL(19,2)
    ) AS TotalEnergyCost

FROM dbo.vw_EnergyMonthly_Typed

UNION ALL

SELECT
    'Clean Dataset',
    COUNT(*),
    SUM(Consumption_kWh),
    CAST(
        SUM(Consumption_kWh * UnitCost_GBP_per_kWh)
        AS DECIMAL(19,2)
    )

FROM dbo.FactEnergyMonthly_Clean;

-- Analyse consumption and expenditure by year
SELECT
    YEAR(MonthStart) AS ReportingYear,
    COUNT(*) AS TotalRecords,
    COUNT(Consumption_kWh) AS NumericRecords,
    SUM(Consumption_kWh) AS TotalConsumption,
    CAST(
        SUM(Consumption_kWh * UnitCost_GBP_per_kWh)
        AS DECIMAL(19,2)
    ) AS TotalEnergyCost

FROM dbo.FactEnergyMonthly_Clean

GROUP BY YEAR(MonthStart)

ORDER BY ReportingYear;

-- Investigate by energy type and year
SELECT
    YEAR(MonthStart) AS ReportingYear,
    EnergyType,
    COUNT(*) AS TotalRecords,
    SUM(Consumption_kWh) AS TotalConsumption,
    CAST(
        SUM(Consumption_kWh * UnitCost_GBP_per_kWh)
        AS DECIMAL(19,2)
    ) AS TotalEnergyCost

FROM dbo.FactEnergyMonthly_Clean

GROUP BY
    YEAR(MonthStart),
    EnergyType

ORDER BY
    ReportingYear,
    EnergyType;

    /* SQL Seasonal Historical Imputation */ 
    -- Investigate the missing consumption
    SELECT *
FROM dbo.FactEnergyMonthly_Clean
WHERE Consumption_kWh IS NULL;

SELECT
    MeterID,
    BuildingID,
    MonthStart,
    EnergyType,
    Consumption_kWh,
    DataStatus
FROM dbo.FactEnergyMonthly_Clean
WHERE MeterID = 'M-B001-G'
    AND MONTH(MonthStart) = 9
ORDER BY MonthStart;

/* SQL Calculate the seasonal historical estimate */
SELECT
    COUNT(Consumption_kWh) AS ValidObservations,

    AVG(Consumption_kWh) AS EstimatedConsumption,

    MIN(Consumption_kWh) AS MinimumConsumption,

    MAX(Consumption_kWh) AS MaximumConsumption

FROM dbo.FactEnergyMonthly_Clean

WHERE MeterID = 'M-B001-G'
    AND BuildingID = 'B001'
    AND EnergyType = 'Natural Gas'
    AND MonthStart IN ('20240901', '20250901')
    AND DataStatus = 'Actual';

/* SQL Create the curated energy table */

CREATE TABLE dbo.FactEnergyMonthly_Curated
(
    MeterID NVARCHAR(30) NOT NULL,
    BuildingID NVARCHAR(10) NOT NULL,
    MonthStart DATE NOT NULL,
    EnergyType NVARCHAR(30) NOT NULL,
    Consumption_kWh DECIMAL(18,3) NULL,
    UnitCost_GBP_per_kWh DECIMAL(18,6) NOT NULL,
    Unit NVARCHAR(10) NOT NULL,
    DataStatus NVARCHAR(20) NOT NULL,

    OriginalConsumption_kWh DECIMAL(18,3) NULL,
    OriginalDataStatus NVARCHAR(20) NOT NULL,
    ImputationMethod NVARCHAR(60) NULL,
    IsImputed BIT NOT NULL,

    Energy_Cost_GBP AS
        (Consumption_kWh * UnitCost_GBP_per_kWh) PERSISTED,

    CONSTRAINT PK_EnergyMonthly_Curated
        PRIMARY KEY (MeterID, MonthStart)
);

/* SQL Populate the curated table */

INSERT INTO dbo.FactEnergyMonthly_Curated
(
    MeterID,
    BuildingID,
    MonthStart,
    EnergyType,
    Consumption_kWh,
    UnitCost_GBP_per_kWh,
    Unit,
    DataStatus,
    OriginalConsumption_kWh,
    OriginalDataStatus,
    ImputationMethod,
    IsImputed
)

SELECT
    MeterID,
    BuildingID,
    MonthStart,
    EnergyType,
    Consumption_kWh,
    UnitCost_GBP_per_kWh,
    Unit,
    DataStatus,
    Consumption_kWh,
    DataStatus,
    NULL,
    0

FROM dbo.FactEnergyMonthly_Clean;

SELECT COUNT(*) AS TotalRecords
FROM dbo.FactEnergyMonthly_Curated;

/* SQL Perform controlled SQL imputation */

SET XACT_ABORT ON;

BEGIN TRY

    BEGIN TRANSACTION;

    WITH SeasonalReference AS
    (
        SELECT
            AVG(Consumption_kWh) AS EstimatedConsumption,
            COUNT(Consumption_kWh) AS ValidObservations

        FROM dbo.FactEnergyMonthly_Clean

        WHERE MeterID = 'M-B001-G'
            AND BuildingID = 'B001'
            AND EnergyType = 'Natural Gas'
            AND MonthStart IN ('20240901', '20250901')
            AND DataStatus = 'Actual'
    )

    UPDATE c

    SET
        Consumption_kWh = s.EstimatedConsumption,
        DataStatus = 'Estimated',
        ImputationMethod = 'Seasonal Historical Average',
        IsImputed = 1

    FROM dbo.FactEnergyMonthly_Curated AS c

    CROSS JOIN SeasonalReference AS s

    WHERE c.MeterID = 'M-B001-G'
        AND c.BuildingID = 'B001'
        AND c.EnergyType = 'Natural Gas'
        AND c.MonthStart = '20230901'
        AND c.Consumption_kWh IS NULL
        AND c.IsImputed = 0
        AND s.ValidObservations = 2;

    IF @@ROWCOUNT <> 1
        THROW 50001, 'Expected exactly one imputed record.', 1;

    COMMIT TRANSACTION;

END TRY

BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;

/* SQL Verify the imputed record */

SELECT
    MeterID,
    BuildingID,
    MonthStart,
    EnergyType,
    OriginalConsumption_kWh,
    Consumption_kWh,
    UnitCost_GBP_per_kWh,
    OriginalDataStatus,
    DataStatus,
    ImputationMethod,
    IsImputed,
    Energy_Cost_GBP
FROM dbo.FactEnergyMonthly_Curated
WHERE IsImputed = 1;

/* Final curated dataset validation */

SELECT
    COUNT(*) AS TotalRecords,

    COUNT(Consumption_kWh) AS NumericConsumptionRecords,

    COUNT(*) - COUNT(Consumption_kWh)
        AS MissingConsumption,

    SUM(CASE
        WHEN OriginalConsumption_kWh IS NULL
        THEN 1 ELSE 0
    END) AS OriginalMissingConsumption,

    SUM(CASE
        WHEN IsImputed = 1
        THEN 1 ELSE 0
    END) AS ImputedRecords,

    SUM(CASE
        WHEN DataStatus = 'Actual'
        THEN 1 ELSE 0
    END) AS ActualRecords,

    SUM(CASE
        WHEN DataStatus = 'Estimated'
        THEN 1 ELSE 0
    END) AS EstimatedRecords,

    CAST(
        100.0 * COUNT(Consumption_kWh)
        / NULLIF(COUNT(*), 0)
        AS DECIMAL(10,2)
    ) AS Completeness_pct,

    SUM(Consumption_kWh) AS TotalConsumption_kWh,

    CAST(
        SUM(Energy_Cost_GBP)
        AS DECIMAL(19,2)
    ) AS TotalEnergyExpenditure_GBP

FROM dbo.FactEnergyMonthly_Curated;

/* SQL SQL and Excel reconciliation */

SELECT
    CAST(
        SUM(Consumption_kWh) - 3506747.90
        AS DECIMAL(19,2)
    ) AS ConsumptionReconciliation,

    CAST(
        SUM(Energy_Cost_GBP) - 744748.71
        AS DECIMAL(19,2)
    ) AS FinancialReconciliation

FROM dbo.FactEnergyMonthly_Curated;
