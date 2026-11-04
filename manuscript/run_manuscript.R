# Entry point: regenerates all figures, tables, and the manuscript from scratch.
# Usage: Rscript manuscript/run_manuscript.R [--fast] (from project root)
#    or: Rscript run_manuscript.R [--fast] (from manuscript/ directory)
if (!file.exists("manuscript/reproducible_workflow.qmd") && file.exists("reproducible_workflow.qmd")) {
  setwd("..")
}

if (file.exists("renv.lock") && (!requireNamespace("knitr", quietly = TRUE) || !requireNamespace("rmarkdown", quietly = TRUE))) {
  renv::restore(prompt = FALSE)
}

cli_args <- commandArgs(trailingOnly = TRUE)
render_args <- c("render", "manuscript/reproducible_workflow.qmd", "--cache-refresh")

# Optional fast preview / testing flag (subsamples to N = 1,000 for rapid iteration):
# Usage: Rscript manuscript/run_manuscript.R --fast
if ("--fast" %in% cli_args) {
  render_args <- c(render_args, "-P", "validation_sample_size:1000")
}

status <- system2("quarto", render_args)
if (status != 0) stop("quarto render failed with status ", status)

