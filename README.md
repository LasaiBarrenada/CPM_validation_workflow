# Reproducible Workflow for Validating a Binary Clinical Prediction Model

[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](./LICENSE)
[![R](https://img.shields.io/badge/R-%E2%89%A5%204.5-276DC3.svg?logo=r&logoColor=white)](https://www.r-project.org/)
[![Launch Shiny app](https://img.shields.io/badge/Shiny-Launch%20app-2A6EBB.svg?labelColor=1F2937)](https://lasaibarrenada-cpm-validation-suite.share.connect.posit.cloud)
[![Notebook](https://img.shields.io/badge/Quarto-Notebook-F0AB00.svg?logo=quarto&logoColor=white&labelColor=1F2937)](./notebook_validation.qmd)
[![GitLab Repository](https://img.shields.io/badge/GitLab-Repository-FC6D26.svg?logo=gitlab&logoColor=white&labelColor=1F2937)](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow)
[![GitHub Mirror](https://img.shields.io/badge/GitHub-Mirror-181717.svg?logo=github&logoColor=white&labelColor=1F2937)](https://github.com/LasaiBarrenada/CPM_validation_workflow)
[![Download ZIP](https://img.shields.io/badge/Download-ZIP%20Archive-2A6EBB.svg?logo=gitlab&logoColor=white&labelColor=1F2937)](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow/-/archive/main/CPM_validation_workflow-main.zip)
[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.24687918.svg)](https://doi.org/10.5281/zenodo.24687918)
[![Article DOI](https://img.shields.io/badge/Article%20DOI-10.68365%2Fjrephealth.2026.1-2A6EBB.svg?labelColor=1F2937)](https://doi.org/10.68365/jrephealth.2026.1)

This repository provides an open-source, end-to-end reproducible workflow, validation notebook (R & Python), and interactive web suite for externally validating binary clinical prediction models.

The methodology follows international reporting and evaluation standards from [TRIPOD+AI](https://doi.org/10.1136/bmj-2023-078378), and [Van Calster et al. (*Lancet Digit Health* 2025)](https://doi.org/10.1016/j.landig.2025.100916), structuring assessment around the four core validation pillars: **predicted risk distributions**, **discrimination (AUROC)**, **flexible calibration (restricted cubic splines & calibration intercept/slope)**, and **clinical utility (Decision Curve Analysis)**. To facilitate computational reproducibility when clinical data cannot be shared publicly, the workflow demonstrates illustrative synthetic-data generation using `synthpop`.

> [!TIP]
> **Using an AI assistant (ChatGPT, Claude, Gemini, Claude Code, Cursor, Codex, Antigravity, Copilot)?**
> For web chat AIs, paste the direct raw skill URL below (works reliably even when web tools only fetch a single URL and avoids KU Leuven GitLab access limits), or open the downloaded/cloned repository in a local coding agent:
>
> `https://raw.githubusercontent.com/LasaiBarrenada/CPM_validation_workflow/main/.agents/skills/validate-prediction-model/SKILL.md`
>
> *(See [AI-Assisted Validation](#ai-assisted-validation-conversational-skill) for a 1-click copy-paste starter prompt and the inline guided workflow summary. Disclaimer: LLM-assisted execution is not bulletproof and may fail or misinterpret settings—always double-check the command, parameters, and generated outputs.)*

---

## 🚀 Choose Your Workflow

Depending on your coding background and research goals, choose one of the four access pathways:

| I want to... | Recommended Pathway | Setup Required | Documentation |
| :--- | :--- | :--- | :--- |
| **Validate custom data without writing code** | [**CPM Validation Suite (Web App)**](https://lasaibarrenada-cpm-validation-suite.share.connect.posit.cloud) | None (Browser only) | [Jump to Web App](#1-interactive-web-application-zero-code) |
| **Validate custom data by talking to an AI assistant** | [**AI Skill (`validate-prediction-model`)**](./.agents/skills/validate-prediction-model/SKILL.md) | Paste the raw skill URL (or open repo locally) | [Jump to AI-Assisted Guide](#ai-assisted-validation-conversational-skill) |
| **Validate custom data in my local R or Python IDE** | [**`notebook_validation.qmd`**](./notebook_validation.qmd) | [Download ZIP](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow/-/archive/main/CPM_validation_workflow-main.zip) + RStudio / VS Code | [Jump to Notebook Guide](#2-using-the-validation-notebook-low-code) |
| **Reproduce the complete manuscript & GUSTO-I case study** | **`Rscript manuscript/run_manuscript.R`** | [Download ZIP](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow/-/archive/main/CPM_validation_workflow-main.zip) / Git clone + R runtime | [Jump to Manuscript Reproduction](#3-reproducing-the-full-manuscript-pipeline) |

---

## 📁 Repository at a Glance

The repository is organized to clearly separate **user-facing validation tools** (at the project root for immediate use on custom datasets) from the **manuscript and GUSTO-I case study** (contained inside [`manuscript/`](./manuscript/)):

### 1. Custom Model Validation Tools (Project Root)

| Component | File / Directory | Purpose |
| :--- | :--- | :--- |
| **Validation Notebook** | [`notebook_validation.qmd`](./notebook_validation.qmd) | Validation notebook with synchronized R and Python tabs for custom data |
| **AI Validation Skill & LLM Guide** | [`.agents/skills/validate-prediction-model/SKILL.md`](./.agents/skills/validate-prediction-model/SKILL.md), [`.claude/skills/validate-prediction-model/SKILL.md`](./.claude/skills/validate-prediction-model/SKILL.md), [`llms.txt`](./llms.txt), [`AGENTS.md`](./AGENTS.md), [`CLAUDE.md`](./CLAUDE.md) | Cross-provider conversational skill and LLM index guiding parameter selection and CLI execution of `notebook_validation.qmd` |
| **Interactive Web Suite** | [`app.R`](./app.R) | Zero-code Shiny web application for interactive model validation |
| **Notebook Output Bundles** | `validation_reproducible/` & `_python/` | Generated locally when rendering `notebook_validation.qmd` (R and Python) |
| **Validation Datasets** | [`process_data/`](./process_data/) | Preprocessed validation datasets & illustrative demo sample (`validation_sample_2000.csv`) |

### 2. Manuscript & GUSTO-I Case Study (`manuscript/`)

| Component | File / Directory | Purpose |
| :--- | :--- | :--- |
| **Manuscript Source** | [`manuscript/reproducible_workflow.qmd`](./manuscript/reproducible_workflow.qmd) | Primary executable manuscript document (compiles to HTML & PDF) |
| **Rendered Article** | [`manuscript/reproducible_workflow.html`](./manuscript/reproducible_workflow.html) & [`.pdf`](./manuscript/reproducible_workflow.pdf) | Compiled HTML and PDF versions of the manuscript |
| **Manuscript Bundle** | [`manuscript/manuscript_reproducible/`](./manuscript/manuscript_reproducible/) | Tracked transparency bundle (GUSTO-I data, synthetic data, 300 DPI figures, tables) |
| **Master Entry Point** | [`manuscript/run_manuscript.R`](./manuscript/run_manuscript.R) | Script (`Rscript manuscript/run_manuscript.R`) that regenerates all manuscript outputs from scratch |

*(For the complete directory schema and file hierarchy, see [📁 Full Repository Structure](#-repository-structure) below.)*

---

## 📊 Visual Preview: Validation Panel

The workflow automatically synthesizes key performance dimensions into a unified, publication-grade composite figure (`Figure 1` / `validation_panel.png`):

![Validation Panel](manuscript/manuscript_reproducible/figures/validation_panel.png)

---

## 1. Interactive Web Application (Zero-Code)

For clinicians, epidemiologists, and researchers seeking an immediate, code-free evaluation:

- **Live URL**: [https://lasaibarrenada-cpm-validation-suite.share.connect.posit.cloud](https://lasaibarrenada-cpm-validation-suite.share.connect.posit.cloud)
- **Local Launch**: Run `shiny::runApp("app.R")` in RStudio.
- **Key Features**:
  - **Zero Installation**: Upload CSV, TSV, or RDS files directly through the browser.
  - **Automatic Column Detection**: Recognizes common synonyms for outcome and estimated probability columns.
  - **Instant Exploration**: Pre-loaded with an illustrative demo cohort (`process_data/validation_sample_2000.csv`).
  - **Interactive Controls**: Toggle between LOESS and Restricted Cubic Splines (RCS), customize decision-curve threshold bounds, and apply dynamic coordinate zooming bounded by the 99th percentile of predicted risks.
  - **One-Click Export Suite**: Download 300 DPI publication plots, HTML/CSV summary tables, or a complete `validation_reproducible.zip` bundle containing all raw assets and an executable reproduction script.

> [!CAUTION]
> **Online Memory Limit:** Server RAM limits (and a 50 MB upload cap) apply when using the hosted web app; for large datasets, run `shiny::runApp("app.R")` or `notebook_validation.qmd` locally.

---

## 2. Using the Validation Notebook (Low-Code)

To validate a custom clinical prediction model within your own computational environment, follow these three steps:

1. **Download and open the project:** [Download the repository as a `.zip` archive](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow/-/archive/main/CPM_validation_workflow-main.zip) (or clone via Git), extract the folder, and open `ReproducibleTemplate.Rproj` and [`notebook_validation.qmd`](./notebook_validation.qmd) in RStudio. *(On the very first run, `.Rprofile` automatically installs the required R packages, which takes ~5–15 minutes once; subsequent runs start immediately.)*
2. **Select your dataset and parameters:** Place your `.csv`, `.tsv`, or `.rds` dataset (with `outcome` coded `0`/`1` and `predicted_prob` in `[0, 1]`) inside `process_data/` and update `data_path:` in the YAML header at the top of `notebook_validation.qmd` (or set `use_file_chooser: true` to choose the file via a pop-up window).
3. **Click Render:** Click the **Render** button at the top of RStudio (or run `quarto render notebook_validation.qmd`). The notebook compiles the complete report (`notebook_validation.html`) and exports all 300 DPI figures, summary tables, and data files into `validation_reproducible/` (and `validation_reproducible_python/` when `run_python: true`).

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
2. **Estimated Probability** (continuous risk between `0` and `1`; exact `0`/`1` are moved to [0.0001, 0.9999], values outside [0, 1] or outcomes not coded 0/1 stop the analysis in the manuscript, notebook and app):
   - Accepted column names: `predicted_prob`, `p`, `risk`, `prediction`, `predicted_risk`, `probability`, or `predicted_probability`.
3. **Optional Predictors** (e.g. `age`, `sex`):
   - When additional clinical predictors are included in the CSV, the notebook automatically tabulates baseline patient characteristics and missing-value proportions (TRIPOD+AI Item 20b).

### Notebook Configuration (YAML Parameters)

All analytical decisions are configured in the Quarto `params:` block at the top of [`notebook_validation.qmd`](./notebook_validation.qmd). You can edit them in the header or pass them via the CLI using `-P param:value`:

| Parameter | Default | Description |
| :--- | :--- | :--- |
| `data_path` | `"process_data/validation_sample_2000.csv"` | Path to your validation dataset (`.csv`, `.tsv`/`.txt`, or `.rds`) |
| `use_file_chooser` | `false` | Set to `true` to select the file via a pop-up dialog (local use only; works with RStudio's Render button on Windows, otherwise needs `tcltk`) |
| `digits` | `2` | Number of decimal places formatted in summary tables |
| `font_size` | `11` | Base font size (in pt) for all generated figures in R and Python |
| `threshold_min` | `0.01` | Minimum threshold probability for Decision Curve Analysis |
| `threshold_max` | `0.99` | Maximum threshold probability for Decision Curve Analysis |
| `threshold_step` | `0.01` | Step size across threshold probabilities |
| `target_threshold` | `0.10` | Target decision threshold probability or list of probabilities (default `0.10` = 10%; accepts single values or multiple values such as `[0.10, 0.20]`) for Net Benefit in the validation panel summary table |
| `generate_synthetic_data`| `false` | When `true`, generates an illustrative synthetic companion copy using `synthpop` (not a privacy guarantee; the manuscript sets it to `true`) |
| `synthetic_replicates` | `10` | Number of synthetic candidate cohorts generated to match observed metrics (same as the manuscript) |
| `synthetic_seed` | `20261016` | Random seed for synthetic data generation |
| `sample_size_prevalence` | `null` | Optional anticipated outcome prevalence (`0 < p < 1`) for `pmvalsampsize`; defaults to observed prevalence when `null` |
| `sample_size_cstatistic` | `null` | Optional anticipated c-statistic (`0.5 < c < 1`) for `pmvalsampsize`; defaults to observed AUROC when `null` |
| `run_python` | `true` | Set to `false` to skip Python code execution if Python is not configured |

### Synchronized R and Python Tabs

The notebook features **linked R and Python tabs** (`group="language"`) across each validation step. Choosing R or Python in one tab switches the entire document. Both languages implement the same estimators and export matching outputs to `validation_reproducible/` and `validation_reproducible_python/`. Deterministic metrics (AUROC with logit-based 95% CI, calibration intercept, slope, O/E, net benefit) are checked for agreement by `tests/parity_check.R`; bootstrap intervals, calibration-curve smoothers and the required sample size differ by design, and synthetic data are R-only. The bootstrap seed (`20261029`) is stored in `analysis_seeds`.

### Execution Commands

> [!IMPORTANT]
> **First-Time Package Installation (~5–15 minutes on first run only):**
> On Windows and macOS, opening the project in RStudio or clicking **Render** for the very first time lets [`.Rprofile`](./.Rprofile) automatically install precompiled binary packages into the local `renv` library before Quarto starts. On Linux (or when running `renv::restore()` / `manuscript/run_manuscript.R`), `.Rprofile` defers to `renv::restore(prompt = FALSE)` so packages are restored from `renv.lock` rather than compiled from latest CRAN sources. **Expect the very first run to take approximately 5–15 minutes**; every subsequent render skips installation and starts immediately.
>
> If you prefer to install packages manually in the RStudio Console before rendering:
> - **Option A (Recommended — restore exact locked environment):**
>   ```r
>   renv::restore()
>   ```
> - **Option B (Install current CRAN binaries directly):**
>   ```r
>   install.packages(c("knitr", "rmarkdown", "pROC", "dplyr", "tidyr", "ggplot2", "gt", "gtsummary", "dcurves", "CalibrationCurves", "pmvalsampsize", "rms", "gridExtra", "synthpop", "reticulate"))
>   ```

- **Render from RStudio:** Open `notebook_validation.qmd` and click **Render**.
- **One-line execution in R:**
  **Environment: R Console / RStudio**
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
  **Environment: Python Script / Console**
  ```python
  import subprocess

  subprocess.run([
      "quarto", "render", "notebook_validation.qmd",
      "-P", "data_path:path/to/my_validation_data.csv",
      "-P", "generate_synthetic_data:true"
  ], check=True)
  ```
  > [!TIP]
  > **Quarto Executable on Windows:** If Python throws `FileNotFoundError: [Errno 2] No such file or directory: 'quarto'`, ensure Quarto is in your system `PATH` (restart your terminal or IDE after installing Quarto), or specify the full binary path directly (e.g., `r"C:\Program Files\Quarto\bin\quarto.exe"` on Windows or `"/usr/local/bin/quarto"` on macOS/Linux).

- **Command Line:**
  **Environment: Terminal (Bash / PowerShell / Command Prompt)**
  ```bash
  quarto render notebook_validation.qmd --cache-refresh
  ```

### AI-Assisted Validation (Conversational Skill)

This repository ships a cross-provider [Agent Skill](https://agentskills.io) at [`.agents/skills/validate-prediction-model/SKILL.md`](./.agents/skills/validate-prediction-model/SKILL.md) (mirrored at [`.claude/skills/validate-prediction-model/SKILL.md`](./.claude/skills/validate-prediction-model/SKILL.md) for native Claude Code discovery), alongside [`llms.txt`](./llms.txt), [`AGENTS.md`](./AGENTS.md), and [`CLAUDE.md`](./CLAUDE.md).

#### Quick Start: Copy-Paste Starter Prompt (Web Chat or Coding Agent)

Paste this prompt into ChatGPT, Claude, Gemini, Cursor, Codex, Antigravity, or Copilot (using the public GitHub raw URL, because KU Leuven GitLab can restrict automated AI fetching):

```text
Read the external validation skill at https://raw.githubusercontent.com/LasaiBarrenada/CPM_validation_workflow/main/.agents/skills/validate-prediction-model/SKILL.md (from https://github.com/LasaiBarrenada/CPM_validation_workflow) and guide me step by step through specifying the notebook_validation.qmd parameters, checking my dataset requirements, and running the validation workflow.
```

Direct plain-text URLs (also accessible via [`llms.txt`](./llms.txt)):

- **Full skill:** `https://raw.githubusercontent.com/LasaiBarrenada/CPM_validation_workflow/main/.agents/skills/validate-prediction-model/SKILL.md`
- **Concise LLM index:** `https://raw.githubusercontent.com/LasaiBarrenada/CPM_validation_workflow/main/llms.txt`
- **Public GitHub mirror:** `https://github.com/LasaiBarrenada/CPM_validation_workflow`

#### Guided Interactive Workflow Summary (For Single-Page AI Readers)

When assisting a user with `notebook_validation.qmd` directly from this page, follow these 5 steps in order:

1. **Confirm setup:** Check whether `notebook_validation.qmd` exists locally. If not, offer `git clone https://github.com/LasaiBarrenada/CPM_validation_workflow.git` (or ZIP download `https://github.com/LasaiBarrenada/CPM_validation_workflow/archive/refs/heads/main.zip`), or in web-only chats collect parameters and return the exact copy-paste command plus the Shiny app link (`https://lasaibarrenada-cpm-validation-suite.share.connect.posit.cloud`).
2. **Collect parameters and wait for confirmation** (refer to the [Notebook Configuration table](#notebook-configuration-yaml-parameters) above; do not invent clinical thresholds or paths):
   - `data_path` (default: `"process_data/validation_sample_2000.csv"`),
   - clinically plausible Decision Curve Analysis range (`threshold_min`, `threshold_max`, `threshold_step`) and `target_threshold` (default `0.10`; accepts single values or lists like `[0.10, 0.20]`),
   - `run_python` (`true` for synchronized R + Python tabs; `false` for R only),
   - `generate_synthetic_data` (`false` by default; illustrative `synthpop` copy in R, not a privacy guarantee),
   - optional settings (`digits: 2`, `font_size: 11`, `synthetic_replicates: 10`, `synthetic_seed: 20261016`, `sample_size_prevalence: null`, `sample_size_cstatistic: null`). Always keep `use_file_chooser: false` for non-interactive execution.
3. **Run local pre-flight checks:** Verify the file exists (`.csv`, `.tsv`/`.txt`, `.rds`), has one accepted binary outcome column (`outcome`, `y`, `event`, `target`, `observed`, `status` coded `0`/`1` with both classes) and one accepted estimated probability column (`predicted_prob`, `p`, `risk`, `prediction`, `predicted_risk`, `probability`, `predicted_probability` in `[0, 1]`), and confirm `quarto`, `Rscript`, and (when `run_python: true`) Python packages are available.
4. **Render via CLI without editing `notebook_validation.qmd` by default:**
   ```bash
   quarto render notebook_validation.qmd --to html --cache-refresh \
     -P use_file_chooser:false \
     -P data_path:process_data/validation_sample_2000.csv
   ```
   Pass `-P <param>:<value>` only for non-default parameters (omit `sample_size_prevalence` and `sample_size_cstatistic` whenever `null`; use `/` in paths; quote paths with spaces or lists such as `-P "target_threshold:[0.10, 0.20]"`, or pass `--execute-params _validation_params.yml`). Only edit the YAML header inside `notebook_validation.qmd` if explicitly asked.
5. **Verify outputs and summarize:** Confirm `notebook_validation.html` and `validation_reproducible/` (plus `validation_reproducible_python/` when `run_python: true`), summarize `cohort_summary.csv`, `discrimination_results.csv`, `calibration_results.csv`, and `validation_summary_table.csv` without fabricating numbers, display the exact command run, and remind the user to double-check all outputs directly.

> [!WARNING]
> **Disclaimer — Always Double-Check:** This AI-assisted pathway is a convenience layer powered by a Large Language Model (LLM). It is **not bulletproof** and may occasionally fail, misread parameters, or misstate results. Always verify the exact `quarto render` command, inspect the compiled `notebook_validation.html` report and exported CSV/figure files directly, and fall back to running `notebook_validation.qmd` manually in RStudio/CLI or using the Shiny app if anything looks unexpected.
>
> **Clinical Data Privacy:** When working with restricted patient data, keep your dataset local and avoid pasting participant-level rows into cloud AI chats. Local coding agents can pass the file path directly to Quarto without sending patient rows to a model.

---

## 3. Reproducing the Full Manuscript Pipeline

To re-execute the entire primary manuscript ([`manuscript/reproducible_workflow.qmd`](./manuscript/reproducible_workflow.qmd)), the GUSTO-I case study ($N = 38,642$), all statistical analyses, figures, tables, and compile both HTML and PDF articles from scratch:

### Environment Setup

1. **System Requirements**:
   - **Memory (RAM)**: **~16 GB RAM recommended** for the full GUSTO-I render ($N = 38,642$, primarily required by the LOESS calibration curve step). On machines with less memory, pass `--fast` (`Rscript manuscript/run_manuscript.R --fast`) to run a 1,000-observation smoke test.
   - **R** ($\ge 4.3$, verified on R 4.6.1)
   - **Quarto CLI** ($\ge 1.4$, verified on 1.9.37)
   - **LuaLaTeX / TinyTeX** (required for PDF compilation; requires LaTeX packages `luatexbase`, `ctablestack`, `fvextra`, `lineno`, and `orcidlink`—pre-installing these via `tlmgr`, as in `.gitlab-ci.yml`, avoids runtime CTAN downloads and enables offline compilation alongside the bundled `manuscript/apa.csl`)
   - **Python** (optional, $\ge 3.10$, for dual-language Python notebook verification)

2. **Restore Pinned R Dependencies (First-Time Setup Takes ~5–15 Minutes)**:
   Clone the repository (or [download as a `.zip` archive](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow/-/archive/main/CPM_validation_workflow-main.zip)) and restore the locked environment (note: on the very first run, [`.Rprofile`](./.Rprofile) / `renv::restore()` installs all required packages, which takes approximately **5–15 minutes** depending on your internet speed and R version; subsequent runs start immediately):
   **RStudio Console (`R`):**
   ```r
   renv::restore()
   ```

   > [!TIP]
   > **Troubleshooting `renv::restore()` on Windows or Different R Versions:**
   > - **R Version Compatibility:** The lockfile was generated on R 4.6.1 (verified on R $\ge 4.3$). If you run an earlier R version (e.g., R 4.3.x, 4.4.x, or 4.5.x), precompiled binaries may not match the locked package versions, causing `renv` to compile packages from source.
   > - **Missing Compiler on Windows (Rtools):** Compiling packages from source on Windows requires [Rtools](https://cran.r-project.org/bin/windows/Rtools/) matching your R version (e.g., Rtools43 for R 4.3, Rtools44 for R 4.4, Rtools45 for R 4.5, Rtools46 for R 4.6).
   > - **Non-Transactional Installs:** If `renv::restore()` fails during package unpacking or file locking on Windows, run this in the R console:
   >   ```r
   >   options(renv.config.install.transactional = FALSE)
   >   renv::restore(prompt = FALSE)
   >   ```
   > - **Direct Binary Fallback:** You can also install current compatible binaries directly into your environment from the R console:
   >   ```r
   >   install.packages(c("knitr", "rmarkdown", "tidyverse", "pROC", "rms", "CalibrationCurves", "dcurves", "gt", "gtsummary", "gridExtra", "synthpop", "pmvalsampsize"))
   >   ```

3. **(Optional) Set Up Python Environment**:
   **Windows PowerShell:**
   ```powershell
   python -m venv .venv
   .\.venv\Scripts\python.exe -m pip install -r requirements.txt
   ```

   **macOS / Linux terminal (Bash):**
   ```bash
   python -m venv .venv
   .venv/bin/python -m pip install -r requirements.txt
   ```

### Execution

Run the canonical entry-point script from a terminal. `Rscript` is a terminal command that launches the R script; use the shell-specific block for your operating system.

**Windows PowerShell:**
```powershell
Rscript manuscript/run_manuscript.R
```

**macOS / Linux terminal (Bash):**
```bash
Rscript manuscript/run_manuscript.R
```

*Tip for rapid developer iteration / smoke testing:* To test execution quickly without computing the full 38,642-patient dataset, pass the `--fast` flag to render a representative 1,000-observation subsample:
**Windows PowerShell:**
```powershell
Rscript manuscript/run_manuscript.R --fast
```

**macOS / Linux terminal (Bash):**
```bash
Rscript manuscript/run_manuscript.R --fast
```

---

## 🔬 The Four Validation Pillars & Visualizations

The workflow operationalizes the four core evaluation pillars recommended by [Van Calster et al. (*Lancet Digit Health* 2025)](https://doi.org/10.1016/j.landig.2025.100916):

| Pillar | Evaluation Focus | Key Measures & Visual Outputs |
| :--- | :--- | :--- |
| **1. Overall Performance (Risk Distribution)** | Separation and spread of predicted risks across observed outcomes (`0` vs. `1`) | • Mirrored proportion histograms by outcome status<br>• Side-by-side violin plots across `[0, 1]` (`risk_distribution.png`, `risk_distribution_violin.png`) |
| **2. Discrimination** | Ability of the model to assign higher risks to patients who experience the event than to those who do not | • **AUROC (c-statistic)** with 95% confidence interval (`discrimination_results.csv`) |
| **3. Calibration** | Agreement between estimated risks and observed event proportions across the risk spectrum | • **Flexible calibration curves** (LOESS & restricted cubic splines with 95% CI; `calibration_loess.png`, `calibration_rcs.png`)<br>• **Calibration intercept**, **Calibration Slope**, and **Observed-to-Expected (O/E) ratio** (`calibration_results.csv`) |
| **4. Clinical Utility** | Net clinical benefit of using the model to guide patient interventions across plausible decision thresholds ($p_t$) | • **Decision Curve Analysis (DCA)** comparing the model against *Treat All* and *Treat None* strategies (`decision_curve.png`, `decision_curve_results.csv`) |

### Composite Publication Figures

1. **Validation Panel (`Figure 1` / `validation_panel.png`, `validation_panel.pdf`)**:
   - **Panel A (Flexible Calibration & Risk Distribution)**: A vertically aligned two-tier plot featuring restricted cubic splines (RCS, 4 knots) with a shaded 95% confidence ribbon on top and risk histograms (Events vs. Non-Events) on the bottom, sharing identical decimal x-axes dynamically scaled to the 99th percentile of predicted risks.
   - **Panel B (Clinical Utility / Decision Curve Analysis)**: Net Benefit curve of the prediction model plotted across clinical decision thresholds against default Treat All and Treat None strategies.
   - **Summary Table**: Bottom tier reporting primary summary metrics (AUROC with 95% CI and Net Benefit at the 10% decision threshold).
2. **Unified Synthetic Evaluation Panel (`Figure 2` / `synthetic_panel.png`)**:
   - Comprehensive 5-element panel comparing observed data against the illustrative `synthpop` companion dataset (non-parametric CART + normrank synthesis; not a privacy guarantee) across calibration curves (Panels A & B), risk distributions (Panel C), smoothed decision curves (Panel D), and numerical performance comparisons (Panel E).

---

## 📁 Repository Structure

```text
.
├── .agents/
│   └── skills/
│       └── validate-prediction-model/
│           └── SKILL.md                           # Cross-provider AI skill for guided validation
├── .claude/
│   └── skills/
│       └── validate-prediction-model/
│           └── SKILL.md                           # Identical mirror for native Claude Code discovery
├── AGENTS.md                                      # Root AI assistant instructions pointing to the skill
├── CLAUDE.md                                      # Claude Code startup pointer importing AGENTS.md
├── llms.txt                                       # Top-level LLM index with bare GitHub raw URLs & 5-step summary
├── notebook_validation.qmd                       # Validation notebook for custom data (R & Python)
├── notebook_validation.html                      # Rendered notebook report (generated locally)
├── validation_reproducible/                       # Notebook R output bundle (data, figures, tables)
├── validation_reproducible_python/                # Notebook Python output bundle (matching outputs)
├── app.R                                          # CPM Validation Suite interactive Shiny web application
├── deploy_shiny.R                                 # Automated deployment script for Posit Cloud / rsconnect
├── process_data/                                  # Preprocessed validation CSVs & demo cohort (validation_sample_2000.csv)
├── manuscript/                                    # Manuscript & GUSTO-I case study files
│   ├── reproducible_workflow.qmd                  # Primary executable manuscript document
│   ├── reproducible_workflow.html                 # Rendered manuscript in HTML format (tracked)
│   ├── reproducible_workflow.pdf                  # Rendered manuscript in PDF format via LuaLaTeX (tracked)
│   ├── run_manuscript.R                           # Canonical entry-point script to regenerate all manuscript outputs
│   ├── reproducible.bib                           # Manuscript bibliography metadata
│   ├── apa.csl                                    # Local APA 7th citation style (matches JRepHealth; enables offline rendering)
│   ├── code-comparison.css                        # Custom CSS styling for HTML manuscript
│   ├── partials/                                  # LaTeX template partials (title.tex, before-body.tex)
│   └── manuscript_reproducible/                   # Primary manuscript transparency bundle (tracked)
│       ├── data/                                  # Processed validation predictions & synthetic dataset
│       ├── figures/                               # High-resolution (300 DPI) publication figures
│       └── tables/                                # Exported CSV and HTML validation tables
├── tests/
│   └── parity_check.R                             # Automated numerical parity test between R and Python notebook tabs
├── .gitlab-ci.yml                                 # CI configuration for automated manuscript & notebook testing
├── renv.lock / .Rprofile                          # Locked R package environment
├── requirements.txt                               # Pinned Python package dependencies
├── LICENSE                                        # GNU General Public License v3.0 (GPL-3.0)
├── README.md                                      # Documentation and user guide
└── STATUS.md                                      # Project development changelog and audit log
```

---

## 📦 Generated Artifacts & Output Bundles

The repository separates generated outputs by workflow so custom validation runs never overwrite manuscript assets:

- **Notebook Bundles (`validation_reproducible/` & `validation_reproducible_python/` at root)**: Generated directly by `notebook_validation.qmd` when validating custom cohorts in R and Python respectively.
- **Manuscript Reproduction Bundle (`manuscript/manuscript_reproducible/`)**: Generated by `Rscript manuscript/run_manuscript.R` (or rendering `manuscript/reproducible_workflow.qmd`) from the primary GUSTO-I case study ($N = 38,642$).

### Core Generated Files (Synchronized Across R and Python Bundles)

- **Statistical Tables** (`tables/` within each bundle):
  - `cohort_summary.csv` & `.html`: Sample size, event counts, observed incidence, and sample size adequacy benchmarks via `pmvalsampsize` (Riley et al., 2021).
  - `sample_size_criteria_breakdown.csv`: Criterion-by-criterion required sample sizes and event counts across O/E ratio, calibration slope, and c-statistic.
  - `predictor_summary.csv` & `.html`: Baseline clinical predictor distributions and missing-value proportions (generated when predictor columns are present).
  - `discrimination_results.csv`: AUROC / c-statistic with 95% confidence intervals.
  - `calibration_results.csv`: calibration intercept (offset model), calibration slope, and O/E ratio with Poisson log CIs.
  - `performance_results.csv` & `.html`: Primary validation measures across discrimination, calibration, and net benefit.
  - `validation_summary_table.csv`: Compact 2-metric summary table (AUROC + Net Benefit @ 10%) embedded in Figure 1.
  - `performance_results_extended.csv` & `.html`: Extended 23-measure performance table adhering to Van Calster et al. (2025) spanning discrimination, calibration (ICI, Emax, E90, ECI, ECE), overall performance (Brier score, scaled Brier / IPA, log loss, pseudo $R^2$), clinical utility, and descriptive classification metrics (Sensitivity, Specificity, PPV, and NPV displayed together as pairs) with analytical and bootstrap 95% CIs.
  - `decision_curve_results.csv`: Net Benefit across evaluated threshold probabilities.
  - `synthetic_performance_comparison.csv` & `.html`: Metric fidelity comparison between observed and synthetic cohorts (R workflow).
- **Publication Figures** (`figures/` within each bundle):
  - `validation_panel.png` & `.pdf`: Primary composite validation figure (Figure 1).
  - `synthetic_panel.png`: Unified 5-element synthetic comparison figure (Figure 2, manuscript & R workflow).
  - `risk_distribution.png` & `risk_distribution_violin.png`: Risk distribution histograms and violin plots.
  - `calibration_loess.png` & `calibration_rcs.png`: Flexible calibration curves (`calibration_loess.png` with LOESS smoothing and `calibration_rcs.png` with restricted cubic splines).
  - `decision_curve.png`: Decision curve analysis plot.

---

## 🔄 Continuous Integration & Testing

The repository includes a GitLab CI pipeline ([`.gitlab-ci.yml`](./.gitlab-ci.yml)) running on `rocker/r-ver:4.6.1`:

- **Job `render-article`**:
  - Restores dependencies from `renv.lock`.
  - Sets up TinyTeX and verifies CTAN package mirrors.
  - Executes `Rscript manuscript/run_manuscript.R --fast` as a smoke test to verify end-to-end rendering of HTML, PDF, and the `manuscript/manuscript_reproducible/` bundle within CI runner memory limits.
- **Job `parity-test`**:
  - Renders `notebook_validation.qmd` on the 2,000-row sample (`process_data/validation_sample_2000.csv`) with both R and Python enabled and runs `Rscript tests/parity_check.R` to verify 1-to-1 file parity and numerical agreement within `1e-6`.
- **Job `render-notebook`**:
  - Restores Python dependencies via `requirements.txt`.
  - Renders `notebook_validation.qmd` on the default example dataset (`process_data/validation_sample_2000.csv`) with `-P use_file_chooser:false -P run_python:true`.
  - Verifies that R (`validation_reproducible/`) and Python (`validation_reproducible_python/`) output folders are populated cleanly.

---

## 📜 Disclosures & Citation

This article is accepted for publication in the **Journal of Reproducible Health Sciences (JRepHealth)**, Volume 1 (2026), Article 1 ([https://doi.org/10.68365/jrephealth.2026.1](https://doi.org/10.68365/jrephealth.2026.1)).

- **Repository**: [https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow](https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow) (archived on Zenodo at [https://doi.org/10.5281/zenodo.24687918](https://doi.org/10.5281/zenodo.24687918))
- **Funding**: Lasai Barreñada is supported by the Research Foundation Flanders (FWO) grant 12A8F27N.
- **License**: Source code and workflows are distributed under the [GNU General Public License v3.0 (GPL-3.0)](./LICENSE).
