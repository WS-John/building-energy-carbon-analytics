/* Final SQL database validation */

SELECT
    'Raw Energy' AS Dataset,
    COUNT(*) AS TotalRecords
FROM dbo.stg_EnergyMonthly

UNION ALL

SELECT
    'Clean Energy',
    COUNT(*)
FROM dbo.FactEnergyMonthly_Clean

UNION ALL

SELECT
    'Curated Energy',
    COUNT(*)
FROM dbo.FactEnergyMonthly_Curated

UNION ALL

SELECT
    'Building Dimension',
    COUNT(*)
FROM dbo.DimBuilding

UNION ALL

SELECT
    'Date Dimension',
    COUNT(*)
FROM dbo.DimDate

UNION ALL

SELECT
    'Weather',
    COUNT(*)
FROM dbo.FactWeatherMonthly

UNION ALL

SELECT
    'Emission Factors',
    COUNT(*)
FROM dbo.DimEmissionFactor

UNION ALL

SELECT
    'Scope 3 Activity',
    COUNT(*)
FROM dbo.FactScope3Activity

UNION ALL

SELECT
    'Scope 3 Carbon Reporting',
    COUNT(*)
FROM dbo.vw_Scope3CarbonMonthly

UNION ALL

SELECT
    'Power BI Energy Reporting',
    COUNT(*)
FROM dbo.vw_PBI_EnergyMonthly

UNION ALL

SELECT
    'Annual Executive Report',
    COUNT(*)
FROM dbo.vw_AnnualPortfolioReport;