# Project status

Last updated: 2026-10-13

## Current state

- Primary document: `binary_prediction_model_evaluation_R_only.qmd` (HTML and PDF both render without warnings or errors).
- Dedicated template: `template_validation_workflow.qmd` (HTML renders cleanly with full bootstrap and DCA).
- Target journal: Journal of Reproducible Statistics (https://jrepstat.fairpressjournals.com/).
- Entry point: `Rscript run_all.R` (HTML render with `--cache-refresh`).
- Nothing is committed to git.

## Done

- **Resolved Brier score vs. O/E ratio calculation & bootstrap CIs**:
  - Main calibration table now explicitly computes and reports Calibration-in-the-large, Calibration slope, O/E ratio (`mean(outcome) / mean(predicted_prob)`), and Brier score (`mean((outcome - predicted_prob)^2)`).
  - Bootstrap resampling chunk separately and correctly resamples both O/E ratio and Brier score.
  - Manuscript-generating prose chunk automatically interpolates valid estimates and 95% bootstrap CIs for both O/E ratio and Brier score.
  - Synchronized across both `binary_prediction_model_evaluation_R_only.qmd` and `template_validation_workflow.qmd`.
- **Removed internal draft scaffolding**:
  - Removed `# TODO before submission: add affiliations...` comment from YAML header.
  - Removed unfinished placeholder callout (`::: {.callout-note title="Before you start"} **Any other relevant point to mention here?** :::`).
- **Resilience to extreme probabilities**:
  - Replaced hard `stop()` on predicted probabilities with numerical boundary capping `[1e-4, 1 - 1e-4]` with informative warnings, safeguarding against exact 0/1 predictions from tree-based or penalized models while ensuring stable logit transformation.
- **Methodological justification for synthetic distance weights**:
  - Documented the distance metric formula $\sum ((Candidate_k - Target_k) / w_k)^2$ and provided explicit methodological justification for weights $w = (0.02, 0.20, 0.20, 0.02)$ as clinically comparable tolerance units (2% variation for bounded metrics AUROC/event rate vs. 0.20 for logit-scale regression intercept and slope).
- **Transparent missing data handling**:
  - Replaced silent complete-case row dropping with explicit participant count checks and an informative warning displaying the number and percentage of excluded records with missing outcome/prediction, accompanied by advice on multiple imputation.
- **Dependency management with renv**:
  - Activated automated `if (file.exists("renv.lock")) renv::restore(prompt = FALSE)` in reproducible setup chunks.
  - Documented `renv::init()` and `renv::snapshot()` workflows in README.md and the Reproducibility section.
- **Reframed manuscript identity**:
  - Restructured narrative in the Introduction and Methods/Results sections to frame the paper strictly as a Software/Methodology contribution, explicitly distinguishing the description of the reproducible tool from its automated manuscript outputs.
- Added a comprehensive project [README.md](c:/Users/u0158158/OneDrive - KU Leuven/KU Leuven/PhD/Projects/20260921_ReproTemplate/0_code/README.md).
- Added downloadable, clean standalone Quarto template `template_validation_workflow.qmd`.
- Styled download button with Bootstrap icons and PDF fallback.
- Enabled knitr caching (`#| cache: true`) on slow chunks.
- Relocated `sessionInfo()` to a collapsed appendix callout.

## Open items

- Author affiliations and reachable corresponding author email before final journal submission.
- Run `renv::snapshot()` if a frozen `renv.lock` is to be checked into source control.
- Verify the `barrenadaClusteredFlexibleCalibration2026` citation matches the intended sentence.
