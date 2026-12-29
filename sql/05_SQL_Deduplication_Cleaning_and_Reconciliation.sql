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

