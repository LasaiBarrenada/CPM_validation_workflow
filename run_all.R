# Entry point: regenerates all figures, tables, and the manuscript from scratch.
# Usage: Rscript run_all.R
setwd(if (requireNamespace("here", quietly = TRUE)) here::here() else getwd())

is_ci <- nzchar(Sys.getenv("CI")) || nzchar(Sys.getenv("GITLAB_CI"))
args <- c("render", "binary_prediction_model_evaluation_R_only.qmd", "--cache-refresh")
if (is_ci) {
  # In CI runners, subsample validation data to 1,000 to avoid memory exhaustion (OOM killed)
  args <- c(args, "-P", "validation_sample_size:1000")
}

status <- system2("quarto", args)
if (status != 0) stop("quarto render failed with status ", status)
