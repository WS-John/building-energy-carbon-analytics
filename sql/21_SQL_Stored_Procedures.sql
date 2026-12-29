/* Advanced SQL stored procedures */

CREATE OR ALTER PROCEDURE
    dbo.usp_AnnualBuildingEnergyReport

    @ReportingYear SMALLINT,

    @Region NVARCHAR(50) = NULL

AS
BEGIN

    SET NOCOUNT ON;

    IF @ReportingYear IS NULL
        OR @ReportingYear NOT BETWEEN 2023 AND 2025
    BEGIN
        THROW 50002, 'Select a year from 2023 to 2025.', 1;
    END;

    SELECT

        b.BuildingName,
        b.Region,
        b.FloorArea_m2,

        SUM(e.Consumption_kWh)
            AS AnnualConsumption_kWh,

        CAST(
            SUM(e.Energy_Cost_GBP)
            AS DECIMAL(19,2)
        ) AS AnnualExpenditure_GBP,

        CAST(
            SUM(e.Consumption_kWh)
            / NULLIF(b.FloorArea_m2, 0)
            AS DECIMAL(10,2)
        ) AS EUI,

        CAST(
            SUM(e.Energy_Cost_GBP)
            / NULLIF(b.FloorArea_m2, 0)
            AS DECIMAL(10,2)
        ) AS ECI,

        CAST(
            SUM(e.Emissions_kgCO2e) / 1000.0
            AS DECIMAL(18,2)
        ) AS OperationalEmissions_tCO2e,

        CAST(
            SUM(e.Emissions_kgCO2e)
            / NULLIF(b.FloorArea_m2, 0)
            AS DECIMAL(10,2)
        ) AS CarbonIntensity

    FROM dbo.vw_PBI_EnergyMonthly AS e

    INNER JOIN dbo.DimBuilding AS b
        ON e.BuildingID = b.BuildingID

    WHERE e.MonthStart >=
        DATEFROMPARTS(@ReportingYear, 1, 1)

    AND e.MonthStart <
        DATEFROMPARTS(@ReportingYear + 1, 1, 1)

    AND
    (
        @Region IS NULL
        OR b.Region = @Region
    )

    GROUP BY
        b.BuildingID,
        b.BuildingName,
        b.Region,
        b.FloorArea_m2

    ORDER BY
        SUM(e.Consumption_kWh) DESC;

END;
GO

-- Execute the stored procedure

EXEC dbo.usp_AnnualBuildingEnergyReport
    @ReportingYear = 2025;

-- South East region in 2025

EXEC dbo.usp_AnnualBuildingEnergyReport
    @ReportingYear = 2025,
    @Region = 'South East';

-- All buildings in 2024

EXEC dbo.usp_AnnualBuildingEnergyReport
    @ReportingYear = 2024;