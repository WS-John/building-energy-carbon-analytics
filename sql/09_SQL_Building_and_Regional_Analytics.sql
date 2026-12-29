USE EnergyAnalytics;
GO
/* Import the building dataset */

SELECT
    COUNT(*) AS TotalRecords,
    SUM(Consumption_kWh) AS TotalConsumption,
    CAST(SUM(Energy_Cost_GBP) AS DECIMAL(19,2))
        AS TotalExpenditure
FROM dbo.FactEnergyMonthly_Curated;

SELECT *
FROM dbo.stg_Building;

SELECT COUNT(*) AS TotalBuildings
FROM dbo.stg_Building;

/* Validate the building dataset */
-- Identify duplicate building IDs

SELECT
    BuildingID,
    COUNT(*) AS RecordCount

FROM dbo.stg_Building

GROUP BY BuildingID

HAVING COUNT(*) > 1;

-- Validate floor areas
SELECT
    BuildingID,
    BuildingName,
    FloorArea_m2,

    TRY_CONVERT(DECIMAL(18,2), FloorArea_m2)
        AS ConvertedFloorArea

FROM dbo.stg_Building;

-- Calculate total portfolio floor area
SELECT
    SUM(
        TRY_CONVERT(DECIMAL(18,2), FloorArea_m2)
    ) AS PortfolioFloorArea_m2

FROM dbo.stg_Building;

-- Create the building dimension
CREATE TABLE dbo.DimBuilding
(
    BuildingID NVARCHAR(10) NOT NULL,
    BuildingName NVARCHAR(100) NOT NULL,
    City NVARCHAR(50) NOT NULL,
    Region NVARCHAR(50) NOT NULL,
    FloorArea_m2 DECIMAL(18,2) NOT NULL,

    CONSTRAINT PK_DimBuilding
        PRIMARY KEY (BuildingID),

    CONSTRAINT CK_DimBuilding_FloorArea
        CHECK (FloorArea_m2 > 0)
);

INSERT INTO dbo.DimBuilding
(
    BuildingID,
    BuildingName,
    City,
    Region,
    FloorArea_m2
)

SELECT
    LTRIM(RTRIM(BuildingID)),
    LTRIM(RTRIM(BuildingName)),
    LTRIM(RTRIM(City)),
    LTRIM(RTRIM(Region)),
    TRY_CONVERT(DECIMAL(18,2), FloorArea_m2)

FROM dbo.stg_Building;

/* SQL Understand dimensional data modelling */
-- Test the INNER JOIN
SELECT
    e.MeterID,
    e.BuildingID,
    b.BuildingName,
    b.City,
    b.Region,
    b.FloorArea_m2,
    e.MonthStart,
    e.EnergyType,
    e.Consumption_kWh,
    e.Energy_Cost_GBP

FROM dbo.FactEnergyMonthly_Curated AS e

INNER JOIN dbo.DimBuilding AS b
    ON e.BuildingID = b.BuildingID;

-- Test referential integrity using LEFT JOIN
SELECT
    e.MeterID,
    e.BuildingID,
    e.MonthStart

FROM dbo.FactEnergyMonthly_Curated AS e

LEFT JOIN dbo.DimBuilding AS b
    ON e.BuildingID = b.BuildingID

WHERE b.BuildingID IS NULL;

-- Verify the joined record count

SELECT COUNT(*) AS JoinedRecords

FROM dbo.FactEnergyMonthly_Curated AS e

INNER JOIN dbo.DimBuilding AS b
    ON e.BuildingID = b.BuildingID;

-- Regional energy and expenditure analysis
WITH RegionalPerformance AS
(
    SELECT
        b.Region,
        SUM(e.Consumption_kWh) AS TotalConsumption,
        SUM(e.Energy_Cost_GBP) AS TotalExpenditure

    FROM dbo.FactEnergyMonthly_Curated AS e

    INNER JOIN dbo.DimBuilding AS b
        ON e.BuildingID = b.BuildingID

    GROUP BY b.Region
)

SELECT
    Region,

    TotalConsumption AS TotalConsumption_kWh,

    CAST(TotalExpenditure AS DECIMAL(19,2))
        AS TotalExpenditure_GBP,

    CAST(
        TotalExpenditure
        / NULLIF(TotalConsumption, 0)
        AS DECIMAL(10,4)
    ) AS WeightedTariff,

    CAST(
        100.0 * TotalExpenditure
        / NULLIF(SUM(TotalExpenditure) OVER (), 0)
        AS DECIMAL(10,2)
    ) AS ExpenditureContribution_pct

FROM RegionalPerformance

ORDER BY TotalExpenditure DESC;

/* Building Energy Performance Benchmarking */
WITH BuildingAnnual AS
(
    SELECT
        b.BuildingID,
        b.BuildingName,
        b.FloorArea_m2,

        SUM(e.Consumption_kWh)
            AS AnnualConsumption,

        SUM(e.Energy_Cost_GBP)
            AS AnnualExpenditure

    FROM dbo.FactEnergyMonthly_Curated AS e

    INNER JOIN dbo.DimBuilding AS b
        ON e.BuildingID = b.BuildingID

    WHERE e.MonthStart >= '20250101'
        AND e.MonthStart < '20260101'

    GROUP BY
        b.BuildingID,
        b.BuildingName,
        b.FloorArea_m2
),

Benchmarking AS
(
    SELECT
        *,

        AnnualConsumption
            / NULLIF(FloorArea_m2, 0) AS EUI,

        AnnualExpenditure
            / NULLIF(FloorArea_m2, 0) AS ECI,

        SUM(AnnualConsumption) OVER ()
            / NULLIF(SUM(FloorArea_m2) OVER (), 0)
            AS PortfolioEUI

    FROM BuildingAnnual
)

SELECT
    BuildingName,
    FloorArea_m2,
    AnnualConsumption,

    CAST(AnnualExpenditure AS DECIMAL(19,2))
        AS AnnualExpenditure_GBP,

    CAST(EUI AS DECIMAL(10,2))
        AS EUI_kWh_m2,

    CAST(ECI AS DECIMAL(10,2))
        AS ECI_GBP_m2,

    RANK() OVER (ORDER BY EUI ASC)
        AS EUI_Rank,

    RANK() OVER (ORDER BY ECI ASC)
        AS ECI_Rank,

    CAST(PortfolioEUI AS DECIMAL(10,2))
        AS PortfolioEUI,

    CAST(
        100.0 * (EUI - PortfolioEUI)
        / NULLIF(PortfolioEUI, 0)
        AS DECIMAL(10,2)
    ) AS EUI_Deviation_pct

FROM Benchmarking

ORDER BY EUI_Rank;

/* Final database relationship validation */

ALTER TABLE dbo.FactEnergyMonthly_Curated

WITH CHECK ADD CONSTRAINT FK_EnergyMonthly_DimBuilding

FOREIGN KEY (BuildingID)

REFERENCES dbo.DimBuilding (BuildingID);

-- Verify the foreign key
SELECT
    name AS ForeignKeyName,
    is_disabled,
    is_not_trusted

FROM sys.foreign_keys

WHERE parent_object_id =
    OBJECT_ID('dbo.FactEnergyMonthly_Curated');