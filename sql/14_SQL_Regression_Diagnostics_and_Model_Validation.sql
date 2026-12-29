USE EnergyAnalytics;
GO

/* SQL Regression Diagnostics and Model Validation */

-- Separate training and testing observations
SELECT

    CASE
        WHEN MonthStart < '20250101'
        THEN 'Training'
        ELSE 'Testing'
    END AS DatasetType,

    COUNT(*) AS ValidObservations,

    MIN(MonthStart) AS EarliestMonth,

    MAX(MonthStart) AS LatestMonth

FROM dbo.vw_RiversideGasWeather

WHERE ModelEligible = 1

GROUP BY
    CASE
        WHEN MonthStart < '20250101'
        THEN 'Training'
        ELSE 'Testing'
    END;
GO
-- Create reusable regression model coefficients

CREATE OR ALTER VIEW dbo.vw_RiversideGasModelCoefficients
AS

WITH ModelSamples AS
(
    SELECT
        'FullHistory' AS ModelName,
        CAST(HeatingDegreeDays AS FLOAT) AS HDD,
        CAST(Consumption_kWh AS FLOAT) AS Gas

    FROM dbo.vw_RiversideGasWeather

    WHERE ModelEligible = 1

    UNION ALL

    SELECT
        'Training2023_2024',
        CAST(HeatingDegreeDays AS FLOAT),
        CAST(Consumption_kWh AS FLOAT)

    FROM dbo.vw_RiversideGasWeather

    WHERE ModelEligible = 1
        AND MonthStart < '20250101'
),

CentredObservations AS
(
    SELECT *,

        AVG(HDD) OVER
            (PARTITION BY ModelName) AS MeanHDD,

        AVG(Gas) OVER
            (PARTITION BY ModelName) AS MeanGas

    FROM ModelSamples
),

RegressionStats AS
(
    SELECT
        ModelName,

        COUNT(*) AS FitObservations,

        AVG(HDD) AS AverageHDD,

        AVG(Gas) AS AverageGas,

        SUM(POWER(HDD - MeanHDD, 2)) AS Sxx,

        SUM(POWER(Gas - MeanGas, 2)) AS Syy,

        SUM((HDD - MeanHDD) * (Gas - MeanGas))
            AS Sxy

    FROM CentredObservations

    GROUP BY ModelName
),

Coefficients AS
(
    SELECT *,

        Sxy / NULLIF(Sxx, 0) AS Slope,

        Sxy / NULLIF(SQRT(Sxx * Syy), 0)
            AS Correlation

    FROM RegressionStats
)

SELECT
    ModelName,
    FitObservations,
    AverageHDD,
    AverageGas,
    Slope,

    AverageGas - Slope * AverageHDD
        AS Intercept,

    Correlation,

    POWER(Correlation, 2) AS Fit_R_Squared

FROM Coefficients;
GO

-- Verify your model coefficients

SELECT *
FROM dbo.vw_RiversideGasModelCoefficients;
GO

-- Calculate predictions and residuals

CREATE OR ALTER VIEW dbo.vw_RiversideGasModelPredictions
AS

WITH Predictions AS
(
    SELECT

        m.ModelName,
        w.MonthStart,
        w.HeatingDegreeDays,

        CASE
            WHEN m.ModelName = 'FullHistory'
                THEN 'FullFit'

            WHEN w.MonthStart < '20250101'
                THEN 'Training'

            ELSE 'Testing'
        END AS EvaluationSet,

        CAST(w.Consumption_kWh AS FLOAT)
            AS ActualGas,

        m.Intercept
        + m.Slope * w.HeatingDegreeDays
            AS PredictedGas

    FROM dbo.vw_RiversideGasWeather AS w

    CROSS JOIN
        dbo.vw_RiversideGasModelCoefficients AS m

    WHERE w.ModelEligible = 1
),

Residuals AS
(
    SELECT *,

        ActualGas - PredictedGas AS Residual

    FROM Predictions
)

SELECT *,

    ABS(Residual) AS AbsoluteError,

    POWER(Residual, 2) AS SquaredError,

    100.0 * Residual
        / NULLIF(ActualGas, 0)
        AS PercentageError,

    100.0 * ABS(Residual)
        / NULLIF(ActualGas, 0)
        AS AbsolutePercentageError

FROM Residuals;
GO

-- Calculate regression performance metrics

;WITH EvaluationData AS
(
    SELECT *,

        AVG(ActualGas) OVER
        (
            PARTITION BY ModelName, EvaluationSet
        ) AS MeanActual

    FROM dbo.vw_RiversideGasModelPredictions
),

ModelMetrics AS
(
    SELECT
        ModelName,
        EvaluationSet,

        COUNT(*) AS N,

        AVG(ActualGas) AS AverageActual,

        AVG(PredictedGas) AS AveragePredicted,

        SUM(Residual) AS SumResiduals,

        AVG(AbsoluteError) AS MAE,

        SUM(SquaredError) AS SSE,

        AVG(SquaredError) AS MSE,

        AVG(AbsolutePercentageError) AS MAPE,

        MAX(AbsoluteError) AS MaximumAbsoluteError,

        SUM(POWER(ActualGas - MeanActual, 2))
            AS SST

    FROM EvaluationData

    GROUP BY
        ModelName,
        EvaluationSet
)

SELECT

    ModelName,
    EvaluationSet,
    N AS Observations,

    ROUND(AverageActual, 2) AS AverageActual_kWh,

    ROUND(AveragePredicted, 2)
        AS AveragePredicted_kWh,

    ROUND(MAE, 2) AS MAE_kWh,

    ROUND(MSE, 2) AS MSE,

    ROUND(SQRT(MSE), 2) AS RMSE_kWh,

    ROUND(
        100.0 * SQRT(MSE)
        / NULLIF(AverageActual, 0), 2
    ) AS CV_RMSE_pct,

    ROUND(MAPE, 2) AS MAPE_pct,

    ROUND(
        100.0 * SumResiduals
        / NULLIF(N * AverageActual, 0), 2
    ) AS NMBE_pct,

    ROUND(
        1.0 - SSE / NULLIF(SST, 0), 5
    ) AS R_Squared,

    ROUND(MaximumAbsoluteError, 2)
        AS MaximumAbsoluteError_kWh,

    ROUND(SumResiduals, 2) AS SumResiduals

FROM ModelMetrics

ORDER BY ModelName, EvaluationSet;

-- Adjusted regression error metrics

SELECT

    COUNT(*) AS ValidObservations,

    COUNT(*) - 2 AS DegreesOfFreedom,

    ROUND(
        SQRT(
            SUM(SquaredError)
            / NULLIF(COUNT(*) - 2, 0)
        ), 2
    ) AS AdjustedRMSE,

    ROUND(
        100.0 *
        SQRT(
            SUM(SquaredError)
            / NULLIF(COUNT(*) - 2, 0)
        )
        / NULLIF(AVG(ActualGas), 0), 2
    ) AS AdjustedCV_RMSE_pct,

    ROUND(
        100.0 * SUM(Residual)
        / NULLIF(
            (COUNT(*) - 2) * AVG(ActualGas), 0
        ), 2
    ) AS AdjustedNMBE_pct

FROM dbo.vw_RiversideGasModelPredictions

WHERE ModelName = 'FullHistory'
    AND EvaluationSet = 'FullFit';

 -- Identify the largest testing prediction error

SELECT TOP (1)

    MonthStart,
    HeatingDegreeDays,

    ROUND(ActualGas, 2) AS ActualGas_kWh,

    ROUND(PredictedGas, 2) AS PredictedGas_kWh,

    ROUND(Residual, 2) AS Residual_kWh,

    ROUND(AbsoluteError, 2) AS AbsoluteError_kWh,

    ROUND(AbsolutePercentageError, 2)
        AS AbsolutePercentageError

FROM dbo.vw_RiversideGasModelPredictions

WHERE ModelName = 'Training2023_2024'
    AND EvaluationSet = 'Testing'

ORDER BY AbsoluteError DESC, MonthStart;

-- Interactive energy prediction scenarion

DECLARE @ScenarioHDD FLOAT = 150;

SELECT
    ModelName,

    @ScenarioHDD AS ScenarioHDD,

    ROUND(Intercept, 2) AS EstimatedBaseload,

    ROUND(Slope * @ScenarioHDD, 2)
        AS WeatherDependentConsumption,

    ROUND(
        Intercept + Slope * @ScenarioHDD, 2
    ) AS PredictedConsumption_kWh

FROM dbo.vw_RiversideGasModelCoefficients

WHERE ModelName = 'Training2023_2024';