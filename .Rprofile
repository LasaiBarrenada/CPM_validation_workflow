source("renv/activate.R")
local({
  required_pkgs <- c(
    "knitr", "rmarkdown", "pROC", "dplyr", "tidyr", "ggplot2",
    "gt", "gtsummary", "dcurves", "CalibrationCurves",
    "pmvalsampsize", "rms", "gridExtra", "synthpop", "reticulate", "shiny", "bslib"
  )
  missing_pkgs <- required_pkgs[!vapply(required_pkgs, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing_pkgs) > 0) {
    if (file.exists("renv.lock")) {
      message("First-time setup: attempting renv::restore()...")
      try(renv::restore(prompt = FALSE), silent = TRUE)
    }
    still_missing <- required_pkgs[!vapply(required_pkgs, requireNamespace, logical(1), quietly = TRUE)]
    if (length(still_missing) > 0) {
      message(
        "R version (", getRversion(), ") differs from renv.lock or restore was incomplete.\n",
        "Installing precompiled binary packages for R ", getRversion(), ": ",
        paste(still_missing, collapse = ", ")
      )
      pkg_type <- if (.Platform$OS.type == "windows") "binary" else getOption("pkgType")
      try(utils::install.packages(still_missing, repos = "https://cloud.r-project.org", type = pkg_type))
    }
  }
})
