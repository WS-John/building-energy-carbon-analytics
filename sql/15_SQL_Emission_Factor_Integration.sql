/* SQL Carbon and Sustainability Analytics */

USE EnergyAnalytics;
GO

SELECT *
FROM dbo.stg_EmissionFactor;
GO

-- Standardise emission factors

CREATE OR ALTER VIEW dbo.vw_EmissionFactor_Typed
AS

SELECT
    NULLIF(LTRIM(RTRIM(ActivityType)), '')
        AS ActivityType,

    TRY_CONVERT(SMALLINT,
        NULLIF(LTRIM(RTRIM([Year])), ''))
        AS [Year],

    TRY_CONVERT(DECIMAL(18,8),
        NULLIF(LTRIM(RTRIM(EmissionFactor)), ''))
        AS EmissionFactor,

    NULLIF(LTRIM(RTRIM(FactorUnit)), '')
        AS FactorUnit,

    NULLIF(LTRIM(RTRIM(FactorNote)), '')
        AS FactorNote

FROM dbo.stg_EmissionFactor;
GO

-- Validate dataset coverage

SELECT
    COUNT(*) AS TotalRecords,
    COUNT(DISTINCT ActivityType) AS UniqueActivities,
    COUNT(DISTINCT [Year]) AS UniqueYears,
    MIN([Year]) AS EarliestYear,
    MAX([Year]) AS LatestYear

FROM dbo.vw_EmissionFactor_Typed;

-- Check duplicate emission factors

SELECT
    ActivityType,
    [Year],
    COUNT(*) AS RecordCount

FROM dbo.vw_EmissionFactor_Typed

GROUP BY ActivityType, [Year]

HAVING COUNT(*) > 1;

-- Check invalid values and measurement units

SELECT *

FROM dbo.vw_EmissionFactor_Typed

WHERE ActivityType IS NULL

    OR ActivityType NOT IN
        ('Electricity', 'Natural Gas',
         'Business Travel', 'Waste', 'Water')

    OR [Year] IS NULL
    OR [Year] NOT BETWEEN 2023 AND 2025
    OR EmissionFactor IS NULL
    OR EmissionFactor < 0
    OR FactorUnit IS NULL
    OR FactorNote IS NULL

    OR (ActivityType IN ('Electricity', 'Natural Gas')
        AND FactorUnit <> 'kgCO2e/kWh')

    OR (ActivityType = 'Business Travel'
        AND FactorUnit <> 'kgCO2e/passenger-km')

    OR (ActivityType = 'Waste'
        AND FactorUnit <> 'kgCO2e/kg')

    OR (ActivityType = 'Water'
        AND FactorUnit <> 'kgCO2e/m3');

-- Create the emission factor dimension

CREATE TABLE dbo.DimEmissionFactor
(
    ActivityType NVARCHAR(50) NOT NULL,
    [Year] SMALLINT NOT NULL,
    EmissionFactor DECIMAL(18,8) NOT NULL,
    FactorUnit NVARCHAR(50) NOT NULL,
    FactorNote NVARCHAR(200) NOT NULL,

    CONSTRAINT PK_DimEmissionFactor
        PRIMARY KEY (ActivityType, [Year]),

    CONSTRAINT CK_EmissionFactor
        CHECK (EmissionFactor >= 0)
);


INSERT INTO dbo.DimEmissionFactor
(
    ActivityType,
    [Year],
    EmissionFactor,
    FactorUnit,
    FactorNote
)

SELECT
    ActivityType,
    [Year],
    EmissionFactor,
    FactorUnit,
    FactorNote

FROM dbo.vw_EmissionFactor_Typed;