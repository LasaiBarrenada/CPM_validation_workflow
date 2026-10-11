# Entry point: regenerates all figures, tables, and the manuscript from scratch.
# Usage: Rscript run_all.R
setwd(if (requireNamespace("here", quietly = TRUE)) here::here() else getwd())

status <- system2(
  "quarto",
  c("render", "binary_prediction_model_evaluation_R_only.qmd", "--cache-refresh")
)
if (status != 0) stop("quarto render failed with status ", status)
