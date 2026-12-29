/* Calculate monthly operational carbon emissions */
-- Create a reusable SQL carbon reporting view.

CREATE OR ALTER VIEW dbo.vw_OperationalCarbonMonthly
AS

SELECT
    e.MeterID,
    e.BuildingID,
    e.MonthStart,
    YEAR(e.MonthStart) AS ReportingYear,
    e.EnergyType,
    e.Consumption_kWh,

    CASE
        WHEN e.EnergyType = 'Natural Gas' THEN 1
        WHEN e.EnergyType = 'Electricity' THEN 2
    END AS CarbonScope,

    f.EmissionFactor,
    f.FactorUnit,
    f.FactorNote,

    CAST(
        e.Consumption_kWh * f.EmissionFactor
        AS DECIMAL(28,9)
    ) AS Emissions_kgCO2e,

    e.DataStatus,
    e.IsImputed

FROM dbo.FactEnergyMonthly_Curated AS e

LEFT JOIN dbo.DimEmissionFactor AS f

    ON e.EnergyType = f.ActivityType

    AND YEAR(e.MonthStart) = f.[Year]

    AND f.FactorUnit = 'kgCO2e/kWh';
GO

-- Carbon data quality validation

SELECT
    COUNT(*) AS TotalRecords,

    COUNT(EmissionFactor)
        AS MatchedEmissionFactors,

    COUNT(Emissions_kgCO2e)
        AS CalculatedEmissionsRecords,

    COUNT(*) - COUNT(EmissionFactor)
        AS MissingEmissionFactors,

    SUM(Consumption_kWh)
        AS TotalConsumption_kWh

FROM dbo.vw_OperationalCarbonMonthly;

-- Annual Scope 1 and Scope 2 carbon reporting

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
        SUM(Emissions_kgCO2e) / 1000.0
        AS DECIMAL(18,2)
    ) AS TotalOperationalEmissions_tCO2e

FROM dbo.vw_OperationalCarbonMonthly

GROUP BY ReportingYear

ORDER BY ReportingYear;

-- Carbon emissions year-on-year analysis

;WITH AnnualCarbon AS
(
    SELECT
        ReportingYear,

        CAST(
            SUM(Emissions_kgCO2e) / 1000.0
            AS DECIMAL(19,6)
        ) AS Emissions_tCO2e

    FROM dbo.vw_OperationalCarbonMonthly

    GROUP BY ReportingYear
),

CarbonComparison AS
(
    SELECT *,

        LAG(Emissions_tCO2e) OVER
            (ORDER BY ReportingYear)
            AS PreviousEmissions

    FROM AnnualCarbon
)

SELECT

    ReportingYear,

    CAST(Emissions_tCO2e AS DECIMAL(18,2))
        AS Emissions_tCO2e,

    CAST(
        Emissions_tCO2e - PreviousEmissions
        AS DECIMAL(18,2)
    ) AS EmissionsChange_tCO2e,

    CAST(
        100.0 * (Emissions_tCO2e - PreviousEmissions)
        / NULLIF(PreviousEmissions, 0)
        AS DECIMAL(10,2)
    ) AS EmissionsChange_pct

FROM CarbonComparison

ORDER BY ReportingYear;

-- Building carbon intensity benchmarking

SELECT

    b.BuildingName,
    b.FloorArea_m2,

    CAST(
        SUM(c.Emissions_kgCO2e) / 1000.0
        AS DECIMAL(18,2)
    ) AS AnnualEmissions_tCO2e,

    CAST(
        SUM(c.Emissions_kgCO2e)
        / NULLIF(b.FloorArea_m2, 0)
        AS DECIMAL(18,2)
    ) AS CarbonIntensity_kgCO2e_m2

FROM dbo.vw_OperationalCarbonMonthly AS c

INNER JOIN dbo.DimBuilding AS b
    ON c.BuildingID = b.BuildingID

WHERE c.ReportingYear = 2025

GROUP BY
    b.BuildingID,
    b.BuildingName,
    b.FloorArea_m2

ORDER BY CarbonIntensity_kgCO2e_m2 DESC;