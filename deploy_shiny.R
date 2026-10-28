# ==============================================================================
# Deploy CPM Validation Suite Shiny Application to Posit Cloud
# ==============================================================================

if (!requireNamespace("rsconnect", quietly = TRUE)) {
  install.packages("rsconnect")
}

message("Deploying CPM Validation Suite to Posit Cloud...")

rsconnect::deployApp(
  appDir = ".",
  appPrimaryDoc = "app.R",
  appFiles = c(
    "app.R",
    "process_data/validation_sample_2000.csv"
  ),
  appName = "cpm_validation",
  appTitle = "CPM Validation Suite",
  appMode = "shiny",
  account = "lasaibarrenada",
  server = "connect.posit.cloud",
  quarto = FALSE,
  launch.browser = TRUE
)

