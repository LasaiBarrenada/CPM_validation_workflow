---
title: "Reproducible workflow for validating a clinical prediction model in accordance with TRIPOD+AI"
bibliography: reproducible.bib
csl: apa.csl
author:
  - name: Lasai Barreñada
    email: lasai.barrenadataleb@kuleuven.be
    orcid: 0000-0001-8020-0210
    affiliations:
      - ref: leu
      - ref: lut
    corresponding: true
  - name: Ewout W. Steyerberg
    orcid: 0000-0002-7787-0122
    affiliations:
      - ref: utch
  - name: Maarten van Smeden
    orcid: 0000-0002-5529-1541
    affiliations:
      - ref: utch
  - name: Ben Van Calster
    orcid: 0000-0003-1613-7450
    affiliations:
      - ref:  leu
      - ref: utch
      - ref: lut
  - name: Laure Wynants
    orcid: 0000-0002-3037-122X
    affiliations:
     - ref: leu
     - ref: maas
     - ref: lut      
affiliations:
  - id: leu
    name: KU Leuven, Department of Development and Regeneration
    city: Leuven
    country: Belgium
  - id: lut
    name: Leuven Unit For Health Technology Assessment Research (LUHTAR)
    city: Leuven
    country: Belgium
  - id: utch
    name: University Medical Center Utrecht, Julius Center for Health Sciences and Primary Care
    city: Utrecht
    country: Netherlands
  - id: maas
    name: Maastricht University, CAPHRI Care and Public Health Research Institute
    city: Maastricht
    country: Netherlands
article-type: "Tutorial / Software"
date: last-modified
params:
  data_path: "../process_data/intermediate_validation_results.csv"
  use_file_chooser: false
  validation_sample_size: null
  digits: 2
  font_size: 15
  threshold_min: 0.01
  threshold_max: 0.99
  threshold_step: 0.01
  generate_synthetic_data: true
  synthetic_replicates: 10
  synthetic_seed: 20261016
  sample_size_prevalence: null
  sample_size_cstatistic: null
lightbox: auto
keep-md: true
abstract: |
  Before a prediction model can be safely used in clinical practice, it requires external validation. However, external validation is often neglected, and when performed, key performance measures are frequently missing. To facilitate rigorous and accessible evaluation, we present a reproducible workflow and methodological guide for validating binary clinical prediction models. The workflow can be used in three ways depending on the user's preference: (1) as an interactive Shiny web application, (2) as an executable Quarto notebook (R and Python), and (3) as a version-controlled repository that allows contributions and extensions. The workflow accepts a dataset containing observed binary outcomes and model-predicted risks, performs automated input and sample size checks, and executes the four core validation pillars recommended in a recent overview: (1) visualization of estimated-risk distributions by outcome, (2) discrimination (AUROC), (3) calibration (flexible calibration plot), and (4) clinical utility (decision-curve analysis). The workflow exports summary tables and publication-ready figures. For settings where raw patient data cannot be shared due to privacy regulations, the workflow can also generate an illustrative synthetic dataset with the synthpop R package to replicate key validation statistics. The workflow is illustrated using the GUSTO-I trial and is designed in accordance with the TRIPOD+AI reporting guideline for external validation of clinical prediction models.
keywords:
  - clinical prediction models
  - external validation
  - calibration
  - decision curve analysis
  - reproducibility
format:
  html:
    theme: journal
    toc: true
    css: code-comparison.css
    number-sections: true
    format-links: [pdf]
    code-overflow: wrap
    embed-resources: true

  pdf:
    number-sections: true
    echo: false
    fig-pos: "H"
    tbl-pos: "H"
    template-partials:
      - partials/title.tex
      - partials/before-body.tex
    include-in-header:
      text: |
        \IfFileExists{orcidlink.sty}{\usepackage{orcidlink}}{\newcommand{\orcidlink}[1]{}}
        \usepackage{fvextra}
        \DefineVerbatimEnvironment{Highlighting}{Verbatim}{breaklines,breakanywhere,commandchars=\\\{\}}
        \RecustomVerbatimEnvironment{verbatim}{Verbatim}{breaklines,breakanywhere}
        \emergencystretch=3em
        \let\origunderscore\_
        \renewcommand{\_}{\origunderscore\allowbreak}

execute:
  echo: false
  warning: false
  cache: true
editor: 
  markdown: 
    wrap: sentence
---

## Introduction

Clinical prediction models are widely used tools in healthcare to estimate the probability of a specific outcome for an individual patient based on their characteristics [@steyerbergClinicalPredictionModels2019].
These models can inform clinical decision-making, guide treatment strategies, and improve patient outcomes.
However, before a prediction model can be safely implemented in clinical practice, it must undergo rigorous external validation to assess its performance in new, independent datasets [@rileyEvaluationClinicalPrediction2024a].
External validation is essential to assess whether the model's predictions are accurate and reliable across different populations and settings [@ramspekExternalValidationPrognostic2020].

Guidelines to conduct and report external validation of clinical prediction models have been published in the literature [@rileyEvaluationClinicalPrediction2024; @collinsTRIPOD+AIStatementUpdated2024].
These guidelines emphasize the importance of methodological rigor, transparency, and reproducibility in the validation process.
However, despite these recommendations, external validation is often neglected or inadequately reported in published studies.
Recent studies suggest that only 13% of published prediction models undergo external validation within five years of publication [@arshiExternalValidationImpact2025a], risking the adoption of models that underperform in real-world clinical care.
Moreover, comprehensive reviews demonstrate that numerous prediction models approved for clinical use lack any external validation evidence, and when validations are performed, reporting of essential performance measures remains incomplete [@mondalAvailabilityPerformanceEvidence2026; @mehtaEvaluatingTransparencyAI2025; @vanleeuwenArtificialIntelligenceRadiology2021].
Code sharing is equally scarce: according to a recent review, only 12% of studies developing or validating prediction models aligned with the TRIPOD+AI guidelines make reproducible code publicly available [@sounackAIassistedScopingReview2026].
This highlights the need for standardized, reproducible validation workflows that can be easily implemented across diverse clinical research teams.

The statistical evaluation of external validation results is uniform across binary prediction models, regardless of whether predicted risks originate from multivariable logistic regression, penalized regression (e.g., Lasso, Ridge), gradient-boosted decision trees (e.g., XGBoost), Random Forests, or any other analytical technique.
In every case, external validation fundamentally compares observed binary events against the model's prediction.

To support applied researchers and clinicians, we present an automated, reproducible validation workflow and methodological guide based on recent international performance evaluation guidance [@vancalsterEvaluationPerformanceMeasures2025a; @rileyEvaluationClinicalPrediction2024].

### TRIPOD+AI alignment and scope of the workflow

This workflow has been designed to be in accordance with the TRIPOD+AI reporting guideline for external validations [@collinsTRIPOD+AIStatementUpdated2024]. It specifically covers the reporting of sample size considerations (items 10 and 21), analytical methods (item 12),  open science (item 18, partially) and model performance (item 23). @tbl-tripod-scope presents TRIPOD+AI items covered by the workflow, with additional instructions for investigators to help with complete reporting. The table also includes items closely related to the workflow that are not automated and require investigator action. We want to highlight the importance of adequate reporting and recommend that investigators follow the TRIPOD+AI checklist fully and in detail.  

::: {style="font-size: 80%;"}
```{=latex}
\begingroup\footnotesize
```

| TRIPOD+AI Item | Validation Requirement | Covered by Workflow? | Investigator Action Required |
|:-----------------|:-----------------|:-----------------|:-----------------|
| **Items 10 & 21** | Sample size, required event counts & number of participants/events analysed | **Yes (Automated)** | Automated formal sample size calculation via `pmvalsampsize` [@rileyMinimumSampleSize2021a]; verifies whether dataset meets target precision for O/E ratio, calibration slope, and c-statistic. By default it uses the observed prevalence and c-statistic. |
| **Item 11** | Missing data handling | **No** | Report missingness per predictor and consider imputation *before* computing model predictions. When multiple imputation is used, performance should be calculated per imputation and combined using Rubin's rules. |
| **Items 12e & 23a (Metrics)** | Discrimination & calibration metrics with 95% CIs | **Yes (Automated)** | Interpret clinical implications of AUROC, calibration intercept, calibration slope, and O/E ratio (@fig-validation-panel and @tbl-performance-measures-extended). |
| **Items 12e & 23a (Utility)** | Clinical utility / Net Benefit | **Yes (Automated)** | Prespecify clinically meaningful decision thresholds for the target clinical intervention. |
| **Items 16, 20b & 20c** | Participant characteristics & case-mix comparison | **Partial (Validation table)** | Include predictor columns in the CSV to auto-generate @tbl-predictors; manually compare case-mix and event rate against the development study. |
| **Items 14 & 23a** | Subgroup & fairness analyses | **No (manual per subgroup)** | Run the workflow separately on prespecified demographic/clinical subgroups to evaluate performance on that subgroup. |
| **Items 12e & 23a (Plots)** | Risk distributions, calibration plots & decision curves | **Yes (Automated)** | Inspect the validation panel (@fig-validation-panel). |
| **Items 18c, 18e & 18f** | Protocol, data sharing (synthetic data), code sharing & DOIs | **Partial (Code & synthetic data)** | The workflow generates a reproducible suite to be shared with the published paper. |
| **TRIPOD-Cluster (Items 12d & 23b)** | Multicenter / clustered validation | **No** | Perform the validation by cluster and then combine the performance using adequate methods [@debrayFrameworkMetaanalysisPrediction2019; @wynantsRandomeffectsMetaanalysisClinical2018; @barrenadaClusteredFlexibleCalibration2026]. |

: Summary of selected TRIPOD+AI external validation items automated by the workflow versus those requiring separate investigator action {#tbl-tripod-scope}

```{=latex}
\endgroup
```
:::

### Accessibility and reproducibility

The workflow is intentionally designed to minimize technical barriers.
While full programmatic control is available via Quarto (including R and Python), users are not required to be advanced programmers to use the workflow.
The workflow is accessible in three complementary ways:

1.  *Interactive Web Application (ShinyApp):* An interactive CPM Validation Suite allowing clinicians to load their validation dataset (CSV, TSV, or RDS format), inspect all figures interactively, and download 300 DPI publication plots and summary tables without writing code (see Appendix @sec-app-shiny-guide for an interface walkthrough). The app is publicly accessible at <https://lasaibarrenada-cpm-validation-suite.share.connect.posit.cloud>. The app only requires a separate column of outcome data and estimated probabilities. Hence, the risk of leaking privacy-sensitive data is minimal.

2.  *Quarto Notebook:* A clean, downloadable notebook ([`notebook_validation.qmd`](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow/-/blob/main/notebook_validation.qmd)) that can be executed interactively with plain-language parameter options. We recommend that users download the whole repository to ensure all dependencies are available and to avoid potential issues with missing files or version mismatches.
3.  *Version-Controlled Repository:* A public repository (<https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow>; frozen release archived at <https://doi.org/10.5281/zenodo.24687918>) containing all source code of the manuscript, notebook and app, accessible without any login. Users can fork, clone, or directly download a ZIP archive of the repository without requiring Git installation (see Appendix @sec-app-repo-guide). The repository includes a `renv.lock` file to ensure consistent package versions across systems. We welcome community contributions, bug reports, and feature requests via the repository's issue tracker.

## Before starting

Several guidelines emphasize methodological rigor to avoid biased or misleading performance estimates [@moonsPROBAST+AIUpdatedQuality2025]. This workflow follows the TRIPOD+AI reporting guideline for external validation studies [@collinsTRIPOD+AIStatementUpdated2024], which includes all items mentioned in @tbl-tripod-scope as well as additional items relevant for external validation in the complete checklist. Before you evaluate your model's performance on new data, we recommend the following preparatory steps:

### Pre-specify the Statistical Analysis Plan (SAP)

Prepare a Statistical Analysis Plan (SAP) outlining the validation objectives, methods, and performance measures [@lakensBenefitsPreregistrationRegistered2024].
The SAP should be finalised prior to data collection or, for retrospective validations, before data extraction (and in any case before the results are known), so that analytical choices cannot be influenced by the findings.
To guarantee rigorous methodology, register the SAP in a public repository (e.g. the Open Science Framework or Zenodo).

### Define the Target Population and Setting

Review the development publication to identify the intended clinical context and target population for which the model was developed. Define your validation cohort precisely through inclusion and exclusion criteria, and explicitly describe how (and why) it may differ from the development population. A validation cohort does not need to match the development population; in fact, testing in different populations is often the goal of external validation. The key is to clearly define what population your validation represents and intentionally choose a design that addresses your validation question.

The aim of validation also determines the design: validation can focus on temporal generalizability (does the model work at a later time?), geographical or domain generalizability (does it work in a different setting or patient population?), or both. Each design answers different questions and requires different validation data [@dehondPerspectivesValidationClinical2023]. If your validation cohort is intentionally different from development (e.g., to test generalizability), report model performance for the overall population and, if relevant, for clinically meaningful subgroups.

### Check Predictor and Outcome definitions

Verify that your dataset contains the same predictors and outcome definitions as the original model.
If there are differences, document them and consider their potential impact on model performance.
If necessary, harmonize variable definitions to align with the original model's specifications (e.g. recoding variables to match the original scale or units).

### Ensure Sufficient Sample Size and Event Counts

Adequate sample size is critical to achieve acceptable precision for key validation performance measures (such as the c-statistic, calibration slope, and calibration intercept).
Historical rules of thumb include minimums like 100 events and 100 non-events. Such rules are insufficient for rigorous validation [@rileyMinimumSampleSize2021a; @rileyEvaluationClinicalPrediction2024a].
Instead, modern methodological standards require sample size to be formally calculated to ensure acceptable precision, assurance or expected value for decision making [@rileyMinimumSampleSize2021a; @sadatsafaviBayesianSampleSize2026a]. This workflow uses Riley's method as implemented in the `pmvalsampsize` R package to ensure target 95% confidence interval width across three core criteria: (1) precise estimation of the Observed/Expected (O/E) ratio, (2) precise estimation of the calibration slope, and (3) precise estimation of the concordance index / AUROC [@rileyMinimumSampleSize2021a].
Based on the validation dataset's observed outcome prevalence and estimated c-statistic (or user-prespecified anticipated values via document parameters or application controls), along with the linear predictor distribution, the workflow automatically calculates the required minimum sample size and event count across all three criteria, and flags potential sample size shortfalls.
When evaluated using the cohort's own observed prevalence and c-statistic by default, this serves as a post-hoc check of whether achieved precision meets the target interval widths rather than a prospective sample size calculation.
If the sample size is inadequate, investigators should consider multicenter data pooling or delaying validation until sufficient events accrue.

### Transparently Address Missing Data

In complete datasets, external validation requires only pairs of observed binary outcomes and model-predicted risks.
However, clinical validation cohorts frequently contain missing values in predictor variables.
Investigators must decide how missing data will be addressed before generating estimated probabilities, and this decision should align with how missing data will be handled during clinical deployment.

If the model is intended for use in settings where missing predictor data will be imputed (e.g., through prior imputation or by deployment algorithms), then validation should reflect this by imputing missing data and validating across imputed datasets. If the model assumes complete data at deployment (with missing cases excluded in practice), then complete-case analysis in the validation cohort is appropriate, though this should be clearly documented and the extent of missingness reported. Each approach has different implications: imputation preserves sample size but introduces modeling assumptions, while complete-case analysis avoids imputation assumptions but can result in substantial loss of statistical precision and potential selection bias if missingness is not random [@steyerbergClinicalPredictionModels2019].

When imputation is chosen, the imputation model should include all predictors, the validation outcome, and any relevant auxiliary variables [@siskImputationMissingIndicators2023]. Once predictions are calculated across imputed datasets, performance metrics can be pooled across imputations. The workflow does not currently support multiple imputation and expects preprocessed, complete estimated probabilities in a single dataset; investigators must transparently document the extent of missingness, their approach to missing data, and the rationale for their chosen strategy in their validation report (TRIPOD+AI Item 11).

### Extract the Complete Original Model Specification

External validation requires correct calculation of the model predictions.
Consult the original publication for the full regression equation or model architecture, extracting all predictor variables, exact coefficients or weights, the model intercept or baseline hazard rates, and any variable transformations.
For proprietary or incompletely disclosed models, request the full specification from the original authors or use safe validation environments such as the `evaluatr` R package where the evaluator can obtain model probabilities without accessing the model coefficients [@ensorSystemIndependentEvaluation2026a].
If the model is only available as a web calculator or app, it can be used to obtain the predictions, but make sure that these are calculated correctly and that the process is documented and reproducible.




## Starting the validation {#starting-the-validation}

Once study preparation, predictor harmonization, and missing data handling are complete, the investigator prepares an analysis-ready dataset containing participant records and model predictions.
To protect data provenance, raw source files should never be edited manually; rather, data cleaning, imputation, predictor transformations, and model risk estimation should be executed via a documented, reproducible preprocessing script.

This workflow requires an analysis-ready dataset (currently `.csv`, `.tsv` or `.rds` supported) containing one row per participant and at least two core columns: an observed binary outcome (coded 0/1) and an estimated probability (between 0 and 1).
Estimated probabilities of exactly 0 or 1, which can occur when there is perfect separation, are moved slightly inwards (to the interval \[0.0001, 0.9999\]) so that their logit can be computed; values outside \[0, 1\] and outcomes not coded 0/1 stop the analysis with an error.
External validation can also include information about subgroups or clusters (e.g. different hospitals in a multicenter study), but the workflow does not automatically deal with subgroups and the user needs to input the filtered dataset instead.

## Illustrative case study

This section is not part of the validation itself but serves as an illustrative example to guide researchers on how to apply the workflow to a real clinical dataset.

### GUSTO-I trial

We will use the clinical prediction model and validation setup described by @rileyEvaluationClinicalPrediction2024.
The case study is based on the well-known GUSTO-I (Global Utilization of Streptokinase and Tissue Plasminogen Activator for Occluded Coronary Arteries) trial, which evaluated thrombolytic treatment strategies in 40,830 patients with acute myocardial infarction [@steyerbergClinicalPredictionModels2019; @rileyEvaluationClinicalPrediction2024; @steyerbergPrognosticModelingLogistic2001a; @steyerbergValidationUpdatingPredictive2004a].

The clinical outcome is all-cause mortality at 30 days (`day30`).
Following @rileyEvaluationClinicalPrediction2024, a multivariable logistic regression prediction model was developed using participants enrolled in the US West region ($N = 2,188$; 135 deaths, event rate 6.2%).
The model specifies eight baseline clinical predictors across 10 parameter estimates:

1.  **Age:** continuous in years, entered as a centered cubic polynomial: $((age / 10)^3 - 221.10694)$
2.  **Sex:** binary (female vs. male)
3.  **Hypertension (`htn`):** binary (history of hypertension: yes vs. no)
4.  **Killip class:** 4-level categorical indicator of heart failure severity (class I \[reference\], II, III, or IV)
5.  **Hypotension (`hyp`):** binary (systolic blood pressure $< 90\text{ mmHg}$: yes vs. no)
6.  **Tachycardia (`hrt`):** binary (heart rate $> 100\text{ beats/min}$: yes vs. no)
7.  **Previous myocardial infarction (`pmi`):** binary (yes vs. no)
8.  **ST-segment elevation leads (`ste`):** continuous count of ECG leads with ST elevation, centered at 3.99954: $(ste - 3.99954)$

External validation is conducted in the remaining $N = 38,642$ patients from all other trial regions (2,716 deaths, observed event rate 7.0%).
In accordance with TRIPOD+AI Item 20b, participant baseline characteristics for the external validation cohort are reported in @tbl-predictors, stratified by 30-day mortality status. The workflow automatically generates a similar table for any predictor columns in the validation dataset, allowing users to compare the case-mix with the development cohort. If only outcome and probability columns are provided, the workflow skips the characteristics table but still performs the full validation analysis and generates all figures and performance metrics.
This validation mimics that presented in @rileyEvaluationClinicalPrediction2024.


::: {.cell}

:::


### Data import and checks

The researcher imports the validation dataset, and the workflow automatically checks, before any analysis, whether the outcome and estimated probability columns are present and whether there are missing or invalid values.
Rows with such values are excluded, and the user is warned that imputation should be considered.
Estimated probabilities of exactly 0 or 1 are bounded away from these values so that their logit can be computed for the calibration analysis.
Sample size adequacy is formally evaluated across O/E, calibration slope, and c-statistic precision criteria using the `pmvalsampsize` R package [@rileyMinimumSampleSize2021a].



::: {.cell}

:::



::: {.cell}

:::



::: {#tbl-predictors .cell tbl-cap='Distribution of clinical predictors in the GUSTO-I external validation dataset'}
::: {.cell-output-display}

```{=html}
<div id="riecyklyst" style="padding-left:0px;padding-right:0px;padding-top:10px;padding-bottom:10px;overflow-x:auto;overflow-y:auto;width:auto;height:auto;">
<style>#riecyklyst table {
  font-family: system-ui, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif, 'Apple Color Emoji', 'Segoe UI Emoji', 'Segoe UI Symbol', 'Noto Color Emoji';
  -webkit-font-smoothing: antialiased;
  -moz-osx-font-smoothing: grayscale;
}

#riecyklyst thead, #riecyklyst tbody, #riecyklyst tfoot, #riecyklyst tr, #riecyklyst td, #riecyklyst th {
  border-style: none;
}

#riecyklyst p {
  margin: 0;
  padding: 0;
}

#riecyklyst .gt_table {
  display: table;
  border-collapse: collapse;
  line-height: normal;
  margin-left: auto;
  margin-right: auto;
  color: #333333;
  font-size: 16px;
  font-weight: normal;
  font-style: normal;
  background-color: #FFFFFF;
  width: auto;
  border-top-style: solid;
  border-top-width: 2px;
  border-top-color: #A8A8A8;
  border-right-style: none;
  border-right-width: 2px;
  border-right-color: #D3D3D3;
  border-bottom-style: solid;
  border-bottom-width: 2px;
  border-bottom-color: #A8A8A8;
  border-left-style: none;
  border-left-width: 2px;
  border-left-color: #D3D3D3;
}

#riecyklyst .gt_caption {
  padding-top: 4px;
  padding-bottom: 4px;
}

#riecyklyst .gt_title {
  color: #333333;
  font-size: 125%;
  font-weight: initial;
  padding-top: 4px;
  padding-bottom: 4px;
  padding-left: 5px;
  padding-right: 5px;
  border-bottom-color: #FFFFFF;
  border-bottom-width: 0;
}

#riecyklyst .gt_subtitle {
  color: #333333;
  font-size: 85%;
  font-weight: initial;
  padding-top: 3px;
  padding-bottom: 5px;
  padding-left: 5px;
  padding-right: 5px;
  border-top-color: #FFFFFF;
  border-top-width: 0;
}

#riecyklyst .gt_heading {
  background-color: #FFFFFF;
  text-align: center;
  border-bottom-color: #FFFFFF;
  border-left-style: none;
  border-left-width: 1px;
  border-left-color: #D3D3D3;
  border-right-style: none;
  border-right-width: 1px;
  border-right-color: #D3D3D3;
}

#riecyklyst .gt_bottom_border {
  border-bottom-style: solid;
  border-bottom-width: 2px;
  border-bottom-color: #D3D3D3;
}

#riecyklyst .gt_col_headings {
  border-top-style: solid;
  border-top-width: 2px;
  border-top-color: #D3D3D3;
  border-bottom-style: solid;
  border-bottom-width: 2px;
  border-bottom-color: #D3D3D3;
  border-left-style: none;
  border-left-width: 1px;
  border-left-color: #D3D3D3;
  border-right-style: none;
  border-right-width: 1px;
  border-right-color: #D3D3D3;
}

#riecyklyst .gt_col_heading {
  color: #333333;
  background-color: #FFFFFF;
  font-size: 100%;
  font-weight: normal;
  text-transform: inherit;
  border-left-style: none;
  border-left-width: 1px;
  border-left-color: #D3D3D3;
  border-right-style: none;
  border-right-width: 1px;
  border-right-color: #D3D3D3;
  vertical-align: bottom;
  padding-top: 5px;
  padding-bottom: 6px;
  padding-left: 5px;
  padding-right: 5px;
  overflow-x: hidden;
}

#riecyklyst .gt_column_spanner_outer {
  color: #333333;
  background-color: #FFFFFF;
  font-size: 100%;
  font-weight: normal;
  text-transform: inherit;
  padding-top: 0;
  padding-bottom: 0;
  padding-left: 4px;
  padding-right: 4px;
}

#riecyklyst .gt_column_spanner_outer:first-child {
  padding-left: 0;
}

#riecyklyst .gt_column_spanner_outer:last-child {
  padding-right: 0;
}

#riecyklyst .gt_column_spanner {
  border-bottom-style: solid;
  border-bottom-width: 2px;
  border-bottom-color: #D3D3D3;
  vertical-align: bottom;
  padding-top: 5px;
  padding-bottom: 5px;
  overflow-x: hidden;
  display: inline-block;
  width: 100%;
}

#riecyklyst .gt_spanner_row {
  border-bottom-style: hidden;
}

#riecyklyst .gt_group_heading {
  padding-top: 8px;
  padding-bottom: 8px;
  padding-left: 5px;
  padding-right: 5px;
  color: #333333;
  background-color: #FFFFFF;
  font-size: 100%;
  font-weight: initial;
  text-transform: inherit;
  border-top-style: solid;
  border-top-width: 2px;
  border-top-color: #D3D3D3;
  border-bottom-style: solid;
  border-bottom-width: 2px;
  border-bottom-color: #D3D3D3;
  border-left-style: none;
  border-left-width: 1px;
  border-left-color: #D3D3D3;
  border-right-style: none;
  border-right-width: 1px;
  border-right-color: #D3D3D3;
  vertical-align: middle;
  text-align: left;
}

#riecyklyst .gt_empty_group_heading {
  padding: 0.5px;
  color: #333333;
  background-color: #FFFFFF;
  font-size: 100%;
  font-weight: initial;
  border-top-style: solid;
  border-top-width: 2px;
  border-top-color: #D3D3D3;
  border-bottom-style: solid;
  border-bottom-width: 2px;
  border-bottom-color: #D3D3D3;
  vertical-align: middle;
}

#riecyklyst .gt_from_md > :first-child {
  margin-top: 0;
}

#riecyklyst .gt_from_md > :last-child {
  margin-bottom: 0;
}

#riecyklyst .gt_row {
  padding-top: 8px;
  padding-bottom: 8px;
  padding-left: 5px;
  padding-right: 5px;
  margin: 10px;
  border-top-style: solid;
  border-top-width: 1px;
  border-top-color: #D3D3D3;
  border-left-style: none;
  border-left-width: 1px;
  border-left-color: #D3D3D3;
  border-right-style: none;
  border-right-width: 1px;
  border-right-color: #D3D3D3;
  vertical-align: middle;
  overflow-x: hidden;
}

#riecyklyst .gt_stub {
  color: #333333;
  background-color: #FFFFFF;
  font-size: 100%;
  font-weight: initial;
  text-transform: inherit;
  border-right-style: solid;
  border-right-width: 2px;
  border-right-color: #D3D3D3;
  padding-left: 5px;
  padding-right: 5px;
}

#riecyklyst .gt_stub_row_group {
  color: #333333;
  background-color: #FFFFFF;
  font-size: 100%;
  font-weight: initial;
  text-transform: inherit;
  border-right-style: solid;
  border-right-width: 2px;
  border-right-color: #D3D3D3;
  padding-left: 5px;
  padding-right: 5px;
  vertical-align: top;
}

#riecyklyst .gt_row_group_first td {
  border-top-width: 2px;
}

#riecyklyst .gt_row_group_first th {
  border-top-width: 2px;
}

#riecyklyst .gt_summary_row {
  color: #333333;
  background-color: #FFFFFF;
  text-transform: inherit;
  padding-top: 8px;
  padding-bottom: 8px;
  padding-left: 5px;
  padding-right: 5px;
}

#riecyklyst .gt_first_summary_row {
  border-top-style: solid;
  border-top-color: #D3D3D3;
}

#riecyklyst .gt_first_summary_row.thick {
  border-top-width: 2px;
}

#riecyklyst .gt_last_summary_row {
  padding-top: 8px;
  padding-bottom: 8px;
  padding-left: 5px;
  padding-right: 5px;
  border-bottom-style: solid;
  border-bottom-width: 2px;
  border-bottom-color: #D3D3D3;
}

#riecyklyst .gt_grand_summary_row {
  color: #333333;
  background-color: #FFFFFF;
  text-transform: inherit;
  padding-top: 8px;
  padding-bottom: 8px;
  padding-left: 5px;
  padding-right: 5px;
}

#riecyklyst .gt_first_grand_summary_row {
  padding-top: 8px;
  padding-bottom: 8px;
  padding-left: 5px;
  padding-right: 5px;
  border-top-style: double;
  border-top-width: 6px;
  border-top-color: #D3D3D3;
}

#riecyklyst .gt_last_grand_summary_row_top {
  padding-top: 8px;
  padding-bottom: 8px;
  padding-left: 5px;
  padding-right: 5px;
  border-bottom-style: double;
  border-bottom-width: 6px;
  border-bottom-color: #D3D3D3;
}

#riecyklyst .gt_striped {
  background-color: rgba(128, 128, 128, 0.05);
}

#riecyklyst .gt_table_body {
  border-top-style: solid;
  border-top-width: 2px;
  border-top-color: #D3D3D3;
  border-bottom-style: solid;
  border-bottom-width: 2px;
  border-bottom-color: #D3D3D3;
}

#riecyklyst .gt_footnotes {
  color: #333333;
  background-color: #FFFFFF;
  border-bottom-style: none;
  border-bottom-width: 2px;
  border-bottom-color: #D3D3D3;
  border-left-style: none;
  border-left-width: 2px;
  border-left-color: #D3D3D3;
  border-right-style: none;
  border-right-width: 2px;
  border-right-color: #D3D3D3;
}

#riecyklyst .gt_footnote {
  margin: 0px;
  font-size: 90%;
  padding-top: 4px;
  padding-bottom: 4px;
  padding-left: 5px;
  padding-right: 5px;
}

#riecyklyst .gt_sourcenotes {
  color: #333333;
  background-color: #FFFFFF;
  border-bottom-style: none;
  border-bottom-width: 2px;
  border-bottom-color: #D3D3D3;
  border-left-style: none;
  border-left-width: 2px;
  border-left-color: #D3D3D3;
  border-right-style: none;
  border-right-width: 2px;
  border-right-color: #D3D3D3;
}

#riecyklyst .gt_sourcenote {
  font-size: 90%;
  padding-top: 4px;
  padding-bottom: 4px;
  padding-left: 5px;
  padding-right: 5px;
}

#riecyklyst .gt_left {
  text-align: left;
}

#riecyklyst .gt_center {
  text-align: center;
}

#riecyklyst .gt_right {
  text-align: right;
  font-variant-numeric: tabular-nums;
}

#riecyklyst .gt_font_normal {
  font-weight: normal;
}

#riecyklyst .gt_font_bold {
  font-weight: bold;
}

#riecyklyst .gt_font_italic {
  font-style: italic;
}

#riecyklyst .gt_super {
  font-size: 65%;
}

#riecyklyst .gt_footnote_marks {
  font-size: 75%;
  vertical-align: 0.4em;
  position: initial;
}

#riecyklyst .gt_asterisk {
  font-size: 100%;
  vertical-align: 0;
}

#riecyklyst .gt_indent_1 {
  text-indent: 5px;
}

#riecyklyst .gt_indent_2 {
  text-indent: 10px;
}

#riecyklyst .gt_indent_3 {
  text-indent: 15px;
}

#riecyklyst .gt_indent_4 {
  text-indent: 20px;
}

#riecyklyst .gt_indent_5 {
  text-indent: 25px;
}

#riecyklyst .katex-display {
  display: inline-flex !important;
  margin-bottom: 0.75em !important;
}

#riecyklyst div.Reactable > div.rt-table > div.rt-thead > div.rt-tr.rt-tr-group-header > div.rt-th-group:after {
  height: 0px !important;
}
</style>
<table class="gt_table" data-quarto-disable-processing="false" data-quarto-bootstrap="false">
  <thead>
    <tr class="gt_col_headings">
      <th class="gt_col_heading gt_columns_bottom_border gt_left" rowspan="1" colspan="1" scope="col" id="label"><span data-qmd-base64="KipDaGFyYWN0ZXJpc3RpYyoq"><span class='gt_from_md'><strong>Characteristic</strong></span></span></th>
      <th class="gt_col_heading gt_columns_bottom_border gt_center" rowspan="1" colspan="1" scope="col" id="stat_0"><span data-qmd-base64="KipPdmVyYWxsKiogIApOID0gMzgsNjQy"><span class='gt_from_md'><strong>Overall</strong><br />
N = 38,642</span></span><span class="gt_footnote_marks" style="white-space:nowrap;font-style:italic;font-weight:normal;line-height:0;"><sup>1</sup></span></th>
      <th class="gt_col_heading gt_columns_bottom_border gt_center" rowspan="1" colspan="1" scope="col" id="stat_1"><span data-qmd-base64="KipTdXJ2aXZlZCAoMzAgZGF5cykqKiAgCk4gPSAzNSw5MjY="><span class='gt_from_md'><strong>Survived (30 days)</strong><br />
N = 35,926</span></span><span class="gt_footnote_marks" style="white-space:nowrap;font-style:italic;font-weight:normal;line-height:0;"><sup>1</sup></span></th>
      <th class="gt_col_heading gt_columns_bottom_border gt_center" rowspan="1" colspan="1" scope="col" id="stat_2"><span data-qmd-base64="KipEaWVkICgzMCBkYXlzKSoqICAKTiA9IDIsNzE2"><span class='gt_from_md'><strong>Died (30 days)</strong><br />
N = 2,716</span></span><span class="gt_footnote_marks" style="white-space:nowrap;font-style:italic;font-weight:normal;line-height:0;"><sup>1</sup></span></th>
    </tr>
  </thead>
  <tbody class="gt_table_body">
    <tr><td headers="label" class="gt_row gt_left" style="font-weight: bold;">Age (years)</td>
<td headers="stat_0" class="gt_row gt_center">62 (52, 70) [19, 110]</td>
<td headers="stat_1" class="gt_row gt_center">61 (52, 69) [19, 110]</td>
<td headers="stat_2" class="gt_row gt_center">72 (64, 78) [30, 108]</td></tr>
    <tr><td headers="label" class="gt_row gt_left" style="font-weight: bold;">Sex</td>
<td headers="stat_0" class="gt_row gt_center"><br /></td>
<td headers="stat_1" class="gt_row gt_center"><br /></td>
<td headers="stat_2" class="gt_row gt_center"><br /></td></tr>
    <tr><td headers="label" class="gt_row gt_left">    Male</td>
<td headers="stat_0" class="gt_row gt_center">28,908 (75%)</td>
<td headers="stat_1" class="gt_row gt_center">27,292 (76%)</td>
<td headers="stat_2" class="gt_row gt_center">1,616 (59%)</td></tr>
    <tr><td headers="label" class="gt_row gt_left">    Female</td>
<td headers="stat_0" class="gt_row gt_center">9,734 (25%)</td>
<td headers="stat_1" class="gt_row gt_center">8,634 (24%)</td>
<td headers="stat_2" class="gt_row gt_center">1,100 (41%)</td></tr>
    <tr><td headers="label" class="gt_row gt_left" style="font-weight: bold;">Hypertension</td>
<td headers="stat_0" class="gt_row gt_center">14,637 (38%)</td>
<td headers="stat_1" class="gt_row gt_center">13,360 (37%)</td>
<td headers="stat_2" class="gt_row gt_center">1,277 (47%)</td></tr>
    <tr><td headers="label" class="gt_row gt_left" style="font-weight: bold;">Killip class</td>
<td headers="stat_0" class="gt_row gt_center"><br /></td>
<td headers="stat_1" class="gt_row gt_center"><br /></td>
<td headers="stat_2" class="gt_row gt_center"><br /></td></tr>
    <tr><td headers="label" class="gt_row gt_left">    I</td>
<td headers="stat_0" class="gt_row gt_center">32,881 (85%)</td>
<td headers="stat_1" class="gt_row gt_center">31,197 (87%)</td>
<td headers="stat_2" class="gt_row gt_center">1,684 (62%)</td></tr>
    <tr><td headers="label" class="gt_row gt_left">    II</td>
<td headers="stat_0" class="gt_row gt_center">4,929 (13%)</td>
<td headers="stat_1" class="gt_row gt_center">4,242 (12%)</td>
<td headers="stat_2" class="gt_row gt_center">687 (25%)</td></tr>
    <tr><td headers="label" class="gt_row gt_left">    III</td>
<td headers="stat_0" class="gt_row gt_center">532 (1.4%)</td>
<td headers="stat_1" class="gt_row gt_center">361 (1.0%)</td>
<td headers="stat_2" class="gt_row gt_center">171 (6.3%)</td></tr>
    <tr><td headers="label" class="gt_row gt_left">    IV</td>
<td headers="stat_0" class="gt_row gt_center">300 (0.8%)</td>
<td headers="stat_1" class="gt_row gt_center">126 (0.4%)</td>
<td headers="stat_2" class="gt_row gt_center">174 (6.4%)</td></tr>
    <tr><td headers="label" class="gt_row gt_left" style="font-weight: bold;">Hypotension</td>
<td headers="stat_0" class="gt_row gt_center">3,167 (8.2%)</td>
<td headers="stat_1" class="gt_row gt_center">2,590 (7.2%)</td>
<td headers="stat_2" class="gt_row gt_center">577 (21%)</td></tr>
    <tr><td headers="label" class="gt_row gt_left" style="font-weight: bold;">Tachycardia (heart rate &gt; 100 bpm)</td>
<td headers="stat_0" class="gt_row gt_center">12,664 (33%)</td>
<td headers="stat_1" class="gt_row gt_center">11,354 (32%)</td>
<td headers="stat_2" class="gt_row gt_center">1,310 (48%)</td></tr>
    <tr><td headers="label" class="gt_row gt_left" style="font-weight: bold;">Previous myocardial infarction</td>
<td headers="stat_0" class="gt_row gt_center">6,351 (16%)</td>
<td headers="stat_1" class="gt_row gt_center">5,585 (16%)</td>
<td headers="stat_2" class="gt_row gt_center">766 (28%)</td></tr>
    <tr><td headers="label" class="gt_row gt_left" style="font-weight: bold;">Number of leads with ST elevation</td>
<td headers="stat_0" class="gt_row gt_center">4 (3, 6) [0, 11]</td>
<td headers="stat_1" class="gt_row gt_center">4 (3, 5) [0, 11]</td>
<td headers="stat_2" class="gt_row gt_center">5 (3, 6) [0, 10]</td></tr>
  </tbody>
  <tfoot>
    <tr class="gt_footnotes">
      <td class="gt_footnote" colspan="4"><span class="gt_footnote_marks" style="white-space:nowrap;font-style:italic;font-weight:normal;line-height:0;"><sup>1</sup></span> <span data-qmd-base64="TWVkaWFuIChRMSwgUTMpIFtNaW4sIE1heF07IG4gKCUp"><span class='gt_from_md'>Median (Q1, Q3) [Min, Max]; n (%)</span></span></td>
    </tr>
  </tfoot>
</table>
</div>
```

:::
:::

<!-- 
:::{ .callout-note title= "Tables and figures are automatically generated" }

All tables and figures used in this manuscript are automatically generated when the user runs the workflow. When rendering this document or the Quarto notebook, subfolders named `data`, `figures`, and `tables` are created inside the reproducibility bundle (`manuscript_reproducible/` or `validation_reproducible/`) to store the results, and the Shiny web application allows downloading the entire bundle as a `.zip` archive. In addition, the workflow saves the observed outcomes and estimated risks in `data/validation_predictions_used.csv` and, when enabled, the illustrative synthetic dataset in `data/synthetic_validation_data.csv`.

::: -->


## The four key performance measures


The four key performance measures used in this workflow follow the recommendations of @vancalsterEvaluationPerformanceMeasures2025a, who reviewed commonly used performance measures and recommended a small set of measures and plots as key results:

1.  **Distribution of estimated risks**: The overall performance of the model can be visualized with risk distribution plots by outcome category. According to @vancalsterEvaluationPerformanceMeasures2025a, the distribution of estimated risks by outcome reflects both discrimination and calibration, so a separate summary metric for overall performance (e.g., the Brier score, reported in Appendix @tbl-performance-measures-extended) is not considered essential.
2.  **Discrimination**: The ability of the model to distinguish between participants with and without the outcome. This is quantified using the area under the receiver operating characteristic curve (AUROC).
3.  **Calibration**: The agreement between the estimated probabilities and the actual outcomes. This is best assessed through flexible calibration plots.
4.  **Clinical Utility**: The practical value of the model in clinical decision-making. This can be examined using decision-curve analysis across clinically relevant probability thresholds.


Additional performance measures can be considered depending on the context and requirements of the validation study. These four measures are also the key output of the workflow that is summarised in the **validation panel** (@fig-validation-panel). This panel contains all necessary information to assess the model's performance and is suitable for inclusion in a manuscript or report. The workflow also provides each element of the validation panel as a separate figure.  

![Validation panel for the GUSTO-I prediction model, integrating (A) flexible calibration curve with 95% confidence interval and histograms of estimated risks by 30-day mortality outcome, (B) decision curve analysis across decision thresholds, and key performance metrics summary table (below).](manuscript_reproducible/figures/validation_panel.png){#fig-validation-panel fig-alt="Validation panel with panel A showing a flexible calibration curve above mirrored histograms of estimated risk by outcome, panel B showing decision curves for the model, treat all and treat none, and a summary table of AUROC and net benefit." fig-pos="!t" width="100%"}

The next sections describe the four key performance measures in detail, including the underlying calculations and basic interpretation. We include in the appendix the results of all validation metrics that are not essential but informative according to @vancalsterEvaluationPerformanceMeasures2025a (@tbl-performance-measures-extended).



### Distribution of estimated risks

Before summarising discrimination, we inspect histograms per outcome or side-by-side violin plots of estimated risk by outcome.
The distribution of estimated risks by observed outcome is displayed in the validation panel (@fig-validation-panel, Panel A, bottom tier).

Higher levels of discrimination are reflected by separation between these distributions, although the degree of overlap should be interpreted alongside the AUROC and calibration results.


::: {.cell}

:::


### Discrimination

Discrimination is assessed with the c-statistic (concordance index), which for a binary outcome is the area under the receiver operating characteristic curve (AUROC) [@verbakelROCCurvesClinical2020a].
We refer to it as the AUROC, accompanied by a 95% confidence interval (see @newcombeConfidenceIntervalsEffect2006b for different methods to calculate the confidence interval); here we use a logit-based confidence interval, in which the AUROC is logit-transformed, its standard error is obtained by the delta method, and the limits are back-transformed so that they remain within 0 and 1.


::: {.cell}

:::


The AUROC here is interpreted as the probability that a randomly selected participant with the outcome has a higher estimated risk than a randomly selected participant without the outcome.
An AUROC of 0.5 indicates no discrimination (equivalent to random guessing), while an AUROC of 1 indicates perfect discrimination.
This example has an AUROC of 0.81 (95% CI 0.80 to 0.82).
The value of the AUROC should be interpreted in the context of the clinical application, and rules of thumb for interpreting AUROC values are not universally agreed upon [@hondInterpretingAreaReceiver2022].

::: {.callout-note title = "The ROC curve is not recommended as a figure for model evaluation"}
The receiver operating characteristic (ROC) curve is a graphical representation of the model's performance across all possible classification thresholds.
It plots the true positive rate (sensitivity) against the false positive rate (1 - specificity).
@vancalsterEvaluationPerformanceMeasures2025a recommend reporting the AUROC and its confidence interval, but not the ROC curve itself, as it is not informative for model evaluation and can be misleading [@verbakelROCCurvesClinical2020a].
If a graphical display of classification performance is desired, a classification plot showing sensitivity and specificity across risk thresholds is a more informative alternative [@verbakelROCCurvesClinical2020a].
:::

### Calibration

Calibration reflects the agreement between the model's estimated probabilities and the actual observed proportion of events in the validation population [@vancalsterCalibrationAchillesHeel2019].
A model with excellent discrimination can nevertheless suffer from severe miscalibration, which can lead to inappropriate clinical treatment decisions.
The most comprehensive calibration assessment is a flexible calibration plot, which compares observed and estimated risks across the whole range of estimated probabilities using a smooth curve. Several other measures can be presented, but they do not add much to the information in the plot (see @tbl-performance-measures-extended).

A well-calibrated model has a curve that closely follows the 45-degree diagonal.
Dedicated software for this assessment is available, including methods to account for clustering or to compute calibration curves for survival models in the `CalibrationCurves` R package.


::: {.cell}

:::



::: {.cell}

:::


The closer the curve is to the diagonal line, the better the calibration.
If the curve is above the diagonal, the model underestimates risk; if it is below, the model overestimates risk.
In the validation panel (@fig-validation-panel, Panel A), the flexible calibration curve is slightly above the diagonal for risks between 0 and 20% but below it afterwards.
This means that the model is slightly underestimating risk for low-risk participants and overestimating risk for high-risk participants.
We suggest limiting the x- and y-axes to the 99th percentile of estimated risk to ensure that the presented curve correctly reflects the observed data. 

In our example, the calibration slope is 0.72 (95% CI 0.70 to 0.75), which, being below 1.0, indicates that risks are too extreme (spread is too high).
The calibration intercept (offset model with slope fixed at 1) is 0.02 (95% CI -0.03 to 0.06) and the observed-to-expected ratio is 1.01 (95% CI 0.98 to 1.05), reflecting excellent overall agreement between average predicted risk and observed mortality in the validation population. These summary measures can be included in the calibration plot if desired for an immediate impression of key performance aspects. Note that the Wald intervals for the calibration intercept and slope are approximate and may be optimistic when event counts are near the minimum `pmvalsampsize` floor.

::: callout-note
## Choice of smoother

The recommendation for flexible calibration plots is to use the LOESS smoother [@steyerbergClinicalPredictionModels2019]. For large datasets ($N > 5,000$) such as the GUSTO-I validation cohort ($N = 38,642$), restricted cubic splines [@steyerbergClinicalPredictionModels2019] are implemented by default in `CalibrationCurves` [@decockcampoReliablePredictiveAnalytics2023].

:::

### Clinical utility

Decision Curve Analysis (DCA) evaluates the clinical utility of a prediction model by quantifying its Net Benefit across a range of clinically relevant decision threshold probabilities $p_t$ [@vickersDecisionCurveAnalysis2006a; @vickersNetBenefitApproaches2016a].
A decision threshold $p_t$ is the minimum estimated probability at which a clinician or patient would opt for a specific clinical action (e.g., initiating treatment or ordering an invasive diagnostic test); without a well-defined clinical intervention, a meaningful threshold cannot be established.
For instance, a decision threshold of 10% implies that a patient receives the intervention if their estimated probability of the outcome is 10% or higher.
The chosen threshold inherently reflects the relative clinical consequences of misclassification: the odds at the threshold, $\frac{p_t}{1 - p_t}$, represent the relative weight of the harm of an unnecessary intervention (false positive) compared to the harm of a missed event (false negative).
A lower threshold indicates that missing a true event is far more harmful than treating someone unnecessarily.

At any given threshold $p_t$, Net Benefit combines the proportion of true positives and false positives into a single metric expressed on the scale of true positives per patient: $$\text{Net Benefit} = \frac{\text{True Positives}}{N} - \frac{\text{False Positives}}{N} \left(\frac{p_t}{1 - p_t}\right)$$ Thus, Net Benefit represents the net proportion of true-positive patients identified by using the model to guide clinical management—equivalent to the proportion of patients who would be appropriately treated without any false-positive interventions [@vickersNetBenefitApproaches2016a].

Model-guided management is compared against two default clinical strategies: treating everyone (`Treat All`) and treating no one (`Treat None`, which has a Net Benefit of zero at all thresholds).
Because clinicians and patients may weigh the harms of missed events and unnecessary interventions differently, Net Benefit is evaluated across a prespecified range of reasonable decision thresholds rather than at a single cutoff (here we display the full range for illustrative purposes; in practice, Net Benefit should only be interpreted within the prespecified clinically plausible range).
When alternative risk scores or biomarkers exist, plotting their Net Benefit curves on the same axes enables direct comparison.
Following current methodological recommendations, decision curves are presented without confidence intervals because uncertainty bounds around Net Benefit are not informative for choosing a clinical strategy [@vickersDecisionCurveAnalysis2023].
The decision-curve analysis for the GUSTO-I validation cohort is shown in the validation panel (@fig-validation-panel, Panel B).


::: {.cell}

:::


When the model's Net Benefit curve lies above both the `Treat All` and `Treat None` curves across the clinically relevant threshold range, using the model to guide decisions provides higher clinical utility than either default strategy.
In @fig-validation-panel (Panel B), the GUSTO-I model's Net Benefit curve exceeds `Treat All` for threshold probabilities above approximately 3% and remains above `Treat None` across clinically relevant thresholds (e.g., 5% to 40%), confirming that risk-stratified clinical decision-making yields positive net benefit across this range of clinically relevant decision thresholds.



::: {.cell}

:::





::: {.cell}

:::


## Synthetic data for sharing

One issue that prevents model validators from sharing their code is knowing that the results will not be reproducible because the data cannot be shared.
This is a common problem in clinical research, where patient-level data are often sensitive and cannot be shared due to privacy concerns.
To address this issue, we provide a method for generating illustrative synthetic data that can be shared in place of the original records.
The synthetic data are generated to closely resemble the original validation dataset in terms of key performance metrics; this similarity does not guarantee privacy, and the disclosure risk should be assessed before sharing.
Another way of allowing reproducibility is to provide the scientific community only with outcomes and estimated probabilities, which are often not considered sensitive data.
However, make sure that the estimated probabilities do not allow re-identification of the participants: if the model coefficients are publicly available and the probabilities are given with many decimals, it may be possible to recover the predictor values of a participant through reverse engineering.
The probabilities should therefore be rounded (here to four decimals) and the disclosure risk should be assessed in the specific context.

When participant-level validation data cannot be shared, the following section creates a synthetic validation cohort using the synthpop approach [@nowokSynthpopBespokeCreation2016a].
The outcome is generated using classification and regression trees (CART) conditional on the synthesized estimated probability, while the estimated probability is synthesized with a rank-preserving continuous model.
Non-parametric CART synthesis preserves the empirical risk distribution and non-linear calibration characteristics without imposing parametric logistic link constraints.
Several synthetic candidates are generated (here 10) and the candidate closest to the observed AUROC, calibration slope and intercept, and event rate is retained.
Here, the intercept is that of the logistic recalibration model `outcome ~ logit(prediction)` in which the slope is estimated freely ($-0.56$); it therefore differs from the calibration intercept reported in Section 5.3 and @tbl-performance-measures-extended ($0.02$), which fixes the slope at 1 (offset model).
Because the rank-preserving synthesis can reuse observed predicted values, any synthetic record whose estimated probability equals that of an observed participant is slightly perturbed on the logit scale, and it is verified that no synthetic record is identical to an observed one.

Candidate selection calculates the weighted distance between the characteristics of each candidate and the observed (target) characteristics: $$\text{Distance} = \sum_{k=1}^{4} \left(\frac{\text{Candidate}_k - \text{Target}_k}{w_k}\right)^2$$ where $k$ indexes the four characteristics used for matching (AUROC, calibration intercept, calibration slope and event rate) and $w_k$ is the scaling denominator of characteristic $k$.
A separate scaling denominator is needed for each characteristic because they are measured on different numerical scales.
The scaling denominators $w = (0.02, 0.10, 0.10, 0.02)$ are intended to reflect substantively comparable and clinically negligible tolerance intervals across metrics operating on different numerical scales: 0.02 represents a 2-percentage-point change in bounded metrics (AUROC and overall event rate), while 0.10 represents a modest variation for regression-based calibration parameters (intercept and slope on the logit scale). In our example, the same candidate is selected under equal weights, empirical-SD weights, and analytical-SE weights.

The validation performance of the observed and synthetic companion datasets is compared graphically and numerically across all core evaluation dimensions in @fig-synthetic-panel, which synthesizes the flexible calibration curves (panels A and B), estimated-risk distributions (panel C), decision curves (panel D), and numerical performance metrics summary (panel E) into a single unified evaluation panel.
Close agreement across all panels—reflecting the selection of the best-matching candidate out of 10—indicates that the synthetic cohort mirrors the empirical risk distribution, discrimination, non-linear calibration, and clinical utility of the observed cohort, which makes it a useful illustrative surrogate for sharing code and results.

We present the synthetic dataset to demonstrate the analysis and allow the scientific community to reproduce the results.
It is not a privacy guarantee, because synthetic records can still reveal information about real participants, and it should not be presented as real participant data.


::: {.cell}

:::



::: {.cell}
::: {.cell-output-display}
![Comprehensive performance comparison between observed and synthetic data across flexible calibration curves (panels A and B), estimated-risk distributions (panel C), decision curves (panel D), and numeric performance metrics summary (panel E; calibration intercept from the free-slope recalibration model).](reproducible_workflow_files/figure-html/fig-synthetic-panel-1.png){#fig-synthetic-panel fig-alt='Five-element composite figure comparing observed and synthetic validation data: (A) flexible calibration plot for observed data, (B) flexible calibration plot for synthetic data, (C) risk distributions by outcome, (D) smoothed decision curves, and (E) numeric performance metrics comparison table.' width=100%}
:::
:::


## Open Science

Adherence to open-science standards requires thorough documentation even when individual patient records cannot be publicly shared:

1.  *Study Protocol, Metadata and Data Dictionaries:* Authors should publish the study protocol for data collection covering data provenance, clinical setting, eligibility criteria, exact definitions of outcomes and predictors, and measurement tools. The metadata should include a complete data dictionary with variable names, labels, units, and coding schemes for categorical variables. This information is essential for understanding the clinical context and enabling independent evaluation of the results.
2.  *Data Availability Statements & DOIs:* When depositing synthetic datasets, analysis scripts, and reproducibility packages in public open-science repositories (such as Zenodo, the Open Science Framework, or institutional dataverses), authors should register a persistent Digital Object Identifier (DOI).

## Discussion

We provide a flexible, open-source workflow for external validation of binary clinical prediction models that is accessible to investigators with diverse technical backgrounds. By structuring evaluation around the four key performance pillars recommended by @vancalsterEvaluationPerformanceMeasures2025a (risk distributions by outcome, AUROC discrimination, flexible calibration curves, and decision-curve analysis) and aligning reporting with TRIPOD+AI [@collinsTRIPOD+AIStatementUpdated2024], this workflow helps prevent common pitfalls such as not reporting calibration or clinical utility.

We designed this resource to serve researchers with diverse technical expertise, including epidemiologists, clinicians, and biostatisticians, regardless of programming experience.
Rather than assuming familiarity with programming languages or statistical software, the workflow is accessible across three complementary tiers: an interactive web application for point-and-click exploration, a validation notebook written in plain language for interactive execution in Python and R, and a version-controlled repository with locked package dependencies (`renv`) and automated continuous integration (`.gitlab-ci.yml`).
All three tiers implement the same core analysis, and the deterministic metrics (AUROC with logit-based confidence interval, calibration intercept, calibration slope, O/E ratio and net benefit) are verified to agree within $10^{-6}$ between the R and Python notebook tabs by an automated parity test (`tests/parity_check.R`) on a fixed 2,000-observation sample.
Some outputs are intentionally not identical across tiers: bootstrap intervals use language-specific random number generators, flexible calibration curves differ in implementation (R: `CalibrationCurves`; Python: a hand-coded spline and LOESS), the required sample size is simulation-based in R and quadrature-based in Python, and synthetic-data generation is available only in R. On the GUSTO-I cohort, the R and Python RCS calibration curves differ by at most 0.004 across the plotted risk range (LOESS $\le 0.0001$), and the overall required sample size is identical ($N = 5,086$; Criterion 2: 4,914 in R vs. 5,079 in Python).

Furthermore, by integrating rank-preserving synthetic cohort generation (`synthpop`) alongside explicit guidance on data dictionaries and persistent repository DOIs, the workflow enables computational reproducibility even when patient privacy regulations prohibit sharing raw clinical records.

The automated workflow comes with some limitations.
First, automated calculation of performance metrics cannot compensate for deficiencies in study design, inadequate sample size, or unrepresentative validation cohorts [@rileyEvaluationClinicalPrediction2024].
Rather than relying on historical rules of thumb (e.g., 100 events / 100 non-events), the workflow incorporates formal sample size calculations via the `pmvalsampsize` package [@rileyMinimumSampleSize2021a] to ensure target precision across calibration and discrimination metrics; nonetheless, formal sample size planning should ideally be performed prior to study launch [@rileyEvaluationClinicalPrediction2024a; @sadatsafaviBayesianSampleSize2026a].
Second, the workflow operates on complete pairs of observed outcomes and precomputed estimated probabilities (and therefore cannot detect upstream errors in how those predictions were calculated from the original model); investigators remain responsible for inspecting missing predictor values and conducting imputation prior to generating risk predictions (TRIPOD+AI Item 11), as well as comparing baseline patient characteristics and case-mix against the original development study (TRIPOD+AI Items 16, 20b, and 20c).
Finally, when validation data originate from multiple hospitals or clusters, or when evaluating algorithmic fairness across sociodemographic subgroups (TRIPOD+AI Items 14 and 23a), investigators should extend the core workflow with random-effects meta-analysis, clustered calibration curves [@debrayTransparentReportingMultivariable2023b; @barrenadaClusteredFlexibleCalibration2026], or stratified subgroup evaluations.

Looking ahead, future versions of the workflow will expand its methodological scope in three primary directions. First, we plan to incorporate missing-data handling via various missing data handling techniques, allowing investigators to pool performance measures and flexible calibration curves across multiply imputed datasets using appropriate methods [@siskImputationMissingIndicators2023]. Second, we aim to introduce built-in support for clustered and multi-center validation data, implementing internal-external cross-validation, random-effects meta-analysis, and clustered flexible calibration curves to evaluate between-cluster heterogeneity [@barrenadaClusteredFlexibleCalibration2026; @debrayFrameworkMetaanalysisPrediction2019; @debrayTransparentReportingMultivariable2023b]. Third, we plan to extend the validation suite to other prediction settings beyond binary endpoints, most notably time-to-event (survival) outcomes as well as continuous and ordinal prediction targets. Because this initiative is developed as an open-access, community-driven resource, we actively welcome contributions, methodological extensions, and pull requests from other researchers, epidemiologists, and developers via our public repository (<https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow>).

\newpage

## Reproducibility {#reproducibility .unnumbered}

In accordance with the *Journal of Reproducible Health Sciences* reproducibility-package requirements, all computational results, figures, tables, and the compiled manuscript are deterministically regenerated from a single executable source repository:

- **Article type:** Tutorial / Software
- **Repository & bundle location:** <https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow> (publicly accessible without login; frozen release archived at <https://doi.org/10.5281/zenodo.24687918>; output bundle built at `manuscript/manuscript_reproducible/`)
- **Single entry-point command:** `Rscript manuscript/run_manuscript.R` (executes `quarto render manuscript/reproducible_workflow.qmd --cache-refresh` from the project root to rebuild all figures, tables, synthetic surrogate data, the `manuscript/manuscript_reproducible/` bundle, and the HTML/PDF manuscript from scratch)
- **Pinned computing environment:** R 4.5.1/4.5.2 (package versions locked in `renv.lock` and restored automatically via `renv::restore(prompt = FALSE)`), Python $\ge 3.10$ (equivalents pinned in `requirements.txt`), and Quarto CLI 1.9.37 (installed separately); complete session information is reported in Appendix @sec-app-session-info.
- **Determinism & seeds:** All analytical performance estimators (AUROC with logit-based CI, logistic recalibration intercept/slope, and Poisson log-scale O/E ratio) are deterministic; stochastic steps employ fixed, documented random seeds (`20261008` for the illustrative example data, `20261016` for synthetic data generation and `20261029` for the bootstrap in the appendix; all stored in `analysis_seeds`), with bitwise reproducibility attested within the pinned container (`rocker/r-ver:4.5.2`).

Recognizing that clinical investigators and healthcare researchers possess varied technical backgrounds, access to the validation tools is organized into three flexible tiers:

1.  **Interactive Web Application (Zero-Code):** For non-technical users seeking immediate, code-free external validation, the [CPM Validation Suite](https://lasaibarrenada-cpm-validation-suite.share.connect.posit.cloud) provides an interactive browser interface to upload CSV, TSV, or RDS datasets, verify column mappings, customize decision thresholds, and export publication-ready 300 DPI figures and tables without software installation. The [application source code](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow/-/blob/main/app.R) is available on GitLab (see Appendix @sec-app-shiny-guide for step-by-step visual documentation).
2.  **Direct Notebook Download:** Investigators working in RStudio can download the executable Quarto document (`notebook_validation.qmd`) directly from this article with a single click, or access the [notebook source on GitLab](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow/-/blob/main/notebook_validation.qmd), configure their local file path in the YAML header, and render the entire validation workflow locally.
3.  **Open-source GitLab Repository:** For computational researchers, biostatisticians, and pipeline integration, the complete version-controlled [GitLab repository](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow) is hosted publicly for cloning, adaptation, and collaborative development (see Appendix @sec-app-repo-guide for repository navigation and ZIP archive download).

The code creates a folder (`manuscript/manuscript_reproducible/`) that collects everything needed for manuscript transparency and reproducibility (observed estimated risks with outcomes, the synthetic companion dataset, and the figures and tables of the main validation); it is rebuilt on every run, and its structure is shown below.
Instructions for running the workflow, including environment restoration, are given in the downloadable notebook.


::: {.cell}

:::


```text
manuscript_reproducible/
├── data
│   ├── synthetic_validation_data.csv
│   └── validation_predictions_used.csv
├── figures
│   ├── calibration_loess.png
│   ├── calibration_rcs.png
│   ├── decision_curve.png
│   ├── risk_distribution.png
│   ├── risk_distribution_violin.png
│   ├── synthetic_calibration.png
│   ├── synthetic_calibration_observed.png
│   ├── synthetic_dca.png
│   ├── synthetic_distribution.png
│   ├── synthetic_panel.png
│   ├── validation_panel.pdf
│   └── validation_panel.png
└── tables
    ├── calibration_results.csv
    ├── cohort_summary.csv
    ├── cohort_summary.html
    ├── decision_curve_results.csv
    ├── discrimination_results.csv
    ├── performance_results.csv
    ├── performance_results.html
    ├── performance_results_extended.csv
    ├── performance_results_extended.html
    ├── predictor_summary.csv
    ├── predictor_summary.html
    ├── sample_size_criteria_breakdown.csv
    ├── synthetic_performance_comparison.csv
    ├── synthetic_performance_comparison.html
    └── validation_summary_table.csv
```

\newpage

## Disclosures {.unnumbered}

- **AI use:** AI tools were used to assist with code generation, refactoring, and documentation formatting. All analytical logic, statistical methods, and manuscript text were reviewed, verified, and edited by the authors, who take full responsibility for the accuracy and integrity of the work.
- **Funding:** LB is supported by the Research Foundation Flanders (FWO) grant 12A8F27N. The funder had no role in study design, data collection and analysis, decision to publish, or preparation of the manuscript.
- **Competing interests:** ES receives royalties from Springer for the textbook *Clinical Prediction Models*. ES, MvS, BVC, and LW co-authored the TRIPOD+AI [@collinsTRIPOD+AIStatementUpdated2024] and performance evaluation [@vancalsterEvaluationPerformanceMeasures2025a] guidance, and BVC and LB co-developed the `CalibrationCurves` and `evaluatr` R packages.
- **Ethics approval:** Not applicable (secondary methodological analysis of publicly available, de-identified clinical trial data from the GUSTO-I trial).

## Data and Code Availability {.unnumbered}

- **Data availability:** The clinical case study uses publicly accessible de-identified trial data from the GUSTO-I trial [@steyerbergClinicalPredictionModels2019], available from the [Vanderbilt Biostatistics repository](https://hbiostat.org/data/repo/gusto.rda) and in the GitLab reproducibility bundle ([validation predictions](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow/-/blob/main/manuscript/manuscript_reproducible/data/validation_predictions_used.csv)), evaluated as described by @rileyEvaluationClinicalPrediction2024. In addition, an illustrative synthetic companion dataset generated with `synthpop` (verified to contain no record identical to an observed one; not a privacy guarantee; [synthetic validation data](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow/-/blob/main/manuscript/manuscript_reproducible/data/synthetic_validation_data.csv)) is shipped directly in the bundle to demonstrate sharing of surrogate data when raw clinical records cannot be made public (TRIPOD+AI Item 18e; "data available on request" is not used).
- **Code availability:** The executable [Quarto source](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow/-/blob/main/manuscript/reproducible_workflow.qmd), single entry-point script ([`manuscript/run_manuscript.R`](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow/-/blob/main/manuscript/run_manuscript.R)), pinned environment lockfiles ([`renv.lock`](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow/-/blob/main/renv.lock) and [`requirements.txt`](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow/-/blob/main/requirements.txt)), and the dual-language validation notebook ([`notebook_validation.qmd`](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow/-/blob/main/notebook_validation.qmd)) are publicly available without login under the GNU General Public License v3.0 (GPL-3.0) in the [GitLab repository](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow) (archived at <https://doi.org/10.5281/zenodo.24687918>). The [CPM Validation Suite web application](https://lasaibarrenada-cpm-validation-suite.share.connect.posit.cloud) is also available online; its [application source](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow/-/blob/main/app.R) is in the repository.

\newpage

## References {.unnumbered}

::: {#refs}
:::

\newpage

## Appendix {.appendix .unnumbered}

```{=latex}
\renewcommand{\thetable}{S\arabic{table}}
\setcounter{table}{0}
\renewcommand{\thefigure}{S\arabic{figure}}
\setcounter{figure}{0}
```

### Extended Performance Evaluation {#sec-app-extended-metrics}


::: {#tbl-performance-measures-extended .cell tbl-cap='Extended performance measures across evaluation domains according to Van Calster et al. (2025)'}
::: {.cell-output-display}

```{=html}
<div id="clmjpukmwg" style="padding-left:0px;padding-right:0px;padding-top:10px;padding-bottom:10px;overflow-x:auto;overflow-y:auto;width:auto;height:auto;">
<style>#clmjpukmwg table {
  font-family: system-ui, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif, 'Apple Color Emoji', 'Segoe UI Emoji', 'Segoe UI Symbol', 'Noto Color Emoji';
  -webkit-font-smoothing: antialiased;
  -moz-osx-font-smoothing: grayscale;
}

#clmjpukmwg thead, #clmjpukmwg tbody, #clmjpukmwg tfoot, #clmjpukmwg tr, #clmjpukmwg td, #clmjpukmwg th {
  border-style: none;
}

#clmjpukmwg p {
  margin: 0;
  padding: 0;
}

#clmjpukmwg .gt_table {
  display: table;
  border-collapse: collapse;
  line-height: normal;
  margin-left: auto;
  margin-right: auto;
  color: #333333;
  font-size: 11px;
  font-weight: normal;
  font-style: normal;
  background-color: #FFFFFF;
  width: 100%;
  border-top-style: solid;
  border-top-width: 2px;
  border-top-color: #1F4E5F;
  border-right-style: none;
  border-right-width: 2px;
  border-right-color: #D3D3D3;
  border-bottom-style: solid;
  border-bottom-width: 2px;
  border-bottom-color: #1F4E5F;
  border-left-style: none;
  border-left-width: 2px;
  border-left-color: #D3D3D3;
}

#clmjpukmwg .gt_caption {
  padding-top: 4px;
  padding-bottom: 4px;
}

#clmjpukmwg .gt_title {
  color: #333333;
  font-size: 125%;
  font-weight: initial;
  padding-top: 4px;
  padding-bottom: 4px;
  padding-left: 5px;
  padding-right: 5px;
  border-bottom-color: #FFFFFF;
  border-bottom-width: 0;
}

#clmjpukmwg .gt_subtitle {
  color: #333333;
  font-size: 85%;
  font-weight: initial;
  padding-top: 3px;
  padding-bottom: 5px;
  padding-left: 5px;
  padding-right: 5px;
  border-top-color: #FFFFFF;
  border-top-width: 0;
}

#clmjpukmwg .gt_heading {
  background-color: #FFFFFF;
  text-align: center;
  border-bottom-color: #FFFFFF;
  border-left-style: none;
  border-left-width: 1px;
  border-left-color: #D3D3D3;
  border-right-style: none;
  border-right-width: 1px;
  border-right-color: #D3D3D3;
}

#clmjpukmwg .gt_bottom_border {
  border-bottom-style: solid;
  border-bottom-width: 2px;
  border-bottom-color: #D3D3D3;
}

#clmjpukmwg .gt_col_headings {
  border-top-style: solid;
  border-top-width: 2px;
  border-top-color: #D3D3D3;
  border-bottom-style: solid;
  border-bottom-width: 2px;
  border-bottom-color: #D3D3D3;
  border-left-style: none;
  border-left-width: 1px;
  border-left-color: #D3D3D3;
  border-right-style: none;
  border-right-width: 1px;
  border-right-color: #D3D3D3;
}

#clmjpukmwg .gt_col_heading {
  color: #333333;
  background-color: #FFFFFF;
  font-size: 100%;
  font-weight: normal;
  text-transform: inherit;
  border-left-style: none;
  border-left-width: 1px;
  border-left-color: #D3D3D3;
  border-right-style: none;
  border-right-width: 1px;
  border-right-color: #D3D3D3;
  vertical-align: bottom;
  padding-top: 5px;
  padding-bottom: 6px;
  padding-left: 5px;
  padding-right: 5px;
  overflow-x: hidden;
}

#clmjpukmwg .gt_column_spanner_outer {
  color: #333333;
  background-color: #FFFFFF;
  font-size: 100%;
  font-weight: normal;
  text-transform: inherit;
  padding-top: 0;
  padding-bottom: 0;
  padding-left: 4px;
  padding-right: 4px;
}

#clmjpukmwg .gt_column_spanner_outer:first-child {
  padding-left: 0;
}

#clmjpukmwg .gt_column_spanner_outer:last-child {
  padding-right: 0;
}

#clmjpukmwg .gt_column_spanner {
  border-bottom-style: solid;
  border-bottom-width: 2px;
  border-bottom-color: #D3D3D3;
  vertical-align: bottom;
  padding-top: 5px;
  padding-bottom: 5px;
  overflow-x: hidden;
  display: inline-block;
  width: 100%;
}

#clmjpukmwg .gt_spanner_row {
  border-bottom-style: hidden;
}

#clmjpukmwg .gt_group_heading {
  padding-top: 8px;
  padding-bottom: 8px;
  padding-left: 5px;
  padding-right: 5px;
  color: #333333;
  background-color: #F4F7F8;
  font-size: 100%;
  font-weight: bold;
  text-transform: inherit;
  border-top-style: solid;
  border-top-width: 2px;
  border-top-color: #D3D3D3;
  border-bottom-style: solid;
  border-bottom-width: 2px;
  border-bottom-color: #D3D3D3;
  border-left-style: none;
  border-left-width: 1px;
  border-left-color: #D3D3D3;
  border-right-style: none;
  border-right-width: 1px;
  border-right-color: #D3D3D3;
  vertical-align: middle;
  text-align: left;
}

#clmjpukmwg .gt_empty_group_heading {
  padding: 0.5px;
  color: #333333;
  background-color: #F4F7F8;
  font-size: 100%;
  font-weight: bold;
  border-top-style: solid;
  border-top-width: 2px;
  border-top-color: #D3D3D3;
  border-bottom-style: solid;
  border-bottom-width: 2px;
  border-bottom-color: #D3D3D3;
  vertical-align: middle;
}

#clmjpukmwg .gt_from_md > :first-child {
  margin-top: 0;
}

#clmjpukmwg .gt_from_md > :last-child {
  margin-bottom: 0;
}

#clmjpukmwg .gt_row {
  padding-top: 8px;
  padding-bottom: 8px;
  padding-left: 5px;
  padding-right: 5px;
  margin: 10px;
  border-top-style: solid;
  border-top-width: 1px;
  border-top-color: #D3D3D3;
  border-left-style: none;
  border-left-width: 1px;
  border-left-color: #D3D3D3;
  border-right-style: none;
  border-right-width: 1px;
  border-right-color: #D3D3D3;
  vertical-align: middle;
  overflow-x: hidden;
}

#clmjpukmwg .gt_stub {
  color: #333333;
  background-color: #FFFFFF;
  font-size: 100%;
  font-weight: initial;
  text-transform: inherit;
  border-right-style: solid;
  border-right-width: 2px;
  border-right-color: #D3D3D3;
  padding-left: 5px;
  padding-right: 5px;
}

#clmjpukmwg .gt_stub_row_group {
  color: #333333;
  background-color: #FFFFFF;
  font-size: 100%;
  font-weight: initial;
  text-transform: inherit;
  border-right-style: solid;
  border-right-width: 2px;
  border-right-color: #D3D3D3;
  padding-left: 5px;
  padding-right: 5px;
  vertical-align: top;
}

#clmjpukmwg .gt_row_group_first td {
  border-top-width: 2px;
}

#clmjpukmwg .gt_row_group_first th {
  border-top-width: 2px;
}

#clmjpukmwg .gt_summary_row {
  color: #333333;
  background-color: #FFFFFF;
  text-transform: inherit;
  padding-top: 8px;
  padding-bottom: 8px;
  padding-left: 5px;
  padding-right: 5px;
}

#clmjpukmwg .gt_first_summary_row {
  border-top-style: solid;
  border-top-color: #D3D3D3;
}

#clmjpukmwg .gt_first_summary_row.thick {
  border-top-width: 2px;
}

#clmjpukmwg .gt_last_summary_row {
  padding-top: 8px;
  padding-bottom: 8px;
  padding-left: 5px;
  padding-right: 5px;
  border-bottom-style: solid;
  border-bottom-width: 2px;
  border-bottom-color: #D3D3D3;
}

#clmjpukmwg .gt_grand_summary_row {
  color: #333333;
  background-color: #FFFFFF;
  text-transform: inherit;
  padding-top: 8px;
  padding-bottom: 8px;
  padding-left: 5px;
  padding-right: 5px;
}

#clmjpukmwg .gt_first_grand_summary_row {
  padding-top: 8px;
  padding-bottom: 8px;
  padding-left: 5px;
  padding-right: 5px;
  border-top-style: double;
  border-top-width: 6px;
  border-top-color: #D3D3D3;
}

#clmjpukmwg .gt_last_grand_summary_row_top {
  padding-top: 8px;
  padding-bottom: 8px;
  padding-left: 5px;
  padding-right: 5px;
  border-bottom-style: double;
  border-bottom-width: 6px;
  border-bottom-color: #D3D3D3;
}

#clmjpukmwg .gt_striped {
  background-color: rgba(128, 128, 128, 0.05);
}

#clmjpukmwg .gt_table_body {
  border-top-style: solid;
  border-top-width: 2px;
  border-top-color: #D3D3D3;
  border-bottom-style: solid;
  border-bottom-width: 2px;
  border-bottom-color: #D3D3D3;
}

#clmjpukmwg .gt_footnotes {
  color: #333333;
  background-color: #FFFFFF;
  border-bottom-style: none;
  border-bottom-width: 2px;
  border-bottom-color: #D3D3D3;
  border-left-style: none;
  border-left-width: 2px;
  border-left-color: #D3D3D3;
  border-right-style: none;
  border-right-width: 2px;
  border-right-color: #D3D3D3;
}

#clmjpukmwg .gt_footnote {
  margin: 0px;
  font-size: 90%;
  padding-top: 4px;
  padding-bottom: 4px;
  padding-left: 5px;
  padding-right: 5px;
}

#clmjpukmwg .gt_sourcenotes {
  color: #333333;
  background-color: #FFFFFF;
  border-bottom-style: none;
  border-bottom-width: 2px;
  border-bottom-color: #D3D3D3;
  border-left-style: none;
  border-left-width: 2px;
  border-left-color: #D3D3D3;
  border-right-style: none;
  border-right-width: 2px;
  border-right-color: #D3D3D3;
}

#clmjpukmwg .gt_sourcenote {
  font-size: 90%;
  padding-top: 4px;
  padding-bottom: 4px;
  padding-left: 5px;
  padding-right: 5px;
}

#clmjpukmwg .gt_left {
  text-align: left;
}

#clmjpukmwg .gt_center {
  text-align: center;
}

#clmjpukmwg .gt_right {
  text-align: right;
  font-variant-numeric: tabular-nums;
}

#clmjpukmwg .gt_font_normal {
  font-weight: normal;
}

#clmjpukmwg .gt_font_bold {
  font-weight: bold;
}

#clmjpukmwg .gt_font_italic {
  font-style: italic;
}

#clmjpukmwg .gt_super {
  font-size: 65%;
}

#clmjpukmwg .gt_footnote_marks {
  font-size: 75%;
  vertical-align: 0.4em;
  position: initial;
}

#clmjpukmwg .gt_asterisk {
  font-size: 100%;
  vertical-align: 0;
}

#clmjpukmwg .gt_indent_1 {
  text-indent: 5px;
}

#clmjpukmwg .gt_indent_2 {
  text-indent: 10px;
}

#clmjpukmwg .gt_indent_3 {
  text-indent: 15px;
}

#clmjpukmwg .gt_indent_4 {
  text-indent: 20px;
}

#clmjpukmwg .gt_indent_5 {
  text-indent: 25px;
}

#clmjpukmwg .katex-display {
  display: inline-flex !important;
  margin-bottom: 0.75em !important;
}

#clmjpukmwg div.Reactable > div.rt-table > div.rt-thead > div.rt-tr.rt-tr-group-header > div.rt-th-group:after {
  height: 0px !important;
}
</style>
<table class="gt_table" style="table-layout:fixed;width:100%;" data-quarto-disable-processing="false" data-quarto-bootstrap="false">
  <colgroup>
    <col style="width:50%;"/>
    <col style="width:14%;"/>
    <col style="width:22%;"/>
    <col style="width:14%;"/>
  </colgroup>
  <thead>
    <tr class="gt_col_headings">
      <th class="gt_col_heading gt_columns_bottom_border gt_left" rowspan="1" colspan="1" scope="col" id="measure">Performance Measure</th>
      <th class="gt_col_heading gt_columns_bottom_border gt_right" rowspan="1" colspan="1" scope="col" id="estimate">Estimate</th>
      <th class="gt_col_heading gt_columns_bottom_border gt_left" rowspan="1" colspan="1" scope="col" id="ci_95">95% CI</th>
      <th class="gt_col_heading gt_columns_bottom_border gt_left" rowspan="1" colspan="1" scope="col" id="target_value">Ideal Target</th>
    </tr>
  </thead>
  <tbody class="gt_table_body">
    <tr class="gt_group_heading_row">
      <th colspan="4" class="gt_group_heading" scope="colgroup" id="Discrimination">Discrimination</th>
    </tr>
    <tr class="gt_row_group_first"><td headers="Discrimination  measure" class="gt_row gt_left" style="background-color: #E8F4F8; font-weight: bold;">AUROC / concordance (c) statistic</td>
<td headers="Discrimination  estimate" class="gt_row gt_right" style="background-color: #E8F4F8; font-weight: bold;">0.808</td>
<td headers="Discrimination  ci_95" class="gt_row gt_left" style="background-color: #E8F4F8; font-weight: bold;">[0.800, 0.817]</td>
<td headers="Discrimination  target_value" class="gt_row gt_left" style="background-color: #E8F4F8; font-weight: bold;">1.000</td></tr>
    <tr class="gt_group_heading_row">
      <th colspan="4" class="gt_group_heading" scope="colgroup" id="Calibration">Calibration</th>
    </tr>
    <tr class="gt_row_group_first"><td headers="Calibration  measure" class="gt_row gt_left gt_striped" style="background-color: #E8F4F8; font-weight: bold;">Observed-to-Expected (O/E) ratio</td>
<td headers="Calibration  estimate" class="gt_row gt_right gt_striped" style="background-color: #E8F4F8; font-weight: bold;">1.013</td>
<td headers="Calibration  ci_95" class="gt_row gt_left gt_striped" style="background-color: #E8F4F8; font-weight: bold;">[0.976, 1.052]</td>
<td headers="Calibration  target_value" class="gt_row gt_left gt_striped" style="background-color: #E8F4F8; font-weight: bold;">1.000</td></tr>
    <tr><td headers="Calibration  measure" class="gt_row gt_left">Calibration intercept (CAL INT)</td>
<td headers="Calibration  estimate" class="gt_row gt_right">0.019</td>
<td headers="Calibration  ci_95" class="gt_row gt_left">[-0.026, 0.064]</td>
<td headers="Calibration  target_value" class="gt_row gt_left">0.000</td></tr>
    <tr><td headers="Calibration  measure" class="gt_row gt_left gt_striped">Calibration slope</td>
<td headers="Calibration  estimate" class="gt_row gt_right gt_striped">0.721</td>
<td headers="Calibration  ci_95" class="gt_row gt_left gt_striped">[0.695, 0.747]</td>
<td headers="Calibration  target_value" class="gt_row gt_left gt_striped">1.000</td></tr>
    <tr><td headers="Calibration  measure" class="gt_row gt_left">Integrated Calibration Index (ICI / Eavg)</td>
<td headers="Calibration  estimate" class="gt_row gt_right">0.019</td>
<td headers="Calibration  ci_95" class="gt_row gt_left">[0.017, 0.022]</td>
<td headers="Calibration  target_value" class="gt_row gt_left">0.000</td></tr>
    <tr><td headers="Calibration  measure" class="gt_row gt_left gt_striped">Emax (Maximum calibration error)</td>
<td headers="Calibration  estimate" class="gt_row gt_right gt_striped">0.279</td>
<td headers="Calibration  ci_95" class="gt_row gt_left gt_striped">[0.246, 0.318]</td>
<td headers="Calibration  target_value" class="gt_row gt_left gt_striped">0.000</td></tr>
    <tr><td headers="Calibration  measure" class="gt_row gt_left">E90 (90th percentile calibration error)</td>
<td headers="Calibration  estimate" class="gt_row gt_right">0.025</td>
<td headers="Calibration  ci_95" class="gt_row gt_left">[0.020, 0.030]</td>
<td headers="Calibration  target_value" class="gt_row gt_left">0.000</td></tr>
    <tr><td headers="Calibration  measure" class="gt_row gt_left gt_striped">Estimated Calibration Index (ECI)</td>
<td headers="Calibration  estimate" class="gt_row gt_right gt_striped">0.109</td>
<td headers="Calibration  ci_95" class="gt_row gt_left gt_striped">[0.088, 0.135]</td>
<td headers="Calibration  target_value" class="gt_row gt_left gt_striped">0.000</td></tr>
    <tr><td headers="Calibration  measure" class="gt_row gt_left">Expected Calibration Error (ECE, 10 deciles)</td>
<td headers="Calibration  estimate" class="gt_row gt_right">0.019</td>
<td headers="Calibration  ci_95" class="gt_row gt_left">[0.017, 0.021]</td>
<td headers="Calibration  target_value" class="gt_row gt_left">0.000</td></tr>
    <tr class="gt_group_heading_row">
      <th colspan="4" class="gt_group_heading" scope="colgroup" id="Overall-performance">Overall performance</th>
    </tr>
    <tr class="gt_row_group_first"><td headers="Overall-performance  measure" class="gt_row gt_left gt_striped">Brier score</td>
<td headers="Overall-performance  estimate" class="gt_row gt_right gt_striped">0.059</td>
<td headers="Overall-performance  ci_95" class="gt_row gt_left gt_striped">[0.057, 0.061]</td>
<td headers="Overall-performance  target_value" class="gt_row gt_left gt_striped">0.000</td></tr>
    <tr><td headers="Overall-performance  measure" class="gt_row gt_left">Scaled Brier score (IPA / BSS)</td>
<td headers="Overall-performance  estimate" class="gt_row gt_right">0.102</td>
<td headers="Overall-performance  ci_95" class="gt_row gt_left">[0.085, 0.118]</td>
<td headers="Overall-performance  target_value" class="gt_row gt_left">1.000</td></tr>
    <tr><td headers="Overall-performance  measure" class="gt_row gt_left gt_striped">Log-likelihood</td>
<td headers="Overall-performance  estimate" class="gt_row gt_right gt_striped">-8278.7</td>
<td headers="Overall-performance  ci_95" class="gt_row gt_left gt_striped">[-8524.9, -8025.8]</td>
<td headers="Overall-performance  target_value" class="gt_row gt_left gt_striped">0.0</td></tr>
    <tr><td headers="Overall-performance  measure" class="gt_row gt_left">Log loss / cross-entropy</td>
<td headers="Overall-performance  estimate" class="gt_row gt_right">0.214</td>
<td headers="Overall-performance  ci_95" class="gt_row gt_left">[0.208, 0.221]</td>
<td headers="Overall-performance  target_value" class="gt_row gt_left">0.000</td></tr>
    <tr><td headers="Overall-performance  measure" class="gt_row gt_left gt_striped">McFadden R-squared</td>
<td headers="Overall-performance  estimate" class="gt_row gt_right gt_striped">0.158</td>
<td headers="Overall-performance  ci_95" class="gt_row gt_left gt_striped">[0.142, 0.172]</td>
<td headers="Overall-performance  target_value" class="gt_row gt_left gt_striped">1.000</td></tr>
    <tr><td headers="Overall-performance  measure" class="gt_row gt_left">Cox-Snell R-squared</td>
<td headers="Overall-performance  estimate" class="gt_row gt_right">0.077</td>
<td headers="Overall-performance  ci_95" class="gt_row gt_left">[0.069, 0.084]</td>
<td headers="Overall-performance  target_value" class="gt_row gt_left">&lt; 1.000</td></tr>
    <tr><td headers="Overall-performance  measure" class="gt_row gt_left gt_striped">Nagelkerke R-squared</td>
<td headers="Overall-performance  estimate" class="gt_row gt_right gt_striped">0.193</td>
<td headers="Overall-performance  ci_95" class="gt_row gt_left gt_striped">[0.175, 0.210]</td>
<td headers="Overall-performance  target_value" class="gt_row gt_left gt_striped">1.000</td></tr>
    <tr class="gt_group_heading_row">
      <th colspan="4" class="gt_group_heading" scope="colgroup" id="Clinical-utility">Clinical utility</th>
    </tr>
    <tr class="gt_row_group_first"><td headers="Clinical-utility  measure" class="gt_row gt_left" style="background-color: #E8F4F8; font-weight: bold;">Net benefit (threshold = 10%)</td>
<td headers="Clinical-utility  estimate" class="gt_row gt_right" style="background-color: #E8F4F8; font-weight: bold;">0.025</td>
<td headers="Clinical-utility  ci_95" class="gt_row gt_left" style="background-color: #E8F4F8; font-weight: bold;">[0.023, 0.027]</td>
<td headers="Clinical-utility  target_value" class="gt_row gt_left" style="background-color: #E8F4F8; font-weight: bold;">0.070</td></tr>
    <tr><td headers="Clinical-utility  measure" class="gt_row gt_left gt_striped">Standardized net benefit (threshold = 10%)</td>
<td headers="Clinical-utility  estimate" class="gt_row gt_right gt_striped">0.357</td>
<td headers="Clinical-utility  ci_95" class="gt_row gt_left gt_striped">[0.334, 0.377]</td>
<td headers="Clinical-utility  target_value" class="gt_row gt_left gt_striped">1.000</td></tr>
    <tr><td headers="Clinical-utility  measure" class="gt_row gt_left">Expected cost (threshold = 10%, cost 9:1)</td>
<td headers="Clinical-utility  estimate" class="gt_row gt_right">0.041</td>
<td headers="Clinical-utility  ci_95" class="gt_row gt_left">[0.039, 0.042]</td>
<td headers="Clinical-utility  target_value" class="gt_row gt_left">0.000</td></tr>
    <tr class="gt_group_heading_row">
      <th colspan="4" class="gt_group_heading" scope="colgroup" id="Classification-(descriptive-pairs:-Sensitivity-&amp;amp;-Specificity-and-PPV-&amp;amp;-NPV-should-be-displayed-together)">Classification (descriptive pairs: Sensitivity &amp; Specificity and PPV &amp; NPV should be displayed together)</th>
    </tr>
    <tr class="gt_row_group_first"><td headers="Classification-(descriptive-pairs:-Sensitivity-&-Specificity-and-PPV-&-NPV-should-be-displayed-together)  measure" class="gt_row gt_left gt_striped">Sensitivity (threshold = 10%)</td>
<td headers="Classification-(descriptive-pairs:-Sensitivity-&-Specificity-and-PPV-&-NPV-should-be-displayed-together)  estimate" class="gt_row gt_right gt_striped">0.567</td>
<td headers="Classification-(descriptive-pairs:-Sensitivity-&-Specificity-and-PPV-&-NPV-should-be-displayed-together)  ci_95" class="gt_row gt_left gt_striped">[0.547, 0.584]</td>
<td headers="Classification-(descriptive-pairs:-Sensitivity-&-Specificity-and-PPV-&-NPV-should-be-displayed-together)  target_value" class="gt_row gt_left gt_striped">1.000</td></tr>
    <tr><td headers="Classification-(descriptive-pairs:-Sensitivity-&-Specificity-and-PPV-&-NPV-should-be-displayed-together)  measure" class="gt_row gt_left">Specificity (threshold = 10%)</td>
<td headers="Classification-(descriptive-pairs:-Sensitivity-&-Specificity-and-PPV-&-NPV-should-be-displayed-together)  estimate" class="gt_row gt_right">0.857</td>
<td headers="Classification-(descriptive-pairs:-Sensitivity-&-Specificity-and-PPV-&-NPV-should-be-displayed-together)  ci_95" class="gt_row gt_left">[0.853, 0.861]</td>
<td headers="Classification-(descriptive-pairs:-Sensitivity-&-Specificity-and-PPV-&-NPV-should-be-displayed-together)  target_value" class="gt_row gt_left">1.000</td></tr>
    <tr><td headers="Classification-(descriptive-pairs:-Sensitivity-&-Specificity-and-PPV-&-NPV-should-be-displayed-together)  measure" class="gt_row gt_left gt_striped">PPV (threshold = 10%)</td>
<td headers="Classification-(descriptive-pairs:-Sensitivity-&-Specificity-and-PPV-&-NPV-should-be-displayed-together)  estimate" class="gt_row gt_right gt_striped">0.231</td>
<td headers="Classification-(descriptive-pairs:-Sensitivity-&-Specificity-and-PPV-&-NPV-should-be-displayed-together)  ci_95" class="gt_row gt_left gt_striped">[0.220, 0.241]</td>
<td headers="Classification-(descriptive-pairs:-Sensitivity-&-Specificity-and-PPV-&-NPV-should-be-displayed-together)  target_value" class="gt_row gt_left gt_striped">1.000</td></tr>
    <tr><td headers="Classification-(descriptive-pairs:-Sensitivity-&-Specificity-and-PPV-&-NPV-should-be-displayed-together)  measure" class="gt_row gt_left">NPV (threshold = 10%)</td>
<td headers="Classification-(descriptive-pairs:-Sensitivity-&-Specificity-and-PPV-&-NPV-should-be-displayed-together)  estimate" class="gt_row gt_right">0.963</td>
<td headers="Classification-(descriptive-pairs:-Sensitivity-&-Specificity-and-PPV-&-NPV-should-be-displayed-together)  ci_95" class="gt_row gt_left">[0.961, 0.965]</td>
<td headers="Classification-(descriptive-pairs:-Sensitivity-&-Specificity-and-PPV-&-NPV-should-be-displayed-together)  target_value" class="gt_row gt_left">1.000</td></tr>
  </tbody>
  <tfoot>
    <tr class="gt_sourcenotes">
      <td class="gt_sourcenote" colspan="4"><span data-qmd-base64="KipIaWdobGlnaHRlZCBpbiBib2xkIChFc3NlbnRpYWwpOioqIENvcmUgdmFsaWRhdGlvbiBtZWFzdXJlcyByZWNvbW1lbmRlZCBmb3IgcHJpbWFyeSByZXBvcnRpbmcgaW4gY2xpbmljYWwgcHJlZGljdGlvbiBtb2RlbCBldmFsdWF0aW9ucyAoVmFuIENhbHN0ZXIgZXQgYWwuLCAyMDI1KS4gTm90ZTogQWxsIGVzdGltYXRlcyBhbmQgOTUlIGNvbmZpZGVuY2UgaW50ZXJ2YWxzIGFyZSBkZXNjcmlwdGl2ZSBzdW1tYXJpZXMgb2YgdmFsaWRhdGlvbiBwZXJmb3JtYW5jZSAobm90IGNvbmZpcm1hdG9yeSBoeXBvdGhlc2lzIHRlc3RzKSwgcmVwb3J0ZWQgdG8gdGhyZWUgZGVjaW1hbCBwbGFjZXMgKG9uZSBkZWNpbWFsIHBsYWNlIGZvciBsb2ctbGlrZWxpaG9vZCkgdG8gcHJlc2VydmUgaW50ZXJ2YWwgd2lkdGggaW4gbGFyZ2UgY29ob3J0cy4gQ29uZmlkZW5jZSBpbnRlcnZhbHMgYXJlIGNhbGN1bGF0ZWQgdXNpbmcgYW5hbHl0aWNhbCBtZXRob2RzIChsb2dpdC1iYXNlZCBmb3IgQVVST0MsIFBvaXNzb24gbG9nIGZvciBPL0UgcmF0aW8sIFdhbGQgZm9yIGNhbGlicmF0aW9uIGludGVyY2VwdCBhbmQgc2xvcGUpIGFuZCBwZXJjZW50aWxlIGJvb3RzdHJhcCAoMSwwMDAgcmVzYW1wbGVzKSBmb3IgbW9kZXJhdGUgY2FsaWJyYXRpb24sIG92ZXJhbGwgcGVyZm9ybWFuY2UsIGNsaW5pY2FsIHV0aWxpdHksIGFuZCBkZXNjcmlwdGl2ZSBjbGFzc2lmaWNhdGlvbiBtZWFzdXJlcy4gQ2xhc3NpZmljYXRpb24gbWVhc3VyZXMgKCoqU2Vuc2l0aXZpdHkgJiBTcGVjaWZpY2l0eSoqIGFuZCAqKlBQViAmIE5QVioqKSBzaG91bGQgYWx3YXlzIGJlIGRpc3BsYXllZCB0b2dldGhlciBhcyBwYWlycy4="><span class='gt_from_md'><strong>Highlighted in bold (Essential):</strong> Core validation measures recommended for primary reporting in clinical prediction model evaluations (Van Calster et al., 2025). Note: All estimates and 95% confidence intervals are descriptive summaries of validation performance (not confirmatory hypothesis tests), reported to three decimal places (one decimal place for log-likelihood) to preserve interval width in large cohorts. Confidence intervals are calculated using analytical methods (logit-based for AUROC, Poisson log for O/E ratio, Wald for calibration intercept and slope) and percentile bootstrap (1,000 resamples) for moderate calibration, overall performance, clinical utility, and descriptive classification measures. Classification measures (<strong>Sensitivity &amp; Specificity</strong> and <strong>PPV &amp; NPV</strong>) should always be displayed together as pairs.</span></span></td>
    </tr>
  </tfoot>
</table>
</div>
```

:::
:::


\newpage

### Navigating the Repository and Downloading Archives {#sec-app-repo-guide}

The clinical prediction model validation workflow and manuscript generation pipeline are hosted in an open-access repository at <https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow>. The repository is organized to separate user-facing external validation tools from the manuscript generation pipeline:

1. **User-facing validation tools (project root):**
   - `notebook_validation.qmd`: Quarto validation notebook with synchronized R and Python tabs for evaluating custom prediction models on tabular data.
   - `app.R`: Zero-code interactive Shiny web suite providing guided data validation, automated sample size adequacy planning, and exportable bundles.
   - `process_data/`: Contains preprocessed validation cohorts and the illustrative sample dataset (`validation_sample_2000.csv`).

2. **Manuscript and reproducible case study (`manuscript/`):**
   - `reproducible_workflow.qmd`: Quarto source for the complete peer-reviewed manuscript and GUSTO-I case study.
   - `run_manuscript.R`: Execution entry point that regenerates all manuscript figures, tables, and HTML/PDF documents.

Researchers and peer reviewers can download the complete codebase without requiring Git command-line tools by clicking the **Code** dropdown button on the repository home page and selecting **zip** under **Download source code** (@fig-app-repo-download), or via direct archive download at <https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow/-/archive/main/CPM_validation_workflow-main.zip>.

![Repository navigation and ZIP archive download on GitLab. Clicking the **Code** button reveals direct download links for the repository archive (`.zip`) alongside Git clone URLs (`SSH` and `HTTPS`).](screenshots/gitlab_download_zip.png){#fig-app-repo-download fig-alt="GitLab repository interface showing the project file directory and the expanded Code dropdown menu with the ZIP download option highlighted." width="95%"}

\newpage

### Interactive Model Validation via the CPM Validation Suite {#sec-app-shiny-guide}

For researchers preferring an interactive, zero-code environment, the **CPM Validation Suite** is deployed online at <https://lasaibarrenada-cpm-validation-suite.share.connect.posit.cloud> and can also be executed locally from an R terminal via `shiny::runApp("app.R")`.

The application guides users through data upload, sample size precision planning, flexible performance evaluation, and bundle export:

1. **Data selection, sample size adequacy planning, and predictor distributions (@fig-app-shiny-data-upload):**
   - Users can upload validation cohorts formatted as CSV, TSV, or RDS files, or click **Load Example Dataset** to evaluate the 2,000-participant GUSTO-I case study.
   - Dropdown selectors confirm observed binary outcomes (`0/1`) and estimated risks (`0 to 1`).
   - The application automatically benchmarks the validation sample against the three precision criteria of @rileyEvaluationClinicalPrediction2024a using `pmvalsampsize`, highlighting sample size adequacy for O/E ratio, calibration slope and AUROC.
   - Above the interactive dataset explorer, an exportable clinical predictor distribution table (matching @tbl-predictors) summarizes predictor characteristics across outcome groups with one-click CSV and HTML downloads.

2. **Flexible calibration and discrimination evaluation (@fig-app-shiny-cal):**
   - The **Calibration** tab visualizes flexible calibration curves (LOESS and restricted cubic splines) with pointwise 95% confidence intervals, plotted alongside the ideal 45-degree reference line.
   - Top-tier summary cards display key quantitative metrics with analytical 95% confidence intervals: AUROC, calibration intercept, calibration slope, and O/E ratio.
   - The `</> Code` button exposes executable R and Python code snippets pre-populated with active dataset parameters for transparent reporting.

3. **Clinical utility assessment via Decision Curve Analysis (@fig-app-shiny-dca):**
   - The **Decision Curves** tab calculates and plots the net benefit across clinically relevant decision thresholds, comparing the model against default "treat-all" and "treat-none" policies.
   - Tabular net benefit summaries can be inspected and exported directly as CSV.

4. **One-click reproducibility bundle export (@fig-app-shiny-repro):**
   - The **Reproducibility** tab packages all analytical results into a downloadable `.zip` archive (`validation_reproducible.zip`).
   - The bundle contains analysis-ready datasets (`validation_predictions_used.csv`), summary tables (CSV and HTML), high-resolution figures across multiple formats (PNG at 300 DPI, vector PDF, SVG, TIFF), and an R reproduction script.

![Interactive data exploration and baseline predictor distributions in the CPM Validation Suite. The interface displays the clinical predictor distribution table (matching @tbl-predictors of the manuscript) with CSV and HTML exports, situated above the interactive dataset explorer, following sample size benchmarking via `pmvalsampsize`.](screenshots/app_screenshot_data_exploration.png){#fig-app-shiny-data-upload fig-alt="CPM Validation Suite web application showing the Data Exploration tab with the predictor distribution table and interactive dataset explorer." width="95%"}

\newpage

![Interactive calibration curve evaluation in the CPM Validation Suite. Flexible calibration curves (LOESS) with 95% confidence intervals are displayed alongside summary metric cards (AUROC, calibration intercept, calibration slope, and O/E ratio) and code export modals.](screenshots/app_screenshot_calibration.png){#fig-app-shiny-cal fig-alt="CPM Validation Suite web application showing the Calibration tab with flexible calibration curve and summary metric cards." width="95%"}

\newpage

![Decision Curve Analysis in the CPM Validation Suite. The interface plots net benefit curves across threshold probabilities and provides a tabular net benefit summary with CSV export.](screenshots/app_screenshot_decision_curves.png){#fig-app-shiny-dca fig-alt="CPM Validation Suite web application showing the Decision Curves tab with net benefit curves and tabular summary." width="95%"}

\newpage

![Reproducibility bundle export in the CPM Validation Suite. The tab provides one-click download of the complete validation archive (`validation_reproducible.zip`), high-resolution figure exports, and Figure 1 validation panel previews.](screenshots/app_screenshot_reproducibility.png){#fig-app-shiny-repro fig-alt="CPM Validation Suite web application showing the Reproducibility tab with export buttons and Figure 1 preview." width="95%"}

\newpage

### Computational Environment and Session Information {#sec-app-session-info}

The following output records the R version, Quarto CLI version, operating system platform, and loaded package versions used to compile this manuscript (exact package hashes are locked in `renv.lock` and Python equivalents in `requirements.txt`):


::: {.cell}
::: {.cell-output .cell-output-stdout}

```
Quarto CLI version: 1.9.37 
```


:::

::: {.cell-output .cell-output-stdout}

```
R version 4.6.1 (2026-06-24 ucrt)
Platform: x86_64-w64-mingw32/x64
Running under: Windows 11 x64 (build 26200)

Matrix products: default
  LAPACK version 3.12.1

locale:
[1] LC_COLLATE=English_Belgium.utf8  LC_CTYPE=English_Belgium.utf8   
[3] LC_MONETARY=English_Belgium.utf8 LC_NUMERIC=C                    
[5] LC_TIME=English_Belgium.utf8    

time zone: Europe/Brussels
tzcode source: internal

attached base packages:
[1] stats     graphics  grDevices datasets  utils     methods   base     

other attached packages:
 [1] CalibrationCurves_3.1.0 rms_8.2-0               Hmisc_5.3-0            
 [4] pmvalsampsize_0.1.0     dcurves_0.5.1           gt_1.4.0               
 [7] synthpop_1.9-3          ggplot2_4.0.3           dplyr_1.2.1            
[10] pROC_1.19.1            

loaded via a namespace (and not attached):
  [1] splines_4.6.1             later_1.4.8              
  [3] tinytable_0.19.0          polspline_1.1.25         
  [5] tibble_3.3.1              merTools_1.0.0           
  [7] rpart_4.1.27              lifecycle_1.0.5          
  [9] Rdpack_2.6.6              gtsummary_2.6.1          
 [11] processx_3.10.0           globals_0.20.0           
 [13] Rsolnp_2.0.1              lattice_0.22-9           
 [15] MASS_7.3-65               backports_1.5.1          
 [17] magrittr_2.0.5            metafor_5.2-1            
 [19] sass_0.4.10               rmarkdown_2.32           
 [21] yaml_2.3.12               jquerylib_0.1.4          
 [23] httpuv_1.6.17             otel_0.2.0               
 [25] reticulate_1.47.0         minqa_1.2.8              
 [27] RColorBrewer_1.1-3        multcomp_1.4-32          
 [29] abind_1.4-8               purrr_1.2.2              
 [31] nnet_7.3-20               TH.data_1.1-5            
 [33] sandwich_3.1-3            lava_1.10                
 [35] rmutil_1.1.10             listenv_1.1.0            
 [37] arm_1.15-3                proto_1.0.0              
 [39] MatrixModels_0.5-4        parallelly_1.48.0        
 [41] commonmark_2.0.0          codetools_0.2-20         
 [43] coin_1.4-6                xml2_1.6.0               
 [45] tidyselect_1.2.1          shape_1.4.6.1            
 [47] farver_2.1.2              lme4_2.1-0               
 [49] broom.mixed_0.2.9.7       matrixStats_1.5.0        
 [51] stats4_4.6.1              mipfp_3.2.3              
 [53] base64enc_0.1-6           mathjaxr_2.0-0           
 [55] jsonlite_2.0.0            e1071_1.7-17             
 [57] Formula_1.2-6             survival_3.8-6           
 [59] iterators_1.0.14          foreach_1.5.2            
 [61] tools_4.6.1               cmprsk_2.2-12            
 [63] Rcpp_1.1.2                blme_1.0-8               
 [65] glue_1.8.1                prodlim_2026.03.11       
 [67] gridExtra_2.3.1           mgcv_1.9-4               
 [69] xfun_0.62                 ranger_0.18.0            
 [71] withr_3.0.3               numDeriv_2016.8-1.1      
 [73] fastmap_1.2.0             boot_1.3-32              
 [75] metabook_0.2-0            SparseM_1.84-2           
 [77] litedown_0.11             digest_0.6.39            
 [79] truncnorm_1.0-9           R6_2.6.1                 
 [81] mime_0.13                 colorspace_2.1-4         
 [83] riskRegression_2026.03.11 markdown_2.1             
 [85] tidyr_1.3.2               generics_0.1.4           
 [87] renv_1.2.3                data.table_1.18.6.1      
 [89] class_7.3-23              htmlwidgets_1.6.4        
 [91] pkgconfig_2.0.3           strucchange_1.6-0        
 [93] gtable_0.3.6              modeltools_0.2-25        
 [95] party_1.3-23              S7_0.2.2                 
 [97] furrr_0.4.0               htmltools_0.5.9          
 [99] broman_0.98               scales_1.4.0             
[101] png_0.1-9                 reformulas_0.4.4         
[103] knitr_1.52                rstudioapi_0.19.0        
[105] tzdb_0.5.0                coda_0.19-4.1            
[107] checkmate_2.3.4           nlme_3.1-169             
[109] nloptr_2.2.1              proxy_0.4-29             
[111] zoo_1.9-1                 cachem_1.1.0             
[113] stringr_1.6.0             KernSmooth_2.23-26       
[115] parallel_4.6.1            metadat_1.6-0            
[117] libcoin_1.0-13            foreign_0.8-91           
[119] pec_2025.06.24            pillar_1.11.1            
[121] grid_4.6.1                vctrs_0.7.3              
[123] promises_1.5.0            randomForest_4.7-1.2     
[125] xtable_1.8-8              cluster_2.1.8.2          
[127] htmlTable_2.5.0           evaluate_1.0.5           
[129] readr_2.2.0               meta_8.5-0               
[131] mvtnorm_1.4-2             cli_3.6.6                
[133] compiler_4.6.1            rlang_1.3.0              
[135] future.apply_1.21.0       labeling_0.4.3           
[137] timereg_2.0.7             classInt_0.4-11          
[139] RcppArmadillo_15.6.2-1    plyr_1.8.9               
[141] forcats_1.0.1             fs_2.1.0                 
[143] stringi_1.8.9             quarto_1.5.1             
[145] CompQuadForm_1.4.4        glmnet_5.2               
[147] quantreg_6.1              Matrix_1.7-5             
[149] mets_1.3.12               hms_1.1.4                
[151] future_1.80.0             cmm_1.0                  
[153] shiny_1.14.0              rbibutils_2.4.1          
[155] broom_1.0.13              bslib_0.12.0             
```


:::
:::






