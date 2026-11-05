# Project Status

## Current state

The extended performance measures table in the manuscript appendix (`manuscript/reproducible_workflow.qmd`) is formatted as **Table S1** (`#suppltbl-performance-measures-extended`), cleanly separating supplementary appendix tables from main-text tables. Discrimination confidence intervals for AUROC have been transitioned across all deliverables (manuscript, dual-language Quarto notebook, Shiny app, and README) from DeLong Wald intervals to logit-based confidence intervals (via delta method on the logit scale and inverse logit back-transformation, ensuring strict confinement within 0–1 and appropriate asymmetry). Calibration-in-the-large terminology has been unified to "Calibration intercept" across text, figures, and exported table schemas.

## Completed

- Re-designated Table 3 in the manuscript appendix to **Table S1** (`#suppltbl-performance-measures-extended`) using Quarto custom cross-reference float configuration (`key: suppltbl`, `reference-prefix: "Table S"`), and updated all in-text cross-references and UI badge labels accordingly.
- Replaced the DeLong 95% confidence interval for AUROC with a logit-based confidence interval across `manuscript/reproducible_workflow.qmd`, `notebook_validation.qmd` (R and Python tabs), and `app.R` (reactive validation results and downloadable reproduction script).
- Replaced the label "Calibration-in-the-large (CITL)" with "Calibration intercept" across user-facing narrative, table measure rows, and exported CSVs in all deliverables.
- Re-rendered both HTML (`reproducible_workflow.html`) and PDF (`reproducible_workflow.pdf`) formats cleanly via `manuscript/run_manuscript.R`.
- Added a future work paragraph to the Discussion section of `manuscript/reproducible_workflow.qmd` detailing planned methodological expansions (multiple imputation for principled missing-data handling, internal-external cross-validation and random-effects meta-analysis for clustered multi-center data, and time-to-event / survival prediction endpoints) and inviting external research contributions via the GitLab repository.
- Integrated an exportable clinical predictor distribution table in `app.R` above the Interactive Dataset Explorer, matching Table 1 of the manuscript with `gtsummary` formatting (stratified by outcome, overall cohort summary, continuous measures as median/IQR/range, categorical as n/%, bold labels).
- Added one-click CSV (`dl_pred_csv`) and HTML (`dl_pred_html`) download handlers, executable R/Python code modals (`btn_code_eda_pred`), and bundle exports (`predictor_summary.csv` and `predictor_summary.html` inside `validation_reproducible.zip`).
- Enriched `process_data/validation_sample_2000.csv` with the 8 GUSTO-I predictor columns (`age`, `sex`, `htn`, `killip`, `hyp`, `hrt`, `pmi`, `ste`) alongside `outcome` and `predicted_prob`, maintaining full 1-to-1 numerical parity.
- Captured an updated authentic screenshot of the Data Exploration tab showing the new predictor distribution table (`manuscript/screenshots/app_screenshot_data_exploration.png`) and updated manuscript appendix cross-references in `manuscript/reproducible_workflow.qmd`.
- Placed all authentic interface screenshots into the dedicated `manuscript/screenshots/` directory (`gitlab_download_zip.png`, `app_screenshot_data_exploration.png`, `app_screenshot_calibration.png`, `app_screenshot_decision_curves.png`, and `app_screenshot_reproducibility.png`).
- Fixed LaTeX page layout in `manuscript/reproducible_workflow.qmd` by configuring `gt` with `latex.use_longtable = TRUE`, compact padding, and proportional typography so Table S1 begins immediately beneath the Section 8.1 title on Page 24 rather than being separated across a page boundary.
- Authored Appendix B (`#sec-app-repo-guide`) and Appendix C (`#sec-app-shiny-guide`) in `manuscript/reproducible_workflow.qmd` with detailed explanations, image paths (`screenshots/...`), and figure cross-references.
- Verified parity check (`tests/parity_check.R`).
- **Added Maarten van Smeden (ORCID: 0000-0002-5529-1541) as 3rd author** to manuscript and notebook, with affiliation at University Medical Center Utrecht. Updated author order: Lasai Barreñada → Ewout W. Steyerberg → Maarten van Smeden → Ben Van Calster → Laure Wynants.
- **Standardized terminology: 'Predicted probabilities' → 'Estimated probabilities'** across all deliverables (manuscript, notebook, app, README), maintaining technical column name aliases (`predicted_prob`, `predicted_risk`, `predicted_probability`) in code.
- **Rewrote Target Population & Setting section** (lines 180–191 in `manuscript/reproducible_workflow.qmd`) to emphasize that validation cohorts need not match development populations; added explicit mention of deployment context and link to targeted/generalizability validation concepts.
- **Rewrote Missing Data Strategy section** (lines 200–214) to reflect deployment-dependent decision-making: imputation when deployment handles missing data this way, complete-case analysis when model assumes complete data at deployment, with explicit trade-offs and requirements for transparency.
- **Simplified design goal statement** (line 2018) from prescriptive "accommodate diverse backgrounds" to active "serve researchers with diverse technical expertise, including epidemiologists, clinicians, and biostatisticians, regardless of programming experience."
- **Improved participant characteristics description** (lines 255–257) with clearer logic, simplified phrasing, and explicit note that workflow skips characteristics table when only outcome and probability columns are provided.
- **Comprehensive audit completed**: verified all terminology updates, author consistency, section rewrites, and synchronization across manuscript, notebook, app, and README.

## Open items

- No follow-up items identified for this documentation change.
