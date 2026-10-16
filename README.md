# Reproducible Workflow for Validating a Binary Clinical Prediction Model

This repository provides an executable, end-to-end reproducible workflow and manuscript template in [Quarto](https://quarto.org/) and [R](https://www.r-project.org/) for externally validating clinical prediction models with a binary outcome.

The workflow follows methodological guidance from [TRIPOD+AI](https://doi.org/10.1136/bmj-2023-078378), [PROBAST+AI](https://doi.org/10.1136/bmj-2024-082505), and [Van Calster et al. (2025)](https://doi.org/10.1016/j.landig.2025.100916), covering discrimination, calibration (with closed-form analytical confidence intervals), clinical utility (decision curve analysis), and shareable synthetic data generation using `synthpop`.

---

## Repository Structure

```text
.
├── binary_prediction_model_evaluation_R_only.qmd  # Primary executable manuscript document
├── template_validation_workflow.qmd               # Clean, standalone template for custom data
├── run_all.R                                      # Entry-point script to regenerate all outputs
├── .gitlab-ci.yml                                 # CI: clean-R render of the article (HTML+PDF) and the template
├── 2026XXXX_Repro.bib                             # Bibliography file
├── code-comparison.css                            # Styling for HTML report
├── STATUS.md                                      # Project status and development log
├── manuscript_reproducible/                       # Shareable bundle (data, figures, tables), rebuilt on every render
├── renv.lock / renv/ / .Rprofile                  # Locked package environment
├── .github/                                       # Copilot instructions and Quarto authoring skill
│
│   Regenerated on render and not tracked by git (see .gitignore):
├── raw_data/  process_data/  tables/  figures/    # Intermediate data, tables and figures
└── *_cache/  *_files/  .quarto/                   # Quarto/knitr caches and render intermediates
```

---

## Quick Start

### 1. Requirements

- **R** (>= 4.3 recommended)
- **Quarto CLI** (>= 1.4)
- **LaTeX / TinyTeX** (if rendering to PDF)

Required R packages:
```r
install.packages(c(
  "pROC",
  "dplyr",
  "ggplot2",
  "gt",
  "dcurves",
  "CalibrationCurves",
  "synthpop",
  "renv"
))
```

To lock down the exact dependency tree for strict reproduction with `renv`:
```r
renv::init()     # initialize or snapshot local library
renv::snapshot() # capture package versions into renv.lock
```
When `renv.lock` is present, the workflow automatically runs `renv::restore(prompt = FALSE)` during execution.

### 2. Reproduce the Full Manuscript

To regenerate all results, figures, tables, and the manuscript from scratch:

```bash
Rscript run_all.R
```

Or render directly with Quarto:

```bash
quarto render binary_prediction_model_evaluation_R_only.qmd --cache-refresh
```

---

## Using the Minimal Validation Template (`template_validation_workflow.qmd`)

If you want to validate your own clinical prediction model on your dataset:

1. **Get the template**:
   - Use [`template_validation_workflow.qmd`](./template_validation_workflow.qmd) from this repository (or download it via the button in the rendered HTML manuscript).
2. **Prepare your data**:
   - Save your validation cohort as a CSV file in `process_data/` (or any path of your choice).
   - Ensure the CSV has one row per participant and at least two columns:
     - **Observed binary outcome** (`0` or `1`): Column name can be `outcome`, `y`, `event`, `target`, `observed`, or `status`.
     - **Predicted probability** (strictly between `0` and `1`): Column name can be `predicted_prob`, `p`, `risk`, `prediction`, `predicted_risk`, `probability`, or `predicted_probability`.
   - Keep unprocessed source files in `raw_data/` and never edit them; do any cleaning in a separate script.
3. **Configure the input path** in the `setup` chunk of `template_validation_workflow.qmd`:
   - Set `data_path <- "process_data/your_file.csv"` and `use_file_chooser <- FALSE` for non-interactive rendering.
   - Or keep `use_file_chooser <- TRUE` to pick the file in a dialog when running interactively in RStudio/R (ignored when rendering from the command line).
4. **Understand the automatic input checks** (the run stops with an informative error if they fail):
   - Outcome and probability columns are detected through the aliases above; missing, ambiguous or duplicated candidate columns raise an error.
   - Both columns are normalised to `outcome` and `predicted_prob`.
   - Rows with missing values are excluded (complete-case, with a warning reporting how many).
   - The outcome must be coded 0/1 and contain both classes.
   - Probabilities outside (0, 1) are bounded to [1e-4, 1 - 1e-4] with a warning.
5. **Adjust the analysis settings** where needed:
   - `digits`, `primary_color` and `secondary_color` in the aesthetics chunk.
   - `thresholds` in the decision-curve chunk: set it to the range of clinically reasonable thresholds for your use case.
   - Calibration plot options in the calibration chunk (`logistic.cal = TRUE` for smaller datasets, `CL.smooth = "lines"`); both LOESS and restricted cubic spline curves are produced.
6. **Render or run**:
   ```bash
   quarto render template_validation_workflow.qmd
   ```
   Use `--cache-refresh` to recompute everything without cached results. Outputs are written to `process_data/`, `tables/` and `figures/`, and collected in the shareable folder `validation_reproducible/` (`data/`, `figures/`, `tables/`), which is rebuilt on every run and shown in the section "Where the results are saved" (see [Generated Artifacts](#generated-artifacts)).
7. **Interpret and report**: the template covers the predicted-risk distribution, discrimination, calibration and decision-curve analysis. It does not replace TRIPOD+AI/PROBAST+AI reporting, and clustered data need specialised methods that are not included.

The template does not include the synthetic-data (`synthpop`) section; that part lives only in the main manuscript document.

---

## Generated Artifacts

When rendered, the workflow exports:
- **Performance Tables** (`tables/`):
  - `cohort_summary.csv` & `.html`
  - `discrimination_results.csv` & `.html` (AUROC with 95% DeLong CI)
  - `calibration_results.csv` & `.html` (CITL, slope, O/E ratio with closed-form 95% CIs)
  - `decision_curve_results.csv` (Net benefit across decision thresholds)
  - `synthetic_performance_comparison.csv` & `.html`
- **Figures** (`figures/`):
  - `risk_distribution.png` & `risk_distribution_violin.png` (Predicted-risk distribution by outcome)
  - `calibration.png` & `calibration2.png` (Flexible calibration curves with LOESS and restricted cubic spline smoothing)
  - `decision_curve.png` (Decision curve analysis comparing model vs. treat-all vs. treat-none)
  - `synthetic_distribution.png` (Density comparison of observed vs. synthetic data)

---

## Disclosures & Target Journal

This project is prepared for submission to the **Journal of Reproducible Statistics** ([https://jrepstat.fairpressjournals.com/](https://jrepstat.fairpressjournals.com/)).

- **Repository**: [https://gitlab.kuleuven.be/sdpm/bvcstats/binary_validation_template](https://gitlab.kuleuven.be/sdpm/bvcstats/binary_validation_template)
- **Funding**: LB is supported by Research Foundation Flanders (FWO) grant 12A8F27N.
