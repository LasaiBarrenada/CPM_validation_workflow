# Project Status

## Current state

The manuscript appendix includes a structured visual guide and high-resolution screenshots stored in the dedicated `manuscript/screenshots/` folder, illustrating how to navigate the GitLab repository, download source ZIP archives, and perform interactive validations with the CPM Validation Suite web application. The extended performance measures table (Table 3) flows contiguously beneath the Appendix section title.

## Completed

- Placed all authentic interface screenshots into the dedicated `manuscript/screenshots/` directory (`gitlab_download_zip.png`, `app_screenshot_data_exploration.png`, `app_screenshot_calibration.png`, `app_screenshot_decision_curves.png`, and `app_screenshot_reproducibility.png`).
- Fixed LaTeX page layout in `manuscript/reproducible_workflow.qmd` by configuring `gt` with `latex.use_longtable = TRUE`, compact padding, and proportional typography so Table 3 begins immediately beneath the Section 8.1 title on Page 24 rather than being separated across a page boundary.
- Authored Appendix B (`#sec-app-repo-guide`) and Appendix C (`#sec-app-shiny-guide`) in `manuscript/reproducible_workflow.qmd` with detailed explanations, image paths (`screenshots/...`), and figure cross-references.
- Updated main text references in the Introduction and Methods to cross-link directly to Appendix B and Appendix C.
- Re-rendered the complete manuscript in both HTML (`reproducible_workflow.html`) and PDF (`reproducible_workflow.pdf`) with zero errors.
- Verified parity check (`tests/parity_check.R`).

## Open items

- No follow-up items identified for this documentation change.
