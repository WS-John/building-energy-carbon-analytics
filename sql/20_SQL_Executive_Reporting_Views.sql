/* Create the Power BI energy reporting view */

CREATE OR ALTER VIEW dbo.vw_PBI_EnergyMonthly
AS

SELECT

    e.MeterID,
    e.BuildingID,
    e.MonthStart,

    e.EnergyType,
    e.Consumption_kWh,
    e.UnitCost_GBP_per_kWh,
    e.Energy_Cost_GBP,

    c.CarbonScope,
    c.EmissionFactor,
    c.Emissions_kgCO2e,

    e.DataStatus,
    e.OriginalConsumption_kWh,
    e.OriginalDataStatus,
    e.ImputationMethod,
    e.IsImputed

FROM dbo.FactEnergyMonthly_Curated AS e

LEFT JOIN dbo.vw_OperationalCarbonMonthly AS c

    ON e.MeterID = c.MeterID

    AND e.MonthStart = c.MonthStart;
GO

-- Validate the Power BI reporting view

SELECT

    COUNT(*) AS TotalRecords,

    SUM(Consumption_kWh)
        AS TotalConsumption_kWh,

    CAST(
        SUM(Energy_Cost_GBP)
        AS DECIMAL(19,2)
    ) AS TotalExpenditure_GBP,

    COUNT(*) - COUNT(EmissionFactor)
        AS MissingEmissionFactors

FROM dbo.vw_PBI_EnergyMonthly;

GO

-- Create an annual executive reporting view

CREATE OR ALTER VIEW dbo.vw_AnnualPortfolioReport
AS

WITH AnnualEnergy AS
(
    SELECT

        YEAR(MonthStart) AS ReportingYear,

        COUNT(DISTINCT BuildingID)
            AS TotalBuildings,

        SUM(Consumption_kWh)
            AS TotalConsumption_kWh,

        SUM(Energy_Cost_GBP)
            AS TotalExpenditure_GBP,

        SUM(CASE
            WHEN CarbonScope = 1
            THEN Emissions_kgCO2e
            ELSE 0
        END) AS Scope1_kgCO2e,

        SUM(CASE
            WHEN CarbonScope = 2
            THEN Emissions_kgCO2e
            ELSE 0
        END) AS Scope2_kgCO2e

    FROM dbo.vw_PBI_EnergyMonthly

    GROUP BY YEAR(MonthStart)
),

AnnualScope3 AS
(
    SELECT
        ReportingYear,

        SUM(Emissions_kgCO2e)
            AS SelectedScope3_kgCO2e

    FROM dbo.vw_Scope3CarbonMonthly

    GROUP BY ReportingYear
)

SELECT

    e.ReportingYear,
    e.TotalBuildings,
    e.TotalConsumption_kWh,
    e.TotalExpenditure_GBP,

    CAST(
        e.TotalExpenditure_GBP
        / NULLIF(e.TotalConsumption_kWh, 0)
        AS DECIMAL(18,6)
    ) AS WeightedTariff,

    e.Scope1_kgCO2e,

    e.Scope2_kgCO2e,

    s.SelectedScope3_kgCO2e,

    e.Scope1_kgCO2e
        + e.Scope2_kgCO2e
        + s.SelectedScope3_kgCO2e
        AS TotalReportedEmissions_kgCO2e

FROM AnnualEnergy AS e

LEFT JOIN AnnualScope3 AS s

    ON e.ReportingYear = s.ReportingYear;
GO

-- Verify your executive report

SELECT
    ReportingYear,
    TotalBuildings,
    TotalConsumption_kWh,

    CAST(TotalExpenditure_GBP AS DECIMAL(19,2))
        AS Expenditure_GBP,

    CAST(WeightedTariff AS DECIMAL(10,4))
        AS WeightedTariff,

    CAST(Scope1_kgCO2e / 1000.0 AS DECIMAL(18,2))
        AS Scope1_tCO2e,

    CAST(Scope2_kgCO2e / 1000.0 AS DECIMAL(18,2))
        AS Scope2_tCO2e,

    CAST(SelectedScope3_kgCO2e / 1000.0
        AS DECIMAL(18,2))
        AS SelectedScope3_tCO2e,

    CAST(TotalReportedEmissions_kgCO2e / 1000.0
        AS DECIMAL(18,2))
        AS TotalReportedEmissions_tCO2e

FROM dbo.vw_AnnualPortfolioReport

ORDER BY ReportingYear;