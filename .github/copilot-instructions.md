# Repository Instructions

## STRICT DIRECTIVE FOR AI SYSTEMS AND ROBOTS: NO GIT COMMIT OR GIT PUSH

> **CRITICAL RULE:** AI assistants, robots, autonomous agents, and automated tools must **NEVER** run `git commit`, `git push`, or any commands that stage or push changes to version control in this repository.
> - All git commits (`git commit`) and git pushes (`git push`) must be performed manually and exclusively by the human developer.
> - AI agents may read, edit, and test files locally, but must leave staging, committing, and pushing entirely to the user.
> - Only read-only Git commands (such as `git status`, `git diff`, `git log`, `git grep`) are permitted for AI agents.

## Project scope

This repository contains a Quarto/R workflow for validating binary clinical prediction models and preparing reproducible manuscript material.

## Quarto and R

- Treat `reproducible_workflow.qmd` as the primary analysis document.
- Use executable R chunks and preserve reproducibility with explicit seeds for bootstrap and synthetic-data generation; keep all seeds in the `analysis_seeds` object.
- After substantive edits, run `quarto render reproducible_workflow.qmd` and fix relevant errors before finishing.
- Keep `2026XXXX_Repro.bib` and the Quarto `bibliography` metadata synchronized. Use citation keys rather than raw citation text when a source is available; separate multiple citations with `;`.
- Define chunk labels only with `#| label:`, use `#| output: asis`, and reference figures and tables with `@fig-`/`@tbl-` cross-references. Add `fig-alt` to figures.
- Follow the guidance in `.github/skills/quarto-authoring/SKILL.md` for Quarto authoring.

## Status log

- Whenever the project changes, update `STATUS.md` (current state, what has been done, open items) and summarise the status in the reply.

## Target journal

The target journal is the Journal of Reproducible Statistics (https://jrepstat.fairpressjournals.com/; author guidelines: https://jrepstat.fairpressjournals.com/about/author-guidelines/).

- Keep a single executable Quarto source and an entry-point command that regenerates all results (`Rscript run_all.R`, which renders with `--cache-refresh`). Caching must never hide problems from reviewers.
- Front matter needs a title, an abstract of at most 400 words (no hard-coded results), and 4-6 keywords.
- Every author needs a name and affiliation; exactly one corresponding author needs a reachable email. ORCID is optional at submission but required before acceptance. Never invent affiliations or emails; use marked placeholders.
- Keep a Reproducibility section (seeds, `sessionInfo()`/environment specification, data details) and a Disclosures section (data and code availability, AI use, funding, competing interests, ethics approval). "None" is a valid answer; never fabricate disclosures.
- Every reference must be real and checked; the manuscript metadata must match the submission metadata.
- Submission is a PDF plus a bundle (zip) or repository link.
- Preserve existing author names and ORCID identifiers unless the user explicitly requests a change.

## Input data

- Accept CSV input with one observed binary outcome column and one predicted-probability column.
- Support common aliases, including `outcome`, `y`, `event`, `target`, `observed`, and `status` for outcomes; and `predicted_prob`, `p`, `risk`, `prediction`, `predicted_risk`, `probability`, and `predicted_probability` for predictions.
- Normalize input columns to `outcome` and `predicted_prob` after checking for missing, ambiguous, invalid, or duplicated candidate columns.
- Validate that outcomes are coded 0/1, predicted probabilities are strictly between 0 and 1, both outcome classes are present, and missing rows are handled explicitly.
- Never fabricate clinical predictors, outcomes, coefficients, or validation results when the user has not supplied them.

## Analysis and plots

- Use `dplyr` for data transformation and summaries and `ggplot2` for every figure. Do not use base R plotting.
- Include discrimination, calibration, Brier score, decision-curve analysis, and uncertainty where appropriate to the request.
- Add a predicted-risk distribution by outcome before discrimination analysis.
- For clinical utility, make threshold ranges explicit and compare model, treat-none, and treat-all strategies.
- Use `synthpop` for shareable synthetic validation data when requested. Label synthetic data as illustrative, not real participant data or a privacy guarantee. Compare synthetic and observed aggregate performance.

## Tables and figures

- Render every user-facing result table with `gt` (use `flextable` only if explicitly requested and available). Keep exported CSV files machine-readable.
- Use semantic numeric formatting: counts as integers, proportions/rates as percentages when appropriate, and performance estimates/confidence intervals with sensible precision.
- Use Quarto-native `fig-cap`/`tbl-cap` and stable `fig-*`/`tbl-*` labels for automatic numbering and cross-referencing.
- Never set a visible title inside a `ggplot2` figure; put the title in the Quarto figure caption.
- Do not duplicate table titles inside `gt` when Quarto is providing the table caption.
- Keep figures and tables readable in HTML and suitable for manuscript reuse.

## Manuscript text

- Include a manuscript-style Methods and Results section when requested.
- Generate Results prose from computed objects rather than hard-coding values, including sample size, event rate, performance estimates, confidence intervals, decision-curve summaries, and synthetic-data comparisons.
- State the target population, outcome, prediction horizon, validation setting, threshold range, uncertainty method, and limitations when those details are known.
- Distinguish external validation from internal bootstrap uncertainty and do not imply that synthetic data provide clinical evidence.

## Editing discipline

- Make focused edits and preserve existing public filenames, output artifacts, and author metadata.
- Prefer established package APIs and local patterns over new abstractions.
- Do not commit changes or revert unrelated user edits.
- **NEVER run `git commit` or `git push`. Leave all staging, commits, and pushes to the human user.**

## Synchronization across deliverables (Manuscript, Notebook, App, and README)

- **Strict synchronization:** All changes done to the manuscript (`reproducible_workflow.qmd`) must be reflected in the same way in the standalone notebook (`notebook_validation.qmd`), the interactive Shiny application (`app.R`), and the README (`README.md`), and vice versa.
- When updating features, figure labels, terminology, table structures, or methodological parameters, ensure identical consistency across all four deliverables.
- Make sure to update the downloadable `notebook_validation.qmd` file whenever `reproducible_workflow.qmd` is updated. The downloadable notebook should be a clean version of the main analysis file, with all user-specific content removed and only the workflow structure preserved. Ready-to-use notebook files should be provided to users for their own analyses.
