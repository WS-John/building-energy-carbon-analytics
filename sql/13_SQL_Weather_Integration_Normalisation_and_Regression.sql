/* SQL Weather Normalisation and Regression Modelling */

USE EnergyAnalytics;
GO

SELECT *
FROM dbo.stg_WeatherMonthly;

-- Standardise the weather data
USE EnergyAnalytics;
GO

CREATE OR ALTER VIEW dbo.vw_WeatherMonthly_Typed
AS

SELECT

    COALESCE(
        TRY_CONVERT(DATE, NULLIF(MonthStart, ''), 111),
        TRY_CONVERT(DATE, NULLIF(MonthStart, ''), 23),
        TRY_CONVERT(DATE, NULLIF(MonthStart, ''), 120)
    ) AS MonthStart,

    NULLIF(LTRIM(RTRIM(City)), '') AS City,

    NULLIF(LTRIM(RTRIM(Region)), '') AS Region,

    TRY_CONVERT(DECIMAL(10,3),
        NULLIF(MeanTemperature_C, ''))
        AS MeanTemperature_C,

    TRY_CONVERT(DECIMAL(10,3),
        NULLIF(HeatingDegreeDays, ''))
        AS HeatingDegreeDays,

    TRY_CONVERT(DECIMAL(10,3),
        NULLIF(CoolingDegreeDays, ''))
        AS CoolingDegreeDays,

    TRY_CONVERT(DECIMAL(10,3),
        NULLIF(RelativeHumidity_pct, ''))
        AS RelativeHumidity_pct

FROM dbo.stg_WeatherMonthly;
GO

-- Validate reporting coverage
SELECT
    COUNT(*) AS TotalRecords,
    COUNT(DISTINCT City) AS UniqueCities,
    COUNT(DISTINCT MonthStart) AS UniqueMonths,
    MIN(MonthStart) AS EarliestMonth,
    MAX(MonthStart) AS LatestMonth

FROM dbo.vw_WeatherMonthly_Typed;

-- Check duplicate weather records
SELECT
    City,
    MonthStart,
    COUNT(*) AS RecordCount

FROM dbo.vw_WeatherMonthly_Typed

GROUP BY City, MonthStart

HAVING COUNT(*) > 1;

-- Check invalid weather values

SELECT *

FROM dbo.vw_WeatherMonthly_Typed

WHERE MonthStart IS NULL
    OR DAY(MonthStart) <> 1
    OR MonthStart < '20230101'
    OR MonthStart >= '20260101'
    OR City IS NULL
    OR Region IS NULL
    OR MeanTemperature_C IS NULL
    OR HeatingDegreeDays IS NULL
    OR HeatingDegreeDays < 0
    OR CoolingDegreeDays IS NULL
    OR CoolingDegreeDays < 0
    OR RelativeHumidity_pct IS NULL
    OR RelativeHumidity_pct < 0
    OR RelativeHumidity_pct > 100;

-- Create the validated weather fact table

CREATE TABLE dbo.FactWeatherMonthly
(
    MonthStart DATE NOT NULL,
    City NVARCHAR(50) NOT NULL,
    Region NVARCHAR(50) NOT NULL,
    MeanTemperature_C DECIMAL(10,3) NOT NULL,
    HeatingDegreeDays DECIMAL(10,3) NOT NULL,
    CoolingDegreeDays DECIMAL(10,3) NOT NULL,
    RelativeHumidity_pct DECIMAL(10,3) NOT NULL,

    CONSTRAINT PK_FactWeatherMonthly
        PRIMARY KEY (City, MonthStart),

    CONSTRAINT CK_Weather_HDD
        CHECK (HeatingDegreeDays >= 0),

    CONSTRAINT CK_Weather_CDD
        CHECK (CoolingDegreeDays >= 0),

    CONSTRAINT CK_Weather_Humidity
        CHECK (RelativeHumidity_pct BETWEEN 0 AND 100)
);


INSERT INTO dbo.FactWeatherMonthly
(
    MonthStart,
    City,
    Region,
    MeanTemperature_C,
    HeatingDegreeDays,
    CoolingDegreeDays,
    RelativeHumidity_pct
)

SELECT
    MonthStart,
    City,
    Region,
    MeanTemperature_C,
    HeatingDegreeDays,
    CoolingDegreeDays,
    RelativeHumidity_pct

FROM dbo.vw_WeatherMonthly_Typed;

-- Integrate energy, building and weather datasets

GO
CREATE OR ALTER VIEW dbo.vw_RiversideGasWeather
AS

SELECT

    e.MonthStart,
    e.MeterID,
    e.BuildingID,
    b.BuildingName,
    b.City,
    e.Consumption_kWh,
    e.UnitCost_GBP_per_kWh,

    w.HeatingDegreeDays,
    w.CoolingDegreeDays,
    w.MeanTemperature_C,
    w.RelativeHumidity_pct,

    e.DataStatus,
    e.IsImputed,

    CASE
        WHEN e.DataStatus = 'Actual'
            AND e.IsImputed = 0
            AND e.Consumption_kWh >= 0
            AND w.HeatingDegreeDays IS NOT NULL
        THEN 1
        ELSE 0
    END AS ModelEligible

FROM dbo.FactEnergyMonthly_Curated AS e

INNER JOIN dbo.DimBuilding AS b
    ON e.BuildingID = b.BuildingID

LEFT JOIN dbo.FactWeatherMonthly AS w
    ON b.City = w.City
    AND e.MonthStart = w.MonthStart

WHERE e.BuildingID = 'B001'
    AND e.MeterID = 'M-B001-G'
    AND e.EnergyType = 'Natural Gas';
GO

-- Validate the regression dataset

SELECT
    COUNT(*) AS TotalMonths,

    COUNT(HeatingDegreeDays)
        AS MatchedWeatherRecords,

    SUM(ModelEligible)
        AS EligibleObservations,

    COUNT(*) - SUM(ModelEligible)
        AS ExcludedObservations

FROM dbo.vw_RiversideGasWeather;


SELECT *
FROM dbo.vw_RiversideGasWeather
WHERE ModelEligible = 0;

/*Advanced statistical regression using SQL */
-- SQL regression calculation

;WITH Observations AS
(
    SELECT
        CAST(HeatingDegreeDays AS FLOAT) AS HDD,
        CAST(Consumption_kWh AS FLOAT) AS Gas

    FROM dbo.vw_RiversideGasWeather

    WHERE ModelEligible = 1
),

CentredObservations AS
(
    SELECT
        HDD,
        Gas,
        AVG(HDD) OVER () AS MeanHDD,
        AVG(Gas) OVER () AS MeanGas

    FROM Observations
),

RegressionStats AS
(
    SELECT
        COUNT(*) AS Observations,

        AVG(HDD) AS AverageHDD,

        AVG(Gas) AS AverageGas,

        SUM(POWER(HDD - MeanHDD, 2)) AS Sxx,

        SUM(POWER(Gas - MeanGas, 2)) AS Syy,

        SUM((HDD - MeanHDD) * (Gas - MeanGas)) AS Sxy

    FROM CentredObservations
),

Coefficients AS
(
    SELECT *,

        Sxy / NULLIF(Sxx, 0) AS Slope,

        Sxy / NULLIF(SQRT(Sxx * Syy), 0)
            AS Correlation

    FROM RegressionStats
)

SELECT
    Observations,

    CAST(AverageHDD AS DECIMAL(18,2))
        AS AverageHDD,

    CAST(AverageGas AS DECIMAL(18,2))
        AS AverageGas_kWh,

    CAST(Slope AS DECIMAL(18,5))
        AS Slope_kWh_per_HDD,

    CAST(
        AverageGas - Slope * AverageHDD
        AS DECIMAL(18,2)
    ) AS Intercept_kWh,

    CAST(Correlation AS DECIMAL(10,5))
        AS CorrelationCoefficient,

    CAST(
        POWER(Correlation, 2)
        AS DECIMAL(10,5)
    ) AS R_Squared

FROM Coefficients;