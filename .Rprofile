source("renv/activate.R")
local({
  required_pkgs <- c(
    "knitr", "rmarkdown", "pROC", "dplyr", "tidyr", "ggplot2",
    "gt", "gtsummary", "dcurves", "CalibrationCurves",
    "pmvalsampsize", "rms", "gridExtra", "synthpop", "reticulate", "shiny", "bslib"
  )
  missing_pkgs <- required_pkgs[!vapply(required_pkgs, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing_pkgs) > 0) {
    r_maj_min <- paste0(R.version$major, ".", strsplit(R.version$minor, "\\.")[[1]][1])
    if (file.exists("renv.lock") && identical(r_maj_min, "4.5")) {
      message("First-time setup (R 4.5): restoring locked packages from renv.lock...")
      try(renv::restore(prompt = FALSE), silent = TRUE)
    }
    still_missing <- required_pkgs[!vapply(required_pkgs, requireNamespace, logical(1), quietly = TRUE)]
    if (length(still_missing) > 0) {
      message(
        "First-time setup for R ", getRversion(), ": installing precompiled binary packages (",
        paste(still_missing, collapse = ", "), ")..."
      )
      pkg_type <- if (.Platform$OS.type == "windows") "binary" else getOption("pkgType")
      try(utils::install.packages(still_missing, repos = "https://cloud.r-project.org", type = pkg_type))
    }
  }
})
