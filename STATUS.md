# Project status

Last updated: 2026-10-11

## Current state

- Primary document: `binary_prediction_model_evaluation_R_only.qmd` (HTML and PDF both render).
- Target journal: Journal of Reproducible Statistics (https://jrepstat.fairpressjournals.com/).
- Entry point: `Rscript run_all.R` (HTML render with `--cache-refresh`; does not yet build the PDF).
- Nothing is committed to git.

## Done

- Risk distributions: density plot plus violin plot with jittered points, side by side with subfigure labels (a)/(b).
- All interactive (plotly) plots removed; figures are static ggplot2 with PNG exports in `figures/`.
- Click-to-enlarge figures via `lightbox: auto`.
- Quarto skill imported to `.github/skills/quarto-authoring/`.
- Journal improvements: title typo fixed, abstract and keywords added, citation syntax fixed, `@fig-`/`@tbl-` cross-references, duplicate chunk labels removed, `fig-alt` added, centralised `analysis_seeds`, Reproducibility section (seeds table, `sessionInfo()`), Disclosures section, `run_all.R`.
- `.github/copilot-instructions.md` updated with a "Target journal" section.
- TinyTeX installed (`%APPDATA%\TinyTeX`); PDF render works.
- PDF format block added: long code lines wrap at page width (via `fvextra`), `code-fold` off, figures pinned with `fig-pos: "H"`.

## Open items

- Author affiliations and exactly one corresponding author with email (placeholder comment in YAML).
- Disclosures to complete: repository URL, AI use, funding, competing interests, ethics, reference-list check.
- Bootstrap table: the `oe_ratio` row is resampled as a Brier score, not an O/E ratio (not fixed, would change results).
- PDF: wrapped output blocks (e.g. `sessionInfo()`) not visually verified; PDF not yet built by `run_all.R`.
- No `renv.lock`; run `renv::snapshot()` for a full environment specification.
- Verify the `barrenadaClusteredFlexibleCalibration2026` citation matches the intended sentence.
