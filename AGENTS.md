# Agent Instructions — Binary Clinical Prediction Model Validation Workflow

## FIRST STEP: Read the Validation Skill Immediately

Whenever a user opens this repository, shares the repository link (`https://github.com/LasaiBarrenada/CPM_validation_workflow` or `https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow`), or asks to validate a binary clinical prediction model or dataset, **read and follow [`.agents/skills/validate-prediction-model/SKILL.md`](./.agents/skills/validate-prediction-model/SKILL.md) first** before replying or running any commands.

- **Local paths:** `.agents/skills/validate-prediction-model/SKILL.md` (and identical Claude Code mirror at `.claude/skills/validate-prediction-model/SKILL.md`; concise LLM index at `llms.txt`)
- **Raw URL (for web/remote AI assistants — public GitHub mirror):** `https://raw.githubusercontent.com/LasaiBarrenada/CPM_validation_workflow/main/.agents/skills/validate-prediction-model/SKILL.md`
- **Public GitHub mirror (preferred for remote AI fetching/cloning, as KU Leuven GitLab may restrict automated access):** `https://github.com/LasaiBarrenada/CPM_validation_workflow`

*(If the user explicitly asks for repository development, bug fixes, or reproducing the GUSTO-I manuscript via `Rscript manuscript/run_manuscript.R`, follow their explicit request instead of starting the custom-data validation wizard.)*

## Repository Entry Points

| Task | Primary Entry Point |
| :--- | :--- |
| **Validate a custom binary prediction model (guided AI workflow)** | [`.agents/skills/validate-prediction-model/SKILL.md`](./.agents/skills/validate-prediction-model/SKILL.md) -> [`notebook_validation.qmd`](./notebook_validation.qmd) |
| **Zero-code interactive validation app** | [`app.R`](./app.R) (live: <https://lasaibarrenada-cpm-validation-suite.share.connect.posit.cloud>) |
| **Reproduce the published GUSTO-I manuscript** | `Rscript manuscript/run_manuscript.R` (or `--fast` for a 1,000-row smoke test) |
| **Verify R / Python numerical parity** | `Rscript tests/parity_check.R` |

## Default Execution Rules for `notebook_validation.qmd`

- **Keep `notebook_validation.qmd` unmodified by default:** Pass user-specified parameters at runtime via `quarto render notebook_validation.qmd --to html --cache-refresh -P ...` (or `--execute-params`). Only edit the YAML `params:` block inside `notebook_validation.qmd` if the user explicitly asks to persist their parameters.
- **Headless safety:** Always pass `-P use_file_chooser:false` so rendering does not block on a GUI file dialog.
- **Omit `null` defaults:** Do not pass `-P sample_size_prevalence:null` or `-P sample_size_cstatistic:null`; omit those flags when keeping the default `null`.
- **Integrity:** Never fabricate validation metrics or modify the user's raw data file without explicit permission.
