# Reproducible Workflow for Validating a Binary Clinical Prediction Model

This repository provides an executable, end-to-end reproducible workflow and manuscript template in [Quarto](https://quarto.org/) and [R](https://www.r-project.org/) for externally validating clinical prediction models with a binary outcome.

The workflow follows methodological guidance from [TRIPOD+AI](https://doi.org/10.1136/bmj-2023-078378), [PROBAST+AI](https://doi.org/10.1136/bmj-2024-082505), and [Van Calster et al. (2025)](https://doi.org/10.1016/j.landig.2025.100916), covering discrimination, calibration (with closed-form analytical confidence intervals), clinical utility (decision curve analysis), and shareable synthetic data generation using `synthpop`.

---

## Repository Structure

```text
.
├── binary_prediction_model_evaluation_R_only.qmd  # Primary executable manuscript document
├── binary_prediction_model_evaluation_R_only.html / .pdf  # Rendered article (tracked)
├── template_validation_workflow.qmd               # Clean, standalone template for custom data (all choices are YAML params)
├── app.R                                          # Interactive Shiny application for point-and-click validation
├── run_all.R                                      # Entry-point script to regenerate all outputs
├── .gitlab-ci.yml                                 # CI: clean-R render of the article (HTML+PDF) and the template
├── reproducible.bib                               # Bibliography used by the article (bibliography metadata)
├── code-comparison.css                            # Styling for HTML report
├── README.md  LICENSE  ReproducibleTemplate.Rproj # Documentation, license, RStudio project
├── STATUS.md                                      # Project status and development log
├── manuscript_reproducible/                       # Shareable article bundle (data, figures, tables), rebuilt on every render
├── renv.lock / renv/ / .Rprofile                  # Locked package environment
├── requirements.txt                              # Python dependencies for the template Python tab
├── .github/                                       # Copilot instructions and Quarto authoring skill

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
  "gtsummary",
  "dcurves",
  "CalibrationCurves",
  "synthpop",
  "renv",
  "reticulate"
))
```

- **Python** (optional, >= 3.10; used for the Python tab in `template_validation_workflow.qmd`):
  Set up a virtual environment in the project directory:
  ```bash
  python -m venv .venv
  # Windows
  .\.venv\Scripts\pip install -r requirements.txt
  # macOS / Linux
  .venv/bin/pip install -r requirements.txt
  ```
  When rendering via Quarto, `reticulate` automatically discovers `.venv/`.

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

### 3. Interactive Web Application (`app.R`)

To validate models interactively via a point-and-click graphical interface in your browser:

```r
shiny::runApp("app.R")
# Or open app.R in RStudio and click "Run App"
```

The Shiny application provides:
- **Full-page Getting Started guide**: A distraction-free, step-by-step landing page explaining how to format data and navigate the 4 evaluation pillars, with no sidebar or topbar.
- **Zero-code file upload**: Easy upload for custom validation datasets (CSV, TSV, or RDS) with automatic column guessing.
- A **"Load Example Dataset"** one-click button to explore with the study validation cohort immediately.
- **Compact Top Metric Ribbon**: A space-saving ribbon displaying real-time summary indicators (Sample Size, Event Rate, AUROC, CITL, Calibration Slope, O/E Ratio) on all analysis tabs.
- **Consolidated Performance Summary Table** matching recommended validation standards (Van Calster et al., 2025) with CSV and HTML exports.
- **Mirrored Estimated-Risk Histograms** and violin plots with individual observations.
- **Discrimination Plots**: Classification curves (Sensitivity and Specificity across thresholds) and ROC curves.
- **Flexible Calibration Curves**: LOESS and Restricted Cubic Splines (RCS) using `CalibrationCurves::valProbggplot` with embedded metrics (`size = 2.3`, `dostats = TRUE`).
- **Decision Curve Analysis (DCA)**: Net benefit curves against treat-all / treat-none strategies and detailed threshold tables.
- **Optional Synthetic Data Synthesis**: Generate shareable, privacy-preserving proxy datasets using `synthpop`.
- **Reproducibility Export Suite**: Download a complete `validation_reproducible.zip` bundle with analysis data, tables, and 300 DPI publication figures.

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
3. **Set the parameters.** All user decisions are Quarto `params:` in the YAML header of `template_validation_workflow.qmd`; edit them there or override them at render time with `-P name:value`:

   | Parameter | Default | Meaning |
   |---|---|---|
   | `data_path` | `process_data/intermediate_validation_results.csv` | Validation CSV |
   | `use_file_chooser` | `false` | `true` opens a file dialog (interactive R/RStudio only; ignored otherwise) |
   | `digits` | `2` | Decimals in tables |
   | `threshold_min`, `threshold_max`, `threshold_step` | `0.01`, `0.99`, `0.01` | Decision-curve threshold range (set to clinically reasonable values) |
   | `generate_synthetic_data` | `false` | `true` creates an illustrative `synthpop` synthetic copy of the chosen file |
   | `synthetic_replicates` | `100` | Number of synthetic candidates (closest to observed performance is kept) |
   | `synthetic_seed` | `20261016` | Seed for synthetic-data generation |
   | `run_python` | `true` | Set `false` to skip executing Python chunks (e.g. if Python is not installed) |

   The template provides **linked R and Python tabs** across every analysis step; selecting a language in any tab synchronizes the entire document.

   **One-line runner (R)** (needs [Quarto](https://quarto.org/docs/get-started/) installed, and `install.packages("quarto")` in R):
   ```r
   quarto::quarto_render(
     "template_validation_workflow.qmd",
     execute_params = list(
       data_path = file.choose(),
       use_file_chooser = FALSE,
       generate_synthetic_data = TRUE
     )
   ); message(
     "Done. Report: ", normalizePath("template_validation_workflow.html"),
     "\nResults (data, figures, tables): ", normalizePath("validation_reproducible")
   )
   ```

   **One-line runner (Python)**:
   ```python
   import subprocess
   from pathlib import Path
   from tkinter import Tk, filedialog

   Tk().withdraw()
   data_path = filedialog.askopenfilename(title="Choose the validation CSV")
   subprocess.run([
       "quarto", "render", "template_validation_workflow.qmd",
       "-P", f"data_path:{data_path}",
       "-P", "use_file_chooser:false",
       "-P", "generate_synthetic_data:true"
   ], check=True)
   print("Done. Report:", Path("template_validation_workflow.html").resolve())
   print("Results (R):", Path("validation_reproducible").resolve())
   print("Results (Python):", Path("validation_reproducible_python").resolve())
   ```
4. **Understand the automatic input checks** (the run stops with an informative error if they fail):
   - Outcome and probability columns are detected through the aliases above; missing, ambiguous or duplicated candidate columns raise an error.
   - Both columns are normalised to `outcome` and `predicted_prob`.
   - Rows with missing values are excluded (complete-case, with a warning reporting how many).
   - The outcome must be coded 0/1 and contain both classes.
   - Probabilities outside (0, 1) are bounded to [1e-4, 1 - 1e-4] with a warning.
5. **Adjust the analysis settings** where needed:
   - `digits` and the decision-curve threshold range are parameters (step 3); `primary_color` and `secondary_color` are in the aesthetics chunk.
   - Calibration plot options in the calibration chunk (`logistic.cal = TRUE` for smaller datasets, `CL.smooth = "lines"`); both LOESS and restricted cubic spline curves are produced.
6. **Render or run**:
   ```bash
   quarto render template_validation_workflow.qmd
   ```
   Use `--cache-refresh` to recompute everything without cached results. Outputs are written to `process_data/`, `tables/` and `figures/`, and collected in the shareable folder `validation_reproducible/` (`data/`, `figures/`, `tables/`), which is rebuilt on every run and shown in the section "Where the results are saved" (see [Generated Artifacts](#generated-artifacts)).
7. **Interpret and report**: the template covers the predicted-risk distribution, discrimination, calibration and decision-curve analysis. It does not replace TRIPOD+AI/PROBAST+AI reporting, and clustered data need specialised methods that are not included.

The template includes an optional synthetic-data (`synthpop`) section, enabled with `generate_synthetic_data: true`; it is illustrative only and not a privacy guarantee. The `synthetic_*` files below are only produced when it is enabled (and by the main manuscript).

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
- **Shareable Reproducibility Bundles**:
  - `manuscript_reproducible/` (primary article, tracked)
  - `validation_reproducible/` (template R validation run, ignored in git)
  - `validation_reproducible_python/` (template Python validation run, ignored in git)
- **Python Equivalents**:
  - Python performance tables are written to `tables/python/`
  - Python figures are written to `figures/python/`
  - Python analysis-ready data is written to `process_data/python/`

---

## Disclosures & Target Journal

This project is prepared for submission to the **Journal of Reproducible Statistics** ([https://jrepstat.fairpressjournals.com/](https://jrepstat.fairpressjournals.com/)).

- **Repository**: [https://gitlab.kuleuven.be/sdpm/binary_validation_template](https://gitlab.kuleuven.be/sdpm/binary_validation_template)
- **Funding**: LB is supported by Research Foundation Flanders (FWO) grant 12A8F27N.
