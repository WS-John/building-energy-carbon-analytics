# Mevic Consultants | Project 01 – Building Energy & Carbon Analytics
## Phase 1: Data Quality and Weather Normalisation

**Author:** Winnie Schola John, BSc, MSc, AMEI, BREEAM AP  
**Role:** Energy, Sustainability & Data Analyst, Mevic Consultants  
**Project type:** Internal technical R&D case study using a fictional training dataset  
**Reporting period:** January 2023–December 2025

### Objective
Build a traceable, validated monthly energy dataset and assess the relationship between heating demand and natural gas consumption before developing portfolio energy, cost and carbon reporting.

### Workflow
1. Audit the raw meter-month records and preserve the source data.
2. Identify and remove an exact duplicate; retain the missing consumption until imputation has been evaluated.
3. Compare mean, interpolation, seasonal historical and HDD regression estimates. Retain the selected seasonal estimate and preserve original values and status.
4. Fit a historical linear gas/HDD regression using 35 actual observations; train a separate model on 2023–2024 (23 observations) and test the 12 months of 2025.
5. Validate the curated fact table: keys, data types, allowed categories, coverage and calculated costs.

### Verified results
| Metric | Result |
|---|---:|
| Raw records | 325 |
| Curated records | 324 |
| Numeric consumption completeness | 100% |
| Actual / estimated readings | 322 / 2 |
| Duplicate variable cost removed | £1,016.96 |
| Imputed gas reading / variable cost | 5,121.60 kWh / £391.80 |
| 2025 holdout RMSE | 597.31 kWh |
| 2025 holdout CV(RMSE) | 7.97% |
| 2025 holdout NMBE (actual − predicted) | −2.20% |
| 2025 holdout R² | 0.9646 |

### Tools and source
Excel: data quality rules, lookups, formulas, statistical regression and model diagnostics. Source workbook: `Project_01_Energy_Analytics_working_v04.xlsx`. The technical report contains a fuller evidence index and limitations. Excel workbook outputs were reviewed and key results independently recalculated; this was not a refresh of every Excel formula.

### Limitations
The property and energy data are synthetic. Variable energy cost is consumption multiplied by unit tariff, not an observed bill or realised saving. Model results apply to one fictional building and do not constitute professional savings verification. Estimated values are explicitly identified. No actual client, confidential information or real financial savings are represented.

### Roadmap
Phase 2: Excel portfolio KPIs and costs, consumption and EUI trends. Later phases: SQL Server analytics; Power Query and data modelling; Power BI and DAX; sustainability performance; reporting and recommendations. These are planned, not completed.

**Mevic Consultants** | [mevicconsultants.com](https://mevicconsultants.com)
## Phase 2 – Advanced Excel Energy Analytics & Executive Dashboard

**Status:** Completed analytical development

Developed an interactive Executive Energy Management Dashboard for Mevic Consultants, analysing five fictional commercial buildings, nine energy meters and 324 monthly energy records covering 2023–2025.

### Analytical techniques
- Data enrichment using XLOOKUP and SUMIFS
- Regional and building-level performance analysis
- Energy Use Intensity (EUI) and Energy Cost Intensity (ECI)
- Weighted energy tariff analysis
- Year-on-year performance analysis
- Three-factor cost variance decomposition
- Dynamic KPI calculations and executive dashboard reporting

### Key 2025 findings
- Annual energy consumption: 1,150,673.30 kWh
- Annual energy expenditure: £244,636.05
- Year-on-year consumption change: −2.80%
- Year-on-year expenditure change: −3.30%
- Portfolio EUI: 21.92 kWh/m²/year
- Portfolio ECI: £4.66/m²/year
- Electricity expenditure contribution: 89.11%

**Tools:** Microsoft Excel, PivotTables, advanced formulas, statistical modelling, data validation and interactive charts.

The project uses a synthetic dataset for technical research and professional portfolio development.

**Next phase:** SQL Server Energy Analytics.
