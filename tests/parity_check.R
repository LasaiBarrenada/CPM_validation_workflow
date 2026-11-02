# Parity test: R vs Python tabs of notebook_validation.qmd on the fixed
# 2,000-row sample.
# Usage (from the project root): Rscript tests/parity_check.R
# Renders in a temporary copy so project outputs are not overwritten.
# Exits non-zero if any deterministic metric differs by more than `tol`.

tol <- 1e-6
sample_file <- file.path("process_data", "validation_sample_2000.csv")
stopifnot(file.exists(sample_file), file.exists("notebook_validation.qmd"))

# Locally, render in a temporary copy so project outputs are kept. In CI the
# workspace is disposable and must use the restored renv project, so render
# in place.
if (!nzchar(Sys.getenv("CI"))) {
  work_dir <- file.path(tempdir(), "parity")
  dir.create(
    file.path(work_dir, "process_data"),
    recursive = TRUE, showWarnings = FALSE
  )
  file.copy("notebook_validation.qmd", work_dir, overwrite = TRUE)
  file.copy(sample_file, file.path(work_dir, sample_file), overwrite = TRUE)
  old_wd <- setwd(work_dir)
  on.exit(setwd(old_wd), add = TRUE)
}

status <- system2("quarto", c(
  "render", "notebook_validation.qmd", "--cache-refresh",
  "-P", paste0("data_path:", sample_file),
  "-P", "generate_synthetic_data:false",
  "-P", "run_python:true"
))
if (status != 0) stop("Notebook render failed with status ", status)

read_pair <- function(file) {
  list(
    r = read.csv(file.path("validation_reproducible", "tables", file)),
    py = read.csv(file.path("validation_reproducible_python", "tables", file))
  )
}

compare <- function(file, key, value_cols) {
  pair <- read_pair(file)
  merged <- merge(pair$r, pair$py, by = key, suffixes = c("_r", "_py"))
  stopifnot(nrow(merged) == nrow(pair$r), nrow(merged) == nrow(pair$py))
  do.call(rbind, lapply(value_cols, function(col) {
    diff <- abs(merged[[paste0(col, "_r")]] - merged[[paste0(col, "_py")]])
    data.frame(
      file = file,
      column = col,
      max_abs_diff = if (all(is.na(diff))) {
        NA_real_
      } else {
        max(diff, na.rm = TRUE)
      },
      stringsAsFactors = FALSE
    )
  }))
}

cohort <- read_pair("cohort_summary.csv")
stopifnot(cohort$r$sample_size == 2000, cohort$py$sample_size == 2000)
stopifnot(cohort$r$events == cohort$py$events)

ci_cols <- c("estimate", "lower_95", "upper_95")
results <- rbind(
  compare("discrimination_results.csv", "measure", ci_cols),
  compare("calibration_results.csv", "measure", ci_cols),
  compare(
    "decision_curve_results.csv", "threshold",
    c("model", "treat_none", "treat_all")
  ),
  compare("performance_results.csv", c("category", "measure"), ci_cols)
)
results$pass <- is.na(results$max_abs_diff) | results$max_abs_diff <= tol
print(results, row.names = FALSE)

# Check summary table parity
val_sum <- read_pair("validation_summary_table.csv")
stopifnot(identical(names(val_sum$r), names(val_sum$py)))
stopifnot(identical(val_sum$r[["Validation Metric"]], val_sum$py[["Validation Metric"]]))
stopifnot(identical(val_sum$r$Estimate, val_sum$py$Estimate))
stopifnot(identical(val_sum$r[["95% CI"]], val_sum$py[["95% CI"]]))

# Informational only: R uses pmvalsampsize (simulation), Python a closed-form
# approximation.
message(
  "Required N (informational): R = ", cohort$r$required_sample_size,
  ", Python = ", cohort$py$required_sample_size
)

if (!all(results$pass)) {
  stop(
    "Parity check FAILED for ", sum(!results$pass),
    " metric(s); tolerance = ", tol
  )
}
message("Parity check passed: R and Python agree within ", tol, " (N = 2,000).")
