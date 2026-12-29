USE EnergyAnalytics;
GO

/* SQL Energy and Cost Analytics */
-- Portfolio executive KPIs
SELECT
    COUNT(*) AS TotalRecords,

    COUNT(DISTINCT BuildingID) AS UniqueBuildings,

    COUNT(DISTINCT MeterID) AS UniqueMeters,

    SUM(Consumption_kWh) AS TotalConsumption_kWh,

    CAST(
        SUM(Energy_Cost_GBP)
        AS DECIMAL(19,2)
    ) AS TotalExpenditure_GBP,

    CAST(
        SUM(Energy_Cost_GBP)
        / NULLIF(SUM(Consumption_kWh), 0)
        AS DECIMAL(10,4)
    ) AS WeightedTariff_GBP_per_kWh

FROM dbo.FactEnergyMonthly_Curated;

-- Annual energy performance
SELECT
    YEAR(MonthStart) AS ReportingYear,

    SUM(Consumption_kWh)
        AS AnnualConsumption_kWh,

    CAST(
        SUM(Energy_Cost_GBP)
        AS DECIMAL(19,2)
    ) AS AnnualExpenditure_GBP,

    CAST(
        SUM(Energy_Cost_GBP)
        / NULLIF(SUM(Consumption_kWh), 0)
        AS DECIMAL(10,4)
    ) AS WeightedTariff

FROM dbo.FactEnergyMonthly_Curated

GROUP BY YEAR(MonthStart)

ORDER BY ReportingYear;

--Annual performance by energy type
SELECT
    YEAR(MonthStart) AS ReportingYear,

    EnergyType,

    SUM(Consumption_kWh)
        AS TotalConsumption_kWh,

    CAST(
        SUM(Energy_Cost_GBP)
        AS DECIMAL(19,2)
    ) AS TotalExpenditure_GBP,

    CAST(
        SUM(Energy_Cost_GBP)
        / NULLIF(SUM(Consumption_kWh), 0)
        AS DECIMAL(10,4)
    ) AS WeightedTariff

FROM dbo.FactEnergyMonthly_Curated

GROUP BY
    YEAR(MonthStart),
    EnergyType

ORDER BY
    ReportingYear,
    EnergyType;

-- Advanced SQL: Energy expenditure contribution
WITH AnnualFuelPerformance AS
(
    SELECT
        YEAR(MonthStart) AS ReportingYear,
        EnergyType,
        SUM(Consumption_kWh) AS TotalConsumption,
        SUM(Energy_Cost_GBP) AS TotalExpenditure

    FROM dbo.FactEnergyMonthly_Curated

    GROUP BY
        YEAR(MonthStart),
        EnergyType
)

SELECT
    ReportingYear,

    EnergyType,

    TotalConsumption,

    CAST(TotalExpenditure AS DECIMAL(19,2))
        AS TotalExpenditure_GBP,

    CAST(
        100.0 * TotalConsumption
        / NULLIF(
            SUM(TotalConsumption) OVER
                (PARTITION BY ReportingYear), 0
        )
        AS DECIMAL(10,2)
    ) AS ConsumptionContribution_pct,

    CAST(
        100.0 * TotalExpenditure
        / NULLIF(
            SUM(TotalExpenditure) OVER
                (PARTITION BY ReportingYear), 0
        )
        AS DECIMAL(10,2)
    ) AS ExpenditureContribution_pct

FROM AnnualFuelPerformance

ORDER BY ReportingYear, EnergyType;

-- Monthly energy consumption analysis for 2025
SELECT
    MonthStart,

    SUM(CASE
        WHEN EnergyType = 'Electricity'
        THEN Consumption_kWh
        ELSE 0
    END) AS Electricity_kWh,

    SUM(CASE
        WHEN EnergyType = 'Natural Gas'
        THEN Consumption_kWh
        ELSE 0
    END) AS NaturalGas_kWh,

    SUM(Consumption_kWh)
        AS TotalConsumption_kWh,

    CAST(
        SUM(Energy_Cost_GBP)
        AS DECIMAL(19,2)
    ) AS TotalExpenditure_GBP

FROM dbo.FactEnergyMonthly_Curated

WHERE MonthStart >= '20250101'
    AND MonthStart < '20260101'

GROUP BY MonthStart

ORDER BY MonthStart;