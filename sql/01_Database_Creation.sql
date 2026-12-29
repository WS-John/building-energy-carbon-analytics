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