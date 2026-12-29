/* Scope 3 activity dataset */

USE EnergyAnalytics;
GO

SELECT *
FROM dbo.stg_Scope3Activity;
GO

-- Standardise the activity dataset

CREATE OR ALTER VIEW dbo.vw_Scope3Activity_Typed
AS

SELECT

    NULLIF(LTRIM(RTRIM(BuildingID)), '')
        AS BuildingID,

    COALESCE(
        TRY_CONVERT(DATE, NULLIF(MonthStart, ''), 111),
        TRY_CONVERT(DATE, NULLIF(MonthStart, ''), 23),
        TRY_CONVERT(DATE, NULLIF(MonthStart, ''), 120)
    ) AS MonthStart,

    TRY_CONVERT(DECIMAL(18,3),
        NULLIF(BusinessTravel_PassengerKm, ''))
        AS BusinessTravel_PassengerKm,

    TRY_CONVERT(DECIMAL(18,3),
        NULLIF(Waste_kg, ''))
        AS Waste_kg,

    TRY_CONVERT(DECIMAL(18,3),
        NULLIF(Water_m3, ''))
        AS Water_m3

FROM dbo.stg_Scope3Activity;
GO

-- Validate dataset coverage
SELECT
    COUNT(*) AS TotalRecords,
    COUNT(DISTINCT BuildingID) AS UniqueBuildings,
    COUNT(DISTINCT MonthStart) AS ReportingMonths,
    MIN(MonthStart) AS EarliestMonth,
    MAX(MonthStart) AS LatestMonth

FROM dbo.vw_Scope3Activity_Typed;

-- Check duplicate business keys
SELECT
    BuildingID,
    MonthStart,
    COUNT(*) AS RecordCount

FROM dbo.vw_Scope3Activity_Typed

GROUP BY BuildingID, MonthStart

HAVING COUNT(*) > 1;

-- Check invalid and unmatched records

SELECT s.*

FROM dbo.vw_Scope3Activity_Typed AS s

LEFT JOIN dbo.DimBuilding AS b
    ON s.BuildingID = b.BuildingID

WHERE

    b.BuildingID IS NULL

    OR s.MonthStart IS NULL
    OR DAY(s.MonthStart) <> 1
    OR s.MonthStart < '20230101'
    OR s.MonthStart >= '20260101'

    OR s.BusinessTravel_PassengerKm IS NULL
    OR s.BusinessTravel_PassengerKm < 0

    OR s.Waste_kg IS NULL
    OR s.Waste_kg < 0

    OR s.Water_m3 IS NULL
    OR s.Water_m3 < 0;

-- Create the validated Scope 3 fact table

CREATE TABLE dbo.FactScope3Activity
(
    BuildingID NVARCHAR(10) NOT NULL,
    MonthStart DATE NOT NULL,

    BusinessTravel_PassengerKm
        DECIMAL(18,3) NOT NULL,

    Waste_kg DECIMAL(18,3) NOT NULL,

    Water_m3 DECIMAL(18,3) NOT NULL,

    CONSTRAINT PK_FactScope3Activity
        PRIMARY KEY (BuildingID, MonthStart),

    CONSTRAINT FK_Scope3_DimBuilding
        FOREIGN KEY (BuildingID)
        REFERENCES dbo.DimBuilding(BuildingID),

    CONSTRAINT CK_Scope3_NonNegative
        CHECK (
            BusinessTravel_PassengerKm >= 0
            AND Waste_kg >= 0
            AND Water_m3 >= 0
        )
);



INSERT INTO dbo.FactScope3Activity
(
    BuildingID,
    MonthStart,
    BusinessTravel_PassengerKm,
    Waste_kg,
    Water_m3
)

SELECT
    BuildingID,
    MonthStart,
    BusinessTravel_PassengerKm,
    Waste_kg,
    Water_m3

FROM dbo.vw_Scope3Activity_Typed;