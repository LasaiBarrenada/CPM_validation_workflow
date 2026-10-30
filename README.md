# Reproducible Workflow for Validating a Binary Clinical Prediction Model


[![License: CC BY-NC 4.0](https://img.shields.io/badge/License-CC%20BY--NC%204.0-lightgrey.svg)](https://creativecommons.org/licenses/by-nc/4.0/)
[![R](https://img.shields.io/badge/R-%E2%89%A5%204.5-276DC3.svg?logo=r&logoColor=white)](https://www.r-project.org/)
[![Launch Shiny app](https://img.shields.io/badge/Shiny-Launch%20app-2A6EBB.svg?labelColor=1F2937)](https://01a182fe-6635-c467-46c2-299f5e4d3230.share.connect.posit.cloud)
[![Notebook](https://img.shields.io/badge/Quarto-Notebook-F0AB00.svg?logo=quarto&logoColor=white&labelColor=1F2937)](./notebook_validation.qmd)
[![GitLab Repository](https://img.shields.io/badge/GitLab-Repository-FC6D26.svg?logo=gitlab&logoColor=white&labelColor=1F2937)](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow)
![Article DOI forthcoming](https://img.shields.io/badge/Article%20DOI-forthcoming-64748B.svg?labelColor=1F2937)


This repository provides an executable, end-to-end reproducible workflow, interactive web application, and manuscript template in [Quarto](https://quarto.org/) and [R](https://www.r-project.org/) for externally validating clinical prediction models with a binary outcome.

The workflow follows methodological guidance from [TRIPOD+AI](https://doi.org/10.1136/bmj-2023-078378), [PROBAST+AI](https://doi.org/10.1136/bmj-2024-082505), and [Van Calster et al. (2025)](https://doi.org/10.1016/j.landig.2025.100916), covering the four core validation pillars: predicted risk distribution, discrimination, calibration (with closed-form analytical confidence intervals), and clinical utility (decision curve analysis), complemented by shareable synthetic data generation using `synthpop`.

---

## Repository Structure

```text
.
├── reproducible_workflow.qmd                      # Primary executable manuscript document
├── reproducible_workflow.html                     # Rendered article HTML (tracked)
├── reproducible_workflow.pdf                      # Rendered article PDF via LuaLaTeX (tracked)
├── notebook_validation.qmd                       # Clean, standalone validation notebook for custom data (YAML params, R & Python tabs)
├── app.R                                          # Interactive Shiny application for point-and-click validation
├── deploy_shiny.R                                 # Deployment script for Posit Cloud / rsconnect
├── run_all.R                                      # Entry-point script to regenerate all manuscript outputs
├── .gitlab-ci.yml                                 # CI: dual-pipeline validating manuscript (HTML+PDF) and template (R+Python)
├── reproducible.bib                               # Bibliography metadata used by the manuscript
├── code-comparison.css                            # Styling for HTML reports and tabbed code comparison
├── README.md  LICENSE  ReproducibleTemplate.Rproj # Documentation, license, RStudio project
├── STATUS.md                                      # Project status and development log
├── manuscript_reproducible/                       # Shareable article bundle (data, figures, tables), rebuilt on every render
├── process_data/                                  # Intermediate analysis datasets & demo validation samples
├── renv.lock / renv/ / .Rprofile                  # Locked R package environment
├── requirements.txt                              # Locked Python dependencies for template Python tabs
└── .github/                                       # Copilot instructions and Quarto authoring skills
```

---

## Quick Start

### 1. Requirements

- **R** (>= 4.3 recommended, verified with R 4.5.2)
- **Quarto CLI** (>= 1.4)
- **LaTeX / TinyTeX** (required for PDF compilation via LuaLaTeX)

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
  "patchwork",
  "renv",
  "reticulate"
))
```

- **Python** (optional, >= 3.10; used for the linked Python tab in `notebook_validation.qmd`):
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

To regenerate all results, figures, tables, and the complete manuscript (both HTML and PDF) from scratch:

```bash
Rscript run_all.R
```

Or render directly with Quarto:

```bash
quarto render reproducible_workflow.qmd --cache-refresh
```

### 3. Interactive Web Application (`app.R`)

To validate prediction models interactively via a point-and-click graphical interface in your browser:

```r
shiny::runApp("app.R")
# Or open app.R in RStudio and click "Run App"
```

The Shiny application provides:
- **Full-page Getting Started Guide**: A distraction-free landing page detailing required data structure (observed binary outcome and predicted probabilities) and navigating the 4 evaluation pillars.
- **Unconstrained User File Upload**: Upload custom validation datasets (CSV, TSV, or RDS) with automatic column-name detection; user-uploaded datasets are analyzed in full without truncation.
- **Fast One-Click Demo Dataset**: Instant exploration using a representative 2,000-row validation cohort (`process_data/validation_sample_2000.csv`) to prevent container memory or timeout limits on cloud hosting.
- **Compact Top Metric Ribbon**: A persistent summary ribbon displaying sample size ($N$), event rate, AUROC, CITL, Calibration Slope, and O/E Ratio across all analysis tabs.
- **Harmonized Visualizations**:
  - Mirrored predicted-risk histograms and violin plots formatted strictly with decimal limits `0.0`–`1.0`.
  - Flexible calibration curves (LOESS and restricted cubic splines) styled with `theme_classic()`, solid ideal line ($y=x$), semi-transparent shaded 95% confidence bands (`alpha = 0.22`), and no distracting spike rugs.
  - Coordinate zoom toggle focusing dynamically on the 99th percentile of predicted risks while maintaining a clean square aspect ratio.
  - Decision Curve Analysis (DCA) with net benefit curves against treat-all and treat-none strategies.
- **Consolidated Performance Summary**: Tables matching Van Calster et al. (2025) standards with downloadable CSV and HTML formats.
- **Privacy-Preserving Synthetic Data**: Optional synthesis of validation datasets using `synthpop` for secure data sharing.
- **Reproducibility Export Suite**: Download a complete `validation_reproducible.zip` bundle containing analysis datasets, formatted tables, and 300 DPI publication-ready figures.
- **Cloud Deployment Ready**: Accompanied by [`deploy_shiny.R`](./deploy_shiny.R) for direct deployment to Posit Cloud (`connect.posit.cloud`) and shinyapps.io.

---

## Validation Framework & Modernized Visualizations

The workflow implements modern clinical validation standards across four foundational pillars:

```text
┌─────────────────────────────────────────────────────────────────────────────┐
│                           4 VALIDATION PILLARS                              │
├───────────────────────┬────────────────────────┬────────────────────────────┤
│ 1. Risk Distribution  │ 2. Discrimination      │ 3. Calibration             │
│ - Mirrored Histograms │ - AUROC (DeLong 95% CI)│ - Calibration-in-the-large │
│ - Violin Plots [0, 1] │ - Sensitivity / Spec.  │ - Calibration Slope        │
│                       │   Classification Curves│ - Observed/Expected Ratio  │
│                       │                        │ - Flexible RCS Curve       │
├───────────────────────┴────────────────────────┴────────────────────────────┤
│ 4. Clinical Utility: Decision Curve Analysis (Net Benefit vs. Treat All/None)│
└─────────────────────────────────────────────────────────────────────────────┘
```

### Composite Multi-Panel Figures

1. **Integrated 3-Panel Validation Figure (`Figure 2` / `validation_panel.png`, `validation_panel.pdf`)**:
   - **Panel A (Predicted Risk Distribution)**: Mirrored count histograms and violin plots stratified by observed outcome, with estimated risk scaled strictly in standard decimal format (`0.0` to `1.0`, without percentage signs).
   - **Panel B (Flexible Calibration Curve)**: Restricted cubic splines (RCS) model with 4 knots, styled via `theme_classic()`. Features a semi-transparent shaded 95% confidence ribbon (`geom_ribbon(alpha = 0.22)`), a solid red ideal diagonal line ($y=x$), rugged spikes removed, and plot coordinates dynamically bounded to the 99th percentile of predicted risks (`max_val`) for visual focus on the relevant clinical range.
   - **Panel C (Clinical Utility)**: Decision curve analysis displaying net benefit across threshold probabilities ($0.01$ to $0.99$), overlaid with treat-all and treat-none reference strategies.

2. **Unified 5-Panel Synthetic Evaluation Figure (`Figure 4` / `synthetic_panel.png`)**:
   - Multi-panel composite replacing standalone static tables, comparing the observed validation cohort with the privacy-preserving synthetic cohort generated via `synthpop` (CART method).
   - Panels integrate predicted-risk density overlays, comparative flexible calibration curves, decision curves, and an embedded summary table of discrimination and calibration metrics.

---

## Using the Validation Notebook (`notebook_validation.qmd`)

If you want to validate your own clinical prediction model on your dataset:

1. **Get the notebook**:
   - Use [`notebook_validation.qmd`](./notebook_validation.qmd) from this repository (or download it via the button in the rendered HTML manuscript).
2. **Prepare your data**:
   - Save your validation cohort as a CSV file in `process_data/` (or any path of your choice).
   - Ensure the CSV has one row per participant and at least two columns:
     - **Observed binary outcome** (`0` or `1`): Column name can be `outcome`, `y`, `event`, `target`, `observed`, or `status`.
     - **Predicted probability** (strictly between `0` and `1`): Column name can be `predicted_prob`, `p`, `risk`, `prediction`, `predicted_risk`, `probability`, or `predicted_probability`.
   - Keep unprocessed source files in `raw_data/` and never edit them; do any cleaning in a separate script.
3. **Set the parameters.** All user decisions are Quarto `params:` in the YAML header of `notebook_validation.qmd`; edit them there or override them at render time with `-P name:value`:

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

   The notebook provides **linked R and Python tabs** across every analysis step; selecting a language in any tab synchronizes the entire document.

   **One-line runner (R)** (requires Quarto installed, and `install.packages("quarto")` in R):
   ```r
   quarto::quarto_render(
     "notebook_validation.qmd",
     execute_params = list(
       data_path = file.choose(),
       use_file_chooser = FALSE,
       generate_synthetic_data = TRUE
     )
   ); message(
     "Done. Report: ", normalizePath("notebook_validation.html"),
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
       "quarto", "render", "notebook_validation.qmd",
       "-P", f"data_path:{data_path}",
       "-P", "use_file_chooser:false",
       "-P", "generate_synthetic_data:true"
   ], check=True)
   print("Done. Report:", Path("notebook_validation.html").resolve())
   print("Results (R):", Path("validation_reproducible").resolve())
   print("Results (Python):", Path("validation_reproducible_python").resolve())
   ```

4. **Understand the automatic input checks** (the run stops with an informative error if they fail):
   - Outcome and probability columns are detected through supported aliases; missing, ambiguous, or duplicate candidate columns raise an error.
   - Both columns are normalised to `outcome` and `predicted_prob`.
   - Rows with missing values are excluded (complete-case, with a warning reporting how many).
   - The outcome must be coded 0/1 and contain both classes.
   - Probabilities outside (0, 1) are bounded to [1e-4, 1 - 1e-4] with a warning.
5. **Adjust analysis settings where needed**:
   - `digits` and the decision-curve threshold range are parameters (step 3); `primary_color` and `secondary_color` are configured in the aesthetics chunk.
   - Flexible calibration curves (LOESS and RCS) are produced with shaded confidence intervals and standardized coordinates.
6. **Render or run**:
   ```bash
   quarto render notebook_validation.qmd
   ```
   Use `--cache-refresh` to recompute everything without cached results. Outputs are written to `process_data/`, `tables/`, and `figures/`, and collected in the shareable folder `validation_reproducible/` (and `validation_reproducible_python/`).
7. **Interpret and report**: The notebook covers predicted-risk distribution, discrimination, calibration, and clinical utility. It does not replace TRIPOD+AI/PROBAST+AI reporting, and clustered data require specialized methods.

---

## Continuous Integration & Automated Testing

The repository includes a comprehensive GitLab CI pipeline ([`.gitlab-ci.yml`](./.gitlab-ci.yml)) running on `rocker/r-ver:4.5.2`:

- **Job `render-article`**:
  - Restores project dependencies using `renv.lock`.
  - Configures TinyTeX and runs `tlmgr update --self` (with fallback to `update-tlmgr-latest.sh`) to eliminate version-lock issues against rolling CTAN mirrors.
  - Verifies all required LaTeX packages (`luatexbase`, `ctablestack`, `fvextra`, `lineno`).
  - Executes `Rscript run_all.R`, verifying clean compilation of both `reproducible_workflow.html` and `reproducible_workflow.pdf` via LuaLaTeX, and checks all artifacts in `manuscript_reproducible/`.
- **Job `render-notebook`**:
  - Provisions Python dependencies via `requirements.txt`.
  - Renders `notebook_validation.qmd` with `-P run_python:true`.
  - Verifies that both R (`validation_reproducible/`) and Python (`validation_reproducible_python/`) output tables and figures are generated and match.

---

## Generated Artifacts

When rendered, the workflow exports:

- **Performance Tables** (`tables/`):
  - `cohort_summary.csv` & `.html`: Cohort size, event rate, predictor characteristics.
  - `discrimination_results.csv`: AUROC with DeLong 95% confidence intervals.
  - `calibration_results.csv` & `.html`: CITL, slope, and O/E ratio with closed-form 95% CIs.
  - `performance_results.csv` & `.html`: Consolidated summary of discrimination and calibration.
  - `performance_results_extended.csv` & `.html`: Full performance measures adhering to Van Calster et al. (2025) across discrimination, calibration, overall performance (Brier score), clinical utility, and classification with analytical and bootstrap 95% CIs.
  - `decision_curve_results.csv`: Net benefit across decision thresholds.
  - `synthetic_performance_comparison.csv` & `.html`: Comparison between observed and synthetic validation cohorts.
- **Figures** (`figures/`):
  - `validation_panel.png` & `validation_panel.pdf`: Harmonized 3-panel validation figure (risk distribution, RCS calibration curve, DCA).
  - `synthetic_panel.png`: Unified 5-panel synthetic evaluation companion.
  - `risk_distribution.png` & `risk_distribution_violin.png`: Predicted-risk distributions and violin plots (0.0 to 1.0 decimal scale).
  - `calibration.png` & `calibration2.png`: Flexible calibration curves (LOESS and RCS).
  - `decision_curve.png`: Decision curve analysis comparing model vs. treat-all vs. treat-none.
  - `synthetic_distribution.png`, `synthetic_calibration.png`, `synthetic_dca.png`: Comparative observed vs. synthetic plots.
- **Shareable Reproducibility Bundles**:
  - `manuscript_reproducible/` (primary article bundle: data, figures, tables; tracked in repository)
  - `validation_reproducible/` (standalone template R validation bundle, rebuilt on each run)
  - `validation_reproducible_python/` (standalone template Python validation bundle, rebuilt on each run)
- **Python Equivalents**:
  - Python performance tables are written to `tables/python/`
  - Python figures are written to `figures/python/`
  - Python analysis-ready data is written to `process_data/python/`

---

## Disclosures & Target Journal

This project is prepared for submission to the **Journal of Reproducible Statistics** ([https://jrepstat.fairpressjournals.com/](https://jrepstat.fairpressjournals.com/)).

- **Repository**: [https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow)
- **Funding**: LB is supported by Research Foundation Flanders (FWO) grant 12A8F27N.
