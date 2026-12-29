/* Advanced SQL Year-on-Year and Cost Variance Analysis */
-- Annual year-on-year performance
USE EnergyAnalytics;
GO

WITH AnnualPerformance AS
(
    SELECT
        YEAR(MonthStart) AS ReportingYear,

        CAST(SUM(Consumption_kWh)
            AS DECIMAL(19,3)) AS Consumption,

        CAST(SUM(Energy_Cost_GBP)
            AS DECIMAL(19,6)) AS Expenditure

    FROM dbo.FactEnergyMonthly_Curated

    GROUP BY YEAR(MonthStart)
),

AnnualTariffs AS
(
    SELECT *,

        CAST(
            Expenditure / NULLIF(Consumption, 0)
            AS DECIMAL(19,10)
        ) AS WeightedTariff

    FROM AnnualPerformance
),

YearComparison AS
(
    SELECT *,

        LAG(Consumption) OVER
            (ORDER BY ReportingYear)
            AS PreviousConsumption,

        LAG(Expenditure) OVER
            (ORDER BY ReportingYear)
            AS PreviousExpenditure,

        LAG(WeightedTariff) OVER
            (ORDER BY ReportingYear)
            AS PreviousTariff

    FROM AnnualTariffs
)

SELECT
    ReportingYear,

    Consumption,

    CAST(Expenditure AS DECIMAL(19,2))
        AS Expenditure_GBP,

    CAST(WeightedTariff AS DECIMAL(10,4))
        AS WeightedTariff,

    Consumption - PreviousConsumption
        AS ConsumptionChange_kWh,

    CAST(
        100.0 * (Consumption - PreviousConsumption)
        / NULLIF(PreviousConsumption, 0)
        AS DECIMAL(10,2)
    ) AS ConsumptionChange_pct,

    CAST(
        Expenditure - PreviousExpenditure
        AS DECIMAL(19,2)
    ) AS ExpenditureChange_GBP,

    CAST(
        100.0 * (Expenditure - PreviousExpenditure)
        / NULLIF(PreviousExpenditure, 0)
        AS DECIMAL(10,2)
    ) AS ExpenditureChange_pct,

    CAST(
        100.0 * (WeightedTariff - PreviousTariff)
        / NULLIF(PreviousTariff, 0)
        AS DECIMAL(10,2)
    ) AS TariffChange_pct

FROM YearComparison

ORDER BY ReportingYear;

-- Two-factor energy cost variance
WITH AnnualPerformance AS
(
    SELECT
        YEAR(MonthStart) AS ReportingYear,

        CAST(SUM(Consumption_kWh)
            AS DECIMAL(19,3)) AS Q1,

        CAST(SUM(Energy_Cost_GBP)
            AS DECIMAL(19,6)) AS C1

    FROM dbo.FactEnergyMonthly_Curated

    GROUP BY YEAR(MonthStart)
),

Tariffs AS
(
    SELECT *,

        CAST(C1 / NULLIF(Q1, 0)
            AS DECIMAL(19,10)) AS P1

    FROM AnnualPerformance
),

Comparison AS
(
    SELECT *,

        LAG(Q1) OVER (ORDER BY ReportingYear) AS Q0,
        LAG(C1) OVER (ORDER BY ReportingYear) AS C0,
        LAG(P1) OVER (ORDER BY ReportingYear) AS P0

    FROM Tariffs
),

Variance AS
(
    SELECT *,

        (Q1-Q0)*P0 AS ConsumptionEffect,

        Q1*(P1-P0) AS TariffMixEffect,

        C1-C0 AS ActualCostVariance

    FROM Comparison
)

SELECT
    ReportingYear,

    CAST(ConsumptionEffect AS DECIMAL(19,2))
        AS ConsumptionEffect_GBP,

    CAST(TariffMixEffect AS DECIMAL(19,2))
        AS TariffMixEffect_GBP,

    CAST(ActualCostVariance AS DECIMAL(19,2))
        AS TotalCostVariance_GBP,

    CAST(
        ActualCostVariance
        - ConsumptionEffect
        - TariffMixEffect
        AS DECIMAL(19,2)
    ) AS ReconciliationDifference

FROM Variance

WHERE Q0 IS NOT NULL

ORDER BY ReportingYear;
GO

-- Create a reusable annual fuel performance view

CREATE OR ALTER VIEW dbo.vw_AnnualFuelPerformance
AS

WITH FuelPerformance AS
(
    SELECT
        YEAR(MonthStart) AS ReportingYear,
        EnergyType,

        CAST(SUM(Consumption_kWh)
            AS DECIMAL(19,3)) AS Consumption,

        CAST(SUM(Energy_Cost_GBP)
            AS DECIMAL(19,6)) AS Expenditure

    FROM dbo.FactEnergyMonthly_Curated

    GROUP BY
        YEAR(MonthStart),
        EnergyType
)

SELECT *,

    CAST(
        Expenditure / NULLIF(Consumption, 0)
        AS DECIMAL(19,10)
    ) AS WeightedTariff

FROM FuelPerformance;
GO


SELECT *
FROM dbo.vw_AnnualFuelPerformance
ORDER BY ReportingYear, EnergyType;

-- Fuel-specific expenditure variance

WITH FuelComparison AS
(
    SELECT
        ReportingYear,
        EnergyType,
        Consumption AS Q1,
        Expenditure AS C1,
        WeightedTariff AS P1,

        LAG(Consumption) OVER
        (
            PARTITION BY EnergyType
            ORDER BY ReportingYear
        ) AS Q0,

        LAG(Expenditure) OVER
        (
            PARTITION BY EnergyType
            ORDER BY ReportingYear
        ) AS C0,

        LAG(WeightedTariff) OVER
        (
            PARTITION BY EnergyType
            ORDER BY ReportingYear
        ) AS P0

    FROM dbo.vw_AnnualFuelPerformance
)

SELECT
    ReportingYear,
    EnergyType,

    Q1-Q0 AS ConsumptionChange_kWh,

    CAST((Q1-Q0)*P0 AS DECIMAL(19,2))
        AS ConsumptionEffect_GBP,

    CAST(Q1*(P1-P0) AS DECIMAL(19,2))
        AS TariffEffect_GBP,

    CAST(C1-C0 AS DECIMAL(19,2))
        AS TotalCostVariance_GBP,

    CAST(
        (C1-C0)-((Q1-Q0)*P0)-(Q1*(P1-P0))
        AS DECIMAL(19,2)
    ) AS ReconciliationDifference

FROM FuelComparison

WHERE ReportingYear = 2025

ORDER BY EnergyType;

-- Advanced three-factor expenditure variance

WITH FuelComparison AS
(
    SELECT
        EnergyType,

        MAX(CASE WHEN ReportingYear = 2024
            THEN Consumption END) AS Q0,

        MAX(CASE WHEN ReportingYear = 2025
            THEN Consumption END) AS Q1,

        MAX(CASE WHEN ReportingYear = 2024
            THEN Expenditure END) AS C0,

        MAX(CASE WHEN ReportingYear = 2025
            THEN Expenditure END) AS C1,

        MAX(CASE WHEN ReportingYear = 2024
            THEN WeightedTariff END) AS P0,

        MAX(CASE WHEN ReportingYear = 2025
            THEN WeightedTariff END) AS P1

    FROM dbo.vw_AnnualFuelPerformance

    WHERE ReportingYear IN (2024, 2025)

    GROUP BY EnergyType
),

FuelEffects AS
(
    SELECT *,

        (Q1-Q0)*P0 AS FuelConsumptionEffect,

        Q1*(P1-P0) AS FuelTariffEffect

    FROM FuelComparison
),

Portfolio AS
(
    SELECT
        CAST(SUM(Q0) AS DECIMAL(19,3)) AS Q0,
        CAST(SUM(Q1) AS DECIMAL(19,3)) AS Q1,
        CAST(SUM(C0) AS DECIMAL(19,6)) AS C0,
        CAST(SUM(C1) AS DECIMAL(19,6)) AS C1,

        SUM(FuelConsumptionEffect)
            AS FuelConsumptionEffect,

        SUM(FuelTariffEffect)
            AS FuelTariffEffect

    FROM FuelEffects
),

VolumeEffect AS
(
    SELECT *,

        (Q1-Q0) *
        CAST(
            C0 / NULLIF(Q0, 0)
            AS DECIMAL(19,10)
        ) AS PortfolioVolumeEffect

    FROM Portfolio
)

SELECT

    CAST(PortfolioVolumeEffect AS DECIMAL(19,2))
        AS PortfolioVolumeEffect_GBP,

    CAST(
        FuelConsumptionEffect - PortfolioVolumeEffect
        AS DECIMAL(19,2)
    ) AS FuelMixEffect_GBP,

    CAST(FuelTariffEffect AS DECIMAL(19,2))
        AS FuelSpecificTariffEffect_GBP,

    CAST(C1-C0 AS DECIMAL(19,2))
        AS TotalExpenditureVariance_GBP,

    CAST(
        (C1-C0)
        - PortfolioVolumeEffect
        - (FuelConsumptionEffect-PortfolioVolumeEffect)
        - FuelTariffEffect
        AS DECIMAL(19,2)
    ) AS ReconciliationDifference

FROM VolumeEffect;