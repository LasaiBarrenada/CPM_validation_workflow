---
name: validate-prediction-model
description: >-
  Guided conversational workflow for externally validating a binary clinical
  prediction model using notebook_validation.qmd. Use immediately whenever a
  user shares or opens this repository to validate a model, asks to evaluate a
  binary clinical prediction model or dataset, or wants to configure and render
  notebook_validation.qmd. Walks the user through all notebook parameters,
  validates input data requirements, executes Quarto rendering with CLI
  parameter overrides (-P / --execute-params), verifies outputs, and summarizes
  key performance measures.
---

# External Validation of a Binary Clinical Prediction Model (`notebook_validation.qmd`)

This skill guides researchers through configuring and executing `notebook_validation.qmd` to externally validate a binary clinical prediction model following **TRIPOD+AI** and **Van Calster et al. (*Lancet Digit Health* 2025)**.

> **Interactive workflow rule:** Follow Steps 1 -> 5 in order. In **Step 2**, ask the user the essential parameter questions concisely and **wait for their reply** before executing any render command (unless the user already provided all needed parameters). After rendering (**Step 4**), always complete **Step 5** (verify files, read the exported CSVs, summarize the results, and remind the user to double-check everything).

> **Data privacy reminder:** Never ask the user to paste patient-level clinical rows into a cloud AI conversation if their institutional policy restricts sharing clinical data. Work with local file paths and inspect only column headers, data types, and aggregate summary counts locally.

---

## Step 1: Greet the User and Confirm Execution Context

1. Briefly tell the user that you have loaded the **CPM External Validation** workflow (`notebook_validation.qmd`) and will guide them through choosing the notebook parameters and running the analysis.
2. Check whether `notebook_validation.qmd` exists in the current working directory:
   - **If `notebook_validation.qmd` is present locally:** Proceed to Step 2.
   - **If `notebook_validation.qmd` is NOT present locally** (e.g., the user pasted the GitHub link `https://github.com/LasaiBarrenada/CPM_validation_workflow` or the KU Leuven GitLab link `https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow`):
     - Always fetch/clone from the public **GitHub mirror** (`https://github.com/LasaiBarrenada/CPM_validation_workflow`), because KU Leuven GitLab (`gitlab.kuleuven.be`) may restrict unauthenticated or automated AI access.
     - If you have shell/terminal access, ask whether the user would like you to clone the repository (`git clone https://github.com/LasaiBarrenada/CPM_validation_workflow.git`) or download and extract the ZIP archive (`https://github.com/LasaiBarrenada/CPM_validation_workflow/archive/refs/heads/main.zip`), then work inside that directory.
     - If you do **not** have local shell/Quarto execution (for example, in a web chat without local tools), still walk through Step 2 to collect their parameters, produce the exact copy-paste `quarto render` command (plus R/Python equivalents), and mention the zero-code Shiny web app (`https://lasaibarrenada-cpm-validation-suite.share.connect.posit.cloud`, 50 MB upload limit) as a browser-only alternative.

---

## Step 2: Ask the User to Specify Notebook Parameters

Ask the user for their desired settings before executing anything. Do **not** invent custom clinical thresholds or file paths—confirm them explicitly or confirm that defaults should be used.

### Ask These Essential Questions First

Keep the prompt concise and easy to answer in one reply:

1. **Validation dataset (`data_path`)**: Path to their `.csv`, `.tsv`/`.txt`, or `.rds` file (one row per participant with binary outcome `0`/`1` and estimated probability in `[0, 1]`), **or** confirm using the built-in 2,000-patient GUSTO-I demo dataset (`process_data/validation_sample_2000.csv`).
2. **Clinical decision thresholds (Decision Curve Analysis)**:
   - Plausible clinical range: `threshold_min`, `threshold_max`, and `threshold_step` (defaults `0.01` to `0.99` by `0.01` are an illustrative placeholder—encourage choosing the clinically relevant range, e.g., `0.05` to `0.40`).
   - Target threshold(s) for the Figure 1 summary table: `target_threshold` (default `0.10`; accepts a single probability like `0.10` or multiple values like `[0.10, 0.20]`).
3. **Language tabs (`run_python`)**: Run both synchronized **R and Python** tabs (`true`, default) or **R only** (`false`, recommended if Python packages are not set up).
4. **Illustrative synthetic dataset (`generate_synthetic_data`)**: Whether to generate a shareable synthetic companion copy via `synthpop` in R (`false` by default; remind the user it is illustrative only and **not** a privacy guarantee).
5. **Optional settings**: Mention that defaults exist for table decimals (`digits: 2`), figure font size (`font_size: 11`), prospective `pmvalsampsize` targets (`sample_size_prevalence`, `sample_size_cstatistic`, both `null` = use observed values), and synthetic-data controls (`synthetic_replicates: 10`, `synthetic_seed: 20261016`), and ask if they want to customize any of these.

### Complete `notebook_validation.qmd` Parameter Reference

| Parameter | Type | Default | Constraints / Notes |
| :--- | :--- | :--- | :--- |
| `data_path` | string | `"process_data/validation_sample_2000.csv"` | `.csv`, `.tsv`/`.txt`, or `.rds` data frame; use forward slashes (`/`) even on Windows |
| `use_file_chooser` | boolean | `false` | **Always keep `false`** during AI/headless execution (prevents blocking GUI dialog) |
| `digits` | integer | `2` | Decimal places in summary tables (`>= 0`) |
| `font_size` | number | `11` | Base font size in pt for R and Python figures (`> 0`) |
| `threshold_min` | number | `0.01` | Minimum DCA threshold probability (`0 < threshold_min < threshold_max < 1`) |
| `threshold_max` | number | `0.99` | Maximum DCA threshold probability (`0 < threshold_min < threshold_max < 1`) |
| `threshold_step` | number | `0.01` | DCA threshold grid increment (`> 0`) |
| `target_threshold` | number or list | `0.10` | Target threshold(s) for Net Benefit in Figure 1 table (e.g., `0.10` or `[0.10, 0.20]`) |
| `generate_synthetic_data` | boolean | `false` | R-only (`synthpop`); illustrative companion dataset, not a privacy guarantee |
| `synthetic_replicates` | integer | `10` | Candidate synthetic cohorts evaluated when `generate_synthetic_data: true` |
| `synthetic_seed` | integer | `20261016` | Random seed for synthetic data generation |
| `sample_size_prevalence` | number or `null` | `null` | Optional anticipated outcome prevalence (`0 < p < 1`) for `pmvalsampsize`; `null` uses observed prevalence |
| `sample_size_cstatistic` | number or `null` | `null` | Optional anticipated c-statistic (`0.5 < c < 1`) for `pmvalsampsize`; `null` uses observed AUROC |
| `run_python` | boolean | `true` | Set to `false` to skip Python tabs and run R only |

---

## Step 3: Pre-Flight Validation (Before Rendering)

Before running a full Quarto render, perform these quick local checks so errors are caught early:

1. **Check parameter validity**:
   - `0 < threshold_min < threshold_max < 1` and `threshold_step > 0`.
   - Every `target_threshold` value lies in `(0, 1)` (warn if outside `[threshold_min, threshold_max]`, because the notebook matches the nearest evaluated DCA threshold).
   - If supplied: `0 < sample_size_prevalence < 1` and `0.5 < sample_size_cstatistic < 1`.
2. **Check the input dataset** (locally, without printing raw patient rows):
   - File exists at `data_path` and has extension `.csv`, `.tsv`, `.txt`, or `.rds`.
   - Exactly **one** outcome column matching (case- and punctuation-insensitive): `outcome`, `y`, `event`, `target`, `observed`, `status` — coded strictly as `0` and `1`, with both classes present.
   - Exactly **one** estimated probability column matching (case- and punctuation-insensitive): `predicted_prob`, `p`, `risk`, `prediction`, `predicted_risk`, `probability`, `predicted_probability` — numeric values within `[0, 1]` (exact `0` or `1` are automatically bounded to `[0.0001, 0.9999]`; values outside `[0, 1]` will stop execution).
   - Flag any missing outcome/probability rows (the notebook excludes them with a warning; remind the user about TRIPOD+AI Item 11 regarding imputation prior to estimating probabilities).
   - Note any additional columns (automatically tabulated as baseline predictors in `@tbl-predictors`).
   - If columns are missing, ambiguous (>1 matching alias), or invalid, report the exact issue and ask the user how they want to fix it. **Never modify the user's raw data file without explicit permission.**
3. **Check runtime tools**:
   - Confirm `quarto` is available (`quarto --version`; on Windows, if not in `PATH`, check `C:\Program Files\Quarto\bin\quarto.exe`).
   - Confirm `Rscript` is available (`Rscript --version`). Note that on a fresh machine, `.Rprofile` (Windows/macOS) or `renv::restore(prompt = FALSE)` (Linux) installs required R packages automatically on the first run (~5–15 minutes once; subsequent runs start immediately).
   - If `run_python: true`, verify Python and required packages (`numpy`, `pandas`, `scipy`, `statsmodels`, `matplotlib`)—preferring a project `.venv` (`.venv/Scripts/python.exe` on Windows or `.venv/bin/python` on macOS/Linux) and exporting `RETICULATE_PYTHON` to that interpreter. If Python packages are missing, offer either to set up `.venv` via `requirements.txt` or to proceed with `-P run_python:false`.

---

## Step 4: Execute `notebook_validation.qmd`

By default, **do not edit `notebook_validation.qmd`**. Pass parameters at runtime via Quarto CLI `-P` flags so the repository stays clean and the command is reproducible.

### Standard CLI Execution

```bash
quarto render notebook_validation.qmd --to html --cache-refresh \
  -P use_file_chooser:false \
  -P data_path:process_data/validation_sample_2000.csv
```

Append `-P <param>:<value>` only for parameters that differ from defaults (always include `-P use_file_chooser:false` and `-P data_path:...`).

### Critical CLI Parameter Rules

1. **Omit `null` parameters**: Never pass `-P sample_size_prevalence:null` or `-P sample_size_cstatistic:null` on the command line (Quarto may pass the literal string `"null"`). Simply omit those flags whenever they stay at their default `null`.
2. **Use forward slashes in paths**: Always format `data_path` with `/` even on Windows (e.g., `process_data/my_cohort.csv` or `C:/data/my_cohort.csv`).
3. **Quote paths with spaces or list values**: For example, `-P "data_path:process_data/my cohort.csv"` or `-P "target_threshold:[0.10, 0.20]"`.
4. **Complex parameter fallback (`--execute-params`)**: If multiple list values or paths with special characters/colons cause shell quoting issues, write a temporary YAML file (e.g., `_validation_params.yml` containing the selected key-value pairs), execute:
   ```bash
   quarto render notebook_validation.qmd --to html --cache-refresh --execute-params _validation_params.yml
   ```
   and delete the temporary YAML file afterward (unless the user wants to keep it).
5. **Saving parameters to YAML (only on request)**: Only edit the `params:` block in `notebook_validation.qmd` if the user explicitly asks to persist their settings in the notebook (e.g., so clicking **Render** in RStudio later reuses them).

### Alternative Execution from R (If Requested)

```r
quarto::quarto_render(
  "notebook_validation.qmd",
  cache_refresh = TRUE,
  execute_params = list(
    data_path = "process_data/your_file.csv",
    use_file_chooser = FALSE,
    run_python = TRUE
  )
)
```

---

## Step 5: Verify Outputs and Summarize Validation Results

After `quarto render` exits with status `0`:

1. **Verify generated artifacts exist**:
   - Compiled HTML report: `notebook_validation.html`
   - R bundle (`validation_reproducible/`):
     - `data/validation_predictions_used.csv` (and `data/synthetic_validation_data.csv` if `generate_synthetic_data: true`)
     - `figures/validation_panel.png`, `figures/validation_panel.pdf`, `figures/risk_distribution.png`, `figures/risk_distribution_violin.png`, `figures/calibration_loess.png`, `figures/calibration_rcs.png`, `figures/decision_curve.png` (plus `figures/synthetic_distribution.png` if synthetic data enabled)
     - `tables/cohort_summary.csv`, `tables/sample_size_criteria_breakdown.csv`, `tables/discrimination_results.csv`, `tables/calibration_results.csv`, `tables/decision_curve_results.csv`, `tables/performance_results.csv`, `tables/validation_summary_table.csv`, `tables/performance_results_extended.csv` (plus `tables/predictor_summary.csv` when predictors are present, and `tables/synthetic_performance_comparison.csv` when synthetic data enabled)
   - Python bundle (`validation_reproducible_python/`): matching `data/`, `figures/`, and `tables/` outputs when `run_python: true` (synthetic data is R-only).
2. **Read the exported CSV tables and present an accurate summary** (never fabricate or estimate numbers):
   - **Cohort & sample-size precision** (`cohort_summary.csv`): sample size (N), events, observed event rate, required N and events (`pmvalsampsize`), and adequacy status.
   - **Discrimination** (`discrimination_results.csv`): AUROC (c-statistic) with logit-based 95% CI.
   - **Calibration** (`calibration_results.csv`): Calibration intercept, calibration slope, and O/E ratio with 95% CIs.
   - **Clinical utility** (`validation_summary_table.csv`): Net Benefit at the user's `target_threshold`(s).
   - **Synthetic comparison** (`synthetic_performance_comparison.csv`, if enabled): Observed vs. synthetic metrics, noting synthetic data are illustrative only.
3. **Share paths, reproducibility command, and next steps**:
   - Show the exact `quarto render` command executed and where `notebook_validation.html` and `validation_reproducible/` (and `validation_reproducible_python/`, if enabled) were saved.
   - Remind the user to **always double-check** the chosen parameters, the compiled `notebook_validation.html` report, and the exported CSV tables/figures directly, since LLM-assisted workflows are not bulletproof and can fail or misinterpret details.
   - Offer to persist the chosen settings into the YAML header of `notebook_validation.qmd` if the user wants future RStudio **Render** clicks to reuse them.
   - Briefly remind the user of **TRIPOD+AI** checks outside automated calculation: missing-data handling before risk estimation (Item 11), comparison with the development cohort (Items 16, 20b–20c), clustered/multicenter structure (Items 12d, 23b), and subgroup/fairness evaluations (Items 14, 23a).

---

## Troubleshooting

- **`quarto` command not found (Windows)**: Retry with `"C:/Program Files/Quarto/bin/quarto.exe"` or ask the user to install Quarto CLI (>= 1.4) and restart their terminal.
- **First-run R package / `renv::restore()` errors on Windows**: Suggest running `options(renv.config.install.transactional = FALSE); renv::restore(prompt = FALSE)` in R, or installing CRAN binaries directly as documented in `README.md`.
- **Python / `reticulate` errors**: Point `RETICULATE_PYTHON` to `.venv` (after `python -m venv .venv` and `pip install -r requirements.txt`), or re-run with `-P run_python:false` for R-only output.
- **Column detection or value errors**: Report the exact column names found versus accepted aliases (`outcome`/`y`/`event`/`target`/`observed`/`status` and `predicted_prob`/`p`/`risk`/`prediction`/`predicted_risk`/`probability`/`predicted_probability`), and verify outcomes are strictly `0`/`1` with estimated probabilities in `[0, 1]`.
