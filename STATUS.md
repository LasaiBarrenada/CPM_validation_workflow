# Project Status

## Current state

The README documents the validation workflows and manuscript reproduction steps.

## Completed

- Updated README examples to use standard Markdown language identifiers (not Quarto chunk syntax) for GitLab language badges and syntax highlighting. Manuscript execution commands have separate shell-specific blocks.
- Changed the article type to "Tutorial / Software" (front matter and submission-metadata list in the manuscript). Not re-rendered yet.
- Renamed calibration exports: `calibration.png` -> `calibration_loess.png` and `calibration2.png` -> `calibration_rcs.png` in the manuscript, notebook (R and Python), README and `.gitlab-ci.yml`. Not re-rendered yet; `app.R` exports a single `calibration` plot and was left unchanged.
- Centered all cells (metric, estimate, 95% CI) in the validation-panel summary table in the manuscript, notebook and app; wired the manuscript `font_size` parameter into the validation panel text. Not re-rendered yet.
- Moved the validation-panel figure (`@fig-validation-panel`) to appear right after its first reference in the manuscript; the plotting chunk stays in place but is hidden and only saves `validation_panel.png`, which is embedded as a Markdown image. Not mirrored in `notebook_validation.qmd`, where the figure stays inline after the analysis.

## Open items

- No follow-up items identified for this documentation change.
