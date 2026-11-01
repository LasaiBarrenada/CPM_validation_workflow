# Reproducible Workflow for Validating a Binary Clinical Prediction Model

[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](./LICENSE)
[![R](https://img.shields.io/badge/R-%E2%89%A5%204.3-276DC3.svg?logo=r&logoColor=white)](https://www.r-project.org/)
[![Launch Shiny app](https://img.shields.io/badge/Shiny-Launch%20app-2A6EBB.svg?labelColor=1F2937)](https://lasaibarrenada-cpm-validation-suite.share.connect.posit.cloud)
[![Notebook](https://img.shields.io/badge/Quarto-Notebook-F0AB00.svg?logo=quarto&logoColor=white&labelColor=1F2937)](./notebook_validation.qmd)
[![GitLab Repository](https://img.shields.io/badge/GitLab-Repository-FC6D26.svg?logo=gitlab&logoColor=white&labelColor=1F2937)](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow)
![Article DOI forthcoming](https://img.shields.io/badge/Article%20DOI-forthcoming-64748B.svg?labelColor=1F2937)

This repository provides an open-source, end-to-end reproducible workflow, standalone validation notebook (R & Python), and interactive web suite for externally validating binary clinical prediction models.

The methodology follows international reporting and evaluation standards from [TRIPOD+AI](https://doi.org/10.1136/bmj-2023-078378), [PROBAST+AI](https://doi.org/10.1136/bmj-2024-082505), and [Van Calster et al. (*Lancet Digit Health* 2025)](https://doi.org/10.1016/j.landig.2025.100916), structuring assessment around the four core validation pillars: **predicted risk distributions**, **discrimination (AUROC)**, **flexible calibration (restricted cubic splines & CITL/slope)**, and **clinical utility (Decision Curve Analysis)**. To facilitate computational reproducibility when clinical data cannot be shared publicly, the workflow demonstrates illustrative synthetic-data generation using `synthpop` (not a privacy guarantee).

---

## 🚀 Choose Your Workflow

Depending on your coding background and research goals, choose one of the three access pathways:

| I want to... | Recommended Pathway | Setup Required | Documentation |
| :--- | :--- | :--- | :--- |
| **Validate custom data without writing code** | [**CPM Validation Suite (Web App)**](https://lasaibarrenada-cpm-validation-suite.share.connect.posit.cloud) | None (Browser only) | [Jump to Web App](#1-interactive-web-application-zero-code) |
| **Validate custom data in my local R or Python IDE** | [**`notebook_validation.qmd`**](./notebook_validation.qmd) | RStudio / VS Code | [Jump to Notebook Guide](#2-using-the-standalone-validation-notebook-low-code) |
| **Reproduce the complete manuscript & GUSTO-I case study** | **`Rscript run_all.R`** | Git clone + R runtime | [Jump to Manuscript Reproduction](#3-reproducing-the-full-manuscript-pipeline) |

---

## 📊 Visual Preview: Consolidated Validation Panel

The workflow automatically synthesizes key performance dimensions into a unified, publication-grade composite figure (`Figure 1` / `validation_panel.png`):

![Consolidated Validation Panel](manuscript_reproducible/figures/validation_panel.png)

---

## 1. Interactive Web Application (Zero-Code)

For clinicians, epidemiologists, and researchers seeking an immediate, code-free evaluation:

- **Live URL**: [https://lasaibarrenada-cpm-validation-suite.share.connect.posit.cloud](https://lasaibarrenada-cpm-validation-suite.share.connect.posit.cloud)
- **Local Launch**: Run `shiny::runApp("app.R")` in RStudio.
- **Key Features**:
  - **Zero Installation**: Upload CSV, TSV, or RDS files directly through the browser.
  - **Automatic Column Detection**: Recognizes common synonyms for outcome and predicted probability columns.
  - **Instant Exploration**: Pre-loaded with an illustrative demo cohort (`process_data/validation_sample_2000.csv`).
  - **Interactive Controls**: Toggle between LOESS and Restricted Cubic Splines (RCS), customize decision-curve threshold bounds, and apply dynamic coordinate zooming bounded by the 99th percentile of predicted risks.
  - **One-Click Export Suite**: Download 300 DPI publication plots, consolidated HTML/CSV summary tables, or a complete `validation_reproducible.zip` bundle containing all raw assets and a standalone reproduction script.

---

## 2. Using the Standalone Validation Notebook (Low-Code)

To validate a custom clinical prediction model within your own computational environment, use [`notebook_validation.qmd`](./notebook_validation.qmd).

### Data Requirements

Your validation dataset should be an analysis-ready CSV, TSV or RDS (data frame) file containing **one row per participant** and at least two core columns:

```csv
outcome,predicted_prob,age,sex
0,0.034,58,Male
1,0.182,72,Female
0,0.009,45,Male
```

1. **Observed Binary Outcome** (`0` = no event, `1` = event):
   - Accepted column names: `outcome`, `y`, `event`, `target`, `observed`, or `status`.
2. **Predicted Probability** (continuous risk between `0` and `1`; exact `0`/`1` are moved to [0.0001, 0.9999], values outside [0, 1] or outcomes not coded 0/1 stop the analysis in the manuscript, notebook and app):
   - Accepted column names: `predicted_prob`, `p`, `risk`, `prediction`, `predicted_risk`, `probability`, or `predicted_probability`.
3. **Optional Predictors** (e.g. `age`, `sex`):
   - When additional clinical predictors are included in the CSV, the notebook automatically tabulates baseline patient characteristics by outcome status (TRIPOD+AI Item 20b).

### Notebook Configuration (YAML Parameters)

All analytical decisions are configured in the Quarto `params:` block at the top of [`notebook_validation.qmd`](./notebook_validation.qmd). You can edit them in the header or pass them via the CLI using `-P param:value`:

| Parameter | Default | Description |
| :--- | :--- | :--- |
| `data_path` | `"process_data/intermediate_validation_results.csv"` | Path to your validation CSV dataset |
| `use_file_chooser` | `false` | Set to `true` to select files via interactive dialog (RStudio/local only) |
| `digits` | `2` | Number of decimal places formatted in summary tables |
| `threshold_min` | `0.01` | Minimum threshold probability for Decision Curve Analysis |
| `threshold_max` | `0.99` | Maximum threshold probability for Decision Curve Analysis |
| `threshold_step` | `0.01` | Step size across threshold probabilities |
| `generate_synthetic_data`| `false` | When `true`, generates an illustrative synthetic companion copy using `synthpop` (not a privacy guarantee; the manuscript sets it to `true`) |
| `synthetic_replicates` | `10` | Number of synthetic candidate cohorts generated to match observed metrics (same as the manuscript) |
| `synthetic_seed` | `20261016` | Random seed for synthetic data generation |
| `run_python` | `true` | Set to `false` to skip Python code execution if Python is not configured |

### Synchronized R and Python Tabs

The notebook features **linked R and Python tabs** (`group="language"`) across each validation step. Choosing R or Python in one tab switches the entire document. Both languages implement the same estimators and export matching outputs to `validation_reproducible/` and `validation_reproducible_python/`. Deterministic metrics (AUROC with DeLong CI, CITL, slope, O/E, net benefit) are checked for agreement by `tests/parity_check.R`; bootstrap intervals, calibration-curve smoothers and the required sample size differ by design, and synthetic data are R-only. The bootstrap seed (`20261029`) is stored in `analysis_seeds`.

### Execution Commands

- **Render from RStudio:** Open `notebook_validation.qmd` and click **Render**.
- **One-line execution in R:**
  ```r
  quarto::quarto_render(
    "notebook_validation.qmd",
    execute_params = list(
      data_path = "path/to/my_validation_data.csv",
      generate_synthetic_data = TRUE
    )
  )
  ```
- **One-line execution in Python:**
  ```python
  import subprocess

  subprocess.run([
      "quarto", "render", "notebook_validation.qmd",
      "-P", "data_path:path/to/my_validation_data.csv",
      "-P", "generate_synthetic_data:true"
  ], check=True)
  ```
- **Command Line:**
  ```bash
  quarto render notebook_validation.qmd --cache-refresh
  ```

---

## 3. Reproducing the Full Manuscript Pipeline

To re-execute the entire primary manuscript ([`reproducible_workflow.qmd`](./reproducible_workflow.qmd)), the GUSTO-I case study ($N = 38,642$), all statistical analyses, figures, tables, and compile both HTML and PDF articles from scratch:

### Environment Setup

1. **System Requirements**:
   - **R** ($\ge 4.3$, verified on R 4.5.2)
   - **Quarto CLI** ($\ge 1.4$)
   - **LuaLaTeX / TinyTeX** (required for PDF compilation)
   - **Python** (optional, $\ge 3.10$, for dual-language Python notebook verification)

2. **Restore Pinned R Dependencies**:
   Clone the repository and restore the exact locked environment:
   ```r
   renv::restore()
   ```

3. **(Optional) Set Up Python Environment**:
   ```bash
   python -m venv .venv
   # Windows
   .\.venv\Scripts\pip install -r requirements.txt
   # macOS / Linux
   .venv/bin/pip install -r requirements.txt
   ```

### Execution

Execute the canonical entry-point script:

```bash
Rscript run_all.R
```

*Tip for rapid developer iteration / smoke testing:* To test execution quickly without computing the full 38,642-patient dataset, pass the `--fast` flag to render a representative 1,000-observation subsample:
```bash
Rscript run_all.R --fast
```

---

## 🔬 The Four Validation Pillars & Visualizations

The workflow operationalizes the evaluation hierarchy recommended by Van Calster et al. (2025):

```text
┌─────────────────────────────────────────────────────────────────────────────┐
│                           4 VALIDATION PILLARS                              │
├───────────────────────┬────────────────────────┬────────────────────────────┤
│ 1. Risk Distribution  │ 2. Discrimination      │ 3. Calibration             │
│ - Mirrored Histograms │ - AUROC (DeLong 95% CI)│ - Calibration-in-the-large │
│ - Violin Plots [0, 1] │ - Sensitivity & Spec.  │ - Calibration Slope        │
│                       │   Classification Curves│ - Observed/Expected Ratio  │
│                       │                        │ - Flexible RCS Spline Curve│
├───────────────────────┴────────────────────────┴────────────────────────────┤
│ 4. Clinical Utility: Decision Curve Analysis (Net Benefit vs. Treat All/None)│
└─────────────────────────────────────────────────────────────────────────────┘
```

### Composite Publication Figures

1. **Consolidated Validation Panel (`Figure 1` / `validation_panel.png`, `validation_panel.pdf`)**:
   - **Panel A (Flexible Calibration & Risk Distribution)**: A vertically aligned two-tier plot featuring restricted cubic splines (RCS, 4 knots) with a shaded 95% confidence ribbon on top and mirrored risk histograms (Events vs. Non-Events) on the bottom, sharing identical decimal x-axes dynamically scaled to the 99th percentile of predicted risks.
   - **Panel B (Clinical Utility / Decision Curve Analysis)**: Net Benefit curve of the prediction model plotted across clinical decision thresholds against default Treat All and Treat None strategies.
   - **Summary Table**: Bottom tier reporting primary summary metrics (AUROC with DeLong 95% CI and Net Benefit at the 10% decision threshold).
2. **Unified Synthetic Evaluation Panel (`Figure 2` / `synthetic_panel.png`)**:
   - Comprehensive 5-element panel comparing observed data against the illustrative `synthpop` companion dataset (non-parametric CART + normrank synthesis; not a privacy guarantee) across calibration curves (Panels A & B), risk distributions (Panel C), smoothed decision curves (Panel D), and numerical performance comparisons (Panel E).

---

## 📁 Repository Structure

```text
.
├── reproducible_workflow.qmd                      # Primary executable manuscript document
├── reproducible_workflow.html                     # Rendered manuscript in HTML format (tracked)
├── reproducible_workflow.pdf                      # Rendered manuscript in PDF format via LuaLaTeX (tracked)
├── notebook_validation.qmd                       # Standalone validation notebook for custom data (R & Python)
├── notebook_validation.html                      # Rendered standalone notebook report (tracked)
├── app.R                                          # CPM Validation Suite interactive Shiny web application
├── deploy_shiny.R                                 # Automated deployment script for Posit Cloud / rsconnect
├── run_all.R                                      # Canonical entry-point script to regenerate all manuscript outputs
├── .gitlab-ci.yml                                 # CI configuration for automated manuscript & notebook testing
├── reproducible.bib                               # Complete bibliography metadata
├── code-comparison.css                            # Custom CSS for code comparison and tabs
├── LICENSE                                        # GNU General Public License v3.0 (GPL-3.0)
├── README.md                                      # Documentation and user guide
├── STATUS.md                                      # Project development changelog and audit log
├── manuscript_reproducible/                       # Public transparency bundle (data, figures, tables)
│   ├── data/                                      # Processed validation predictions & synthetic dataset
│   ├── figures/                                   # High-resolution (300 DPI) publication figures
│   └── tables/                                    # Exported CSV and HTML validation tables
├── process_data/                                  # Preprocessed validation CSVs and demo datasets
├── renv.lock / .Rprofile                          # Locked R package environment
└── requirements.txt                               # Pinned Python package dependencies
```

---

## 📦 Generated Artifacts

Executing the workflow populates the following publication-ready files:

- **Statistical Tables** (`tables/` and `manuscript_reproducible/tables/`):
  - `cohort_summary.csv` & `.html`: Sample size, event counts, observed incidence, and adequacy checks ($\ge 100$ events/non-events).
  - `discrimination_results.csv`: AUROC / c-statistic with DeLong 95% confidence intervals.
  - `calibration_results.csv` & `.html`: CITL (offset model), calibration slope, and O/E ratio with Poisson log CIs.
  - `performance_results.csv` & `.html`: Consolidated primary validation measures.
  - `performance_results_extended.csv` & `.html`: Extended 21-measure performance table adhering to Van Calster et al. (2025) spanning discrimination, calibration (ICI, Emax, E90, ECI, ECE), overall performance (Brier score, scaled Brier / IPA, log loss, pseudo $R^2$), clinical utility, and paired descriptive classification metrics with analytical and bootstrap 95% CIs.
  - `decision_curve_results.csv`: Net Benefit across evaluated threshold probabilities.
  - `synthetic_performance_comparison.csv` & `.html`: Metric fidelity comparison between observed and synthetic cohorts.
- **Publication Figures** (`figures/` and `manuscript_reproducible/figures/`):
  - `validation_panel.png` & `.pdf`: Primary composite validation figure (Figure 1).
  - `synthetic_panel.png`: Unified 5-element synthetic comparison figure (Figure 2).
  - `risk_distribution.png` & `risk_distribution_violin.png`: Risk distribution histograms and violin plots.
  - `calibration.png`: Flexible restricted cubic spline calibration curve.
  - `decision_curve.png`: Decision curve analysis plot.
- **Python Verification**: Matching tables and figures generated in `tables/python/` and `figures/python/`.

---

## 🔄 Continuous Integration & Testing

The repository includes a GitLab CI pipeline ([`.gitlab-ci.yml`](./.gitlab-ci.yml)) running on `rocker/r-ver:4.5.2`:

- **Job `render-article`**:
  - Restores dependencies from `renv.lock`.
  - Sets up TinyTeX and verifies CTAN package mirrors.
  - Executes `Rscript run_all.R --fast` as a smoke test to verify end-to-end rendering of HTML, PDF, and the `manuscript_reproducible/` bundle within CI runner memory limits.
- **Job `render-notebook`**:
  - Restores Python dependencies via `requirements.txt`.
  - Renders `notebook_validation.qmd` with `-P run_python:true`.
  - Validates that R (`validation_reproducible/`) and Python (`validation_reproducible_python/`) output folders generate identical numerical metrics.

---

## 📜 Disclosures & Citation

This manuscript is prepared for submission to the **Journal of Reproducible Statistics** ([https://jrepstat.fairpressjournals.com/](https://jrepstat.fairpressjournals.com/)).

- **Repository**: [https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow)
- **Funding**: Lasai Barreñada is supported by the Research Foundation Flanders (FWO) grant 12A8F27N.
- **License**: Source code and workflows are distributed under the [GNU General Public License v3.0 (GPL-3.0)](./LICENSE).
