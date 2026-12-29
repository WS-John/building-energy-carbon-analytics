/* Advanced SQL transformation using CROSS APPLY */

SELECT
    s.BuildingID,
    s.MonthStart,
    a.ActivityType,
    a.ActivityQuantity,
    a.ActivityUnit

FROM dbo.FactScope3Activity AS s

CROSS APPLY
(
    VALUES

    ('Business Travel',
        s.BusinessTravel_PassengerKm,
        'passenger-km'),

    ('Waste',
        s.Waste_kg,
        'kg'),

    ('Water',
        s.Water_m3,
        'm3')

) AS a
(
    ActivityType,
    ActivityQuantity,
    ActivityUnit
);

GO

-- Create the selected Scope 3 carbon reporting view

CREATE OR ALTER VIEW dbo.vw_Scope3CarbonMonthly
AS

SELECT

    s.BuildingID,
    s.MonthStart,
    YEAR(s.MonthStart) AS ReportingYear,

    3 AS CarbonScope,

    a.ActivityType,
    a.ActivityQuantity,
    a.ActivityUnit,

    f.EmissionFactor,
    f.FactorUnit,
    f.FactorNote,

    CAST(
        a.ActivityQuantity * f.EmissionFactor
        AS DECIMAL(28,9)
    ) AS Emissions_kgCO2e

FROM dbo.FactScope3Activity AS s

CROSS APPLY
(
    VALUES

    ('Business Travel',
        s.BusinessTravel_PassengerKm,
        'passenger-km',
        'kgCO2e/passenger-km'),

    ('Waste',
        s.Waste_kg,
        'kg',
        'kgCO2e/kg'),

    ('Water',
        s.Water_m3,
        'm3',
        'kgCO2e/m3')

) AS a
(
    ActivityType,
    ActivityQuantity,
    ActivityUnit,
    ExpectedFactorUnit
)

LEFT JOIN dbo.DimEmissionFactor AS f

    ON a.ActivityType = f.ActivityType

    AND YEAR(s.MonthStart) = f.[Year]

    AND a.ExpectedFactorUnit = f.FactorUnit;
GO

-- Verify emission factor matching

SELECT
    COUNT(*) AS TotalActivityRecords,

    COUNT(EmissionFactor)
        AS MatchedEmissionFactors,

    COUNT(*) - COUNT(EmissionFactor)
        AS MissingEmissionFactors,

    COUNT(Emissions_kgCO2e)
        AS CalculatedEmissionRecords

FROM dbo.vw_Scope3CarbonMonthly;

-- Annual Scope 3 performance by activity

SELECT

    ReportingYear,
    ActivityType,
    ActivityUnit,

    SUM(ActivityQuantity)
        AS TotalActivity,

    CAST(
        SUM(Emissions_kgCO2e) / 1000.0
        AS DECIMAL(18,2)
    ) AS Emissions_tCO2e

FROM dbo.vw_Scope3CarbonMonthly

GROUP BY
    ReportingYear,
    ActivityType,
    ActivityUnit

ORDER BY
    ReportingYear,
    ActivityType;

-- Integrated carbon footprint reporting

;WITH IntegratedCarbon AS
(
    SELECT
        ReportingYear,
        CarbonScope,
        Emissions_kgCO2e

    FROM dbo.vw_OperationalCarbonMonthly

    UNION ALL

    SELECT
        ReportingYear,
        CarbonScope,
        Emissions_kgCO2e

    FROM dbo.vw_Scope3CarbonMonthly
)

SELECT

    ReportingYear,

    CAST(
        SUM(CASE
            WHEN CarbonScope = 1
            THEN Emissions_kgCO2e
            ELSE 0
        END) / 1000.0
        AS DECIMAL(18,2)
    ) AS Scope1_tCO2e,

    CAST(
        SUM(CASE
            WHEN CarbonScope = 2
            THEN Emissions_kgCO2e
            ELSE 0
        END) / 1000.0
        AS DECIMAL(18,2)
    ) AS Scope2_tCO2e,

    CAST(
        SUM(CASE
            WHEN CarbonScope = 3
            THEN Emissions_kgCO2e
            ELSE 0
        END) / 1000.0
        AS DECIMAL(18,2)
    ) AS SelectedScope3_tCO2e,

    CAST(
        SUM(Emissions_kgCO2e) / 1000.0
        AS DECIMAL(18,2)
    ) AS TotalReportedEmissions_tCO2e

FROM IntegratedCarbon

GROUP BY ReportingYear

ORDER BY ReportingYear;