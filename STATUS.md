# Project Status

## Current state

The manuscript (`manuscript/reproducible_workflow.qmd`) features an expanded future work discussion outlining methodological extensions for multiple imputation, clustered multi-center validation, and survival/time-to-event outcomes, with an open invitation for community contributions. The CPM Validation Suite Shiny application (`app.R`) includes an exportable baseline predictor distribution table matching Table 1 of the manuscript, positioned directly above the interactive dataset explorer with CSV, HTML, and reproducible code exports. The manuscript appendix includes updated high-resolution screenshots stored in `manuscript/screenshots/`, and the extended performance measures table (Table 3) flows contiguously beneath the Appendix section title.

## Completed

- Added a future work paragraph to the Discussion section of `manuscript/reproducible_workflow.qmd` detailing planned methodological expansions (multiple imputation for principled missing-data handling, internal-external cross-validation and random-effects meta-analysis for clustered multi-center data, and time-to-event / survival prediction endpoints) and inviting external research contributions via the GitLab repository.
- Integrated an exportable clinical predictor distribution table in `app.R` above the Interactive Dataset Explorer, matching Table 1 of the manuscript with `gtsummary` formatting (stratified by outcome, overall cohort summary, continuous measures as median/IQR/range, categorical as n/%, bold labels).
- Added one-click CSV (`dl_pred_csv`) and HTML (`dl_pred_html`) download handlers, executable R/Python code modals (`btn_code_eda_pred`), and bundle exports (`predictor_summary.csv` and `predictor_summary.html` inside `validation_reproducible.zip`).
- Enriched `process_data/validation_sample_2000.csv` with the 8 GUSTO-I predictor columns (`age`, `sex`, `htn`, `killip`, `hyp`, `hrt`, `pmi`, `ste`) alongside `outcome` and `predicted_prob`, maintaining full 1-to-1 numerical parity.
- Captured an updated authentic screenshot of the Data Exploration tab showing the new predictor distribution table (`manuscript/screenshots/app_screenshot_data_exploration.png`) and updated manuscript appendix cross-references in `manuscript/reproducible_workflow.qmd`.
- Placed all authentic interface screenshots into the dedicated `manuscript/screenshots/` directory (`gitlab_download_zip.png`, `app_screenshot_data_exploration.png`, `app_screenshot_calibration.png`, `app_screenshot_decision_curves.png`, and `app_screenshot_reproducibility.png`).
- Fixed LaTeX page layout in `manuscript/reproducible_workflow.qmd` by configuring `gt` with `latex.use_longtable = TRUE`, compact padding, and proportional typography so Table 3 begins immediately beneath the Section 8.1 title on Page 24 rather than being separated across a page boundary.
- Authored Appendix B (`#sec-app-repo-guide`) and Appendix C (`#sec-app-shiny-guide`) in `manuscript/reproducible_workflow.qmd` with detailed explanations, image paths (`screenshots/...`), and figure cross-references.
- Re-rendered the complete manuscript in both HTML (`reproducible_workflow.html`) and PDF (`reproducible_workflow.pdf`) with zero errors.
- Verified parity check (`tests/parity_check.R`).

## Open items

- No follow-up items identified for this documentation change.
