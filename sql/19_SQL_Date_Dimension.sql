/* Advanced SQL Reporting and Power BI Integration */

USE EnergyAnalytics;
GO


CREATE TABLE dbo.DimDate
(
    DateKey DATE NOT NULL,

    CalendarYear SMALLINT NOT NULL,

    QuarterNumber TINYINT NOT NULL,

    MonthNumber TINYINT NOT NULL,

    MonthName NVARCHAR(20) NOT NULL,

    MonthStart DATE NOT NULL,

    YearMonth CHAR(7) NOT NULL,

    CONSTRAINT PK_DimDate
        PRIMARY KEY (DateKey)
);

-- Populate the date dimension using a recursive CTE

;WITH CalendarDates AS
(
    SELECT CAST('20230101' AS DATE)
        AS CalendarDate

    UNION ALL

    SELECT DATEADD(DAY, 1, CalendarDate)

    FROM CalendarDates

    WHERE CalendarDate < '20251231'
)

INSERT INTO dbo.DimDate
(
    DateKey,
    CalendarYear,
    QuarterNumber,
    MonthNumber,
    MonthName,
    MonthStart,
    YearMonth
)

SELECT

    CalendarDate,

    YEAR(CalendarDate),

    DATEPART(QUARTER, CalendarDate),

    MONTH(CalendarDate),

    DATENAME(MONTH, CalendarDate),

    DATEFROMPARTS(
        YEAR(CalendarDate),
        MONTH(CalendarDate),
        1
    ),

    CONVERT(CHAR(7), CalendarDate, 120)

FROM CalendarDates

OPTION (MAXRECURSION 0);


-- Validate the date dimension

SELECT
    COUNT(*) AS TotalDates,

    COUNT(DISTINCT DateKey) AS UniqueDates,

    COUNT(DISTINCT YearMonth) AS UniqueMonths,

    MIN(DateKey) AS StartDate,

    MAX(DateKey) AS EndDate

FROM dbo.DimDate;
