-- PROJECT 01: INTEGRATED BUILDING ENERGY ANALYTICS
-- Mevic Consultants
-- Analyst: Winnie Schola John
-- Phase 3: SQL Server Analytics

IF DB_ID(N'EnergyAnalytics') IS NULL
    EXEC(N'CREATE DATABASE EnergyAnalytics');
GO

USE EnergyAnalytics;
GO

SELECT DB_NAME() AS CurrentDatabase;

/*SQL View all records */
SELECT *
FROM dbo.stg_EnergyMonthly;

/*SQL Count the records */
SELECT COUNT(*) AS TotalRecords
FROM dbo.stg_EnergyMonthly;

/*SQL Identify the available energy types */
SELECT DISTINCT EnergyType
FROM dbo.stg_EnergyMonthly;

/* SQL Count records by data status */
SELECT
    DataStatus,
    COUNT(*) AS TotalRecords
FROM dbo.stg_EnergyMonthly
GROUP BY DataStatus;

/*SQL Identify missing consumption values */
SELECT *
FROM dbo.stg_EnergyMonthly
WHERE Consumption_kWh IS NULL
   OR LTRIM(RTRIM(Consumption_kWh)) = '';
