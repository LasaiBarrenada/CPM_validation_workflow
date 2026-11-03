source("renv/activate.R")
if (!nzchar(Sys.getenv("CI"))) {
  local({
    required_pkgs <- c(
      "knitr", "rmarkdown", "pROC", "dplyr", "tidyr", "ggplot2",
      "gt", "gtsummary", "dcurves", "CalibrationCurves",
      "pmvalsampsize", "rms", "gridExtra", "synthpop", "reticulate", "shiny", "bslib"
    )
    missing_pkgs <- required_pkgs[!vapply(required_pkgs, requireNamespace, logical(1), quietly = TRUE)]
    if (length(missing_pkgs) > 0) {
      message(
        "First-time setup for R ", getRversion(), ": installing precompiled binary packages (",
        paste(missing_pkgs, collapse = ", "), ")..."
      )
      pkg_type <- if (.Platform$OS.type == "windows") "binary" else getOption("pkgType")
      try(utils::install.packages(missing_pkgs, repos = "https://cloud.r-project.org", type = pkg_type))
    }
  })
}
