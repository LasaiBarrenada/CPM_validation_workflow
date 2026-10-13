#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#| label: template-download-button
#| echo: false
#| output: asis
#| cache: false
template_uri <- xfun::base64_uri("template_validation_workflow.qmd")
cat(sprintf(
  '<a href="%s" class="btn btn-outline-primary" role="button" download="template_validation_workflow.qmd"><i class="bi bi-download"></i> Download template_validation_workflow.qmd</a>',
  template_uri
))
```
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#| code-summary: "Generate an illustrative synthetic dataset and fit a logistic regression model"
#| cache: true
figures_dir <- "figures"
tables_dir <- "tables"
raw_data_dir <- "raw_data"
process_data_dir <- "process_data"
dir.create(figures_dir, showWarnings = FALSE, recursive = TRUE)
dir.create(tables_dir, showWarnings = FALSE, recursive = TRUE)
dir.create(raw_data_dir, showWarnings = FALSE, recursive = TRUE)
dir.create(process_data_dir, showWarnings = FALSE, recursive = TRUE)
use_synthetic_example <- TRUE

analysis_seeds <- c(
  example_data = 20261008,
  synthetic_data = 20261016
)

if (use_synthetic_example) {
set.seed(analysis_seeds[["example_data"]])

predictor_names <- paste0("predictor_", 1:10)
simulation_coefficients <- 1.7 * c(
  0.60, -0.50, 0.40, 0.35, -0.30,
  0.25, 0.20, -0.25, 0.30, -0.20
)
target_event_fraction <- 0.30

generate_synthetic_cohort <- function(sample_size) {
  predictors <- as.data.frame(
    matrix(
      rnorm(sample_size * length(predictor_names)),
      nrow = sample_size,
      dimnames = list(NULL, predictor_names)
    )
  )
  linear_predictor <- as.vector(as.matrix(predictors) %*% simulation_coefficients)
  intercept <- uniroot(
    function(candidate_intercept) {
      mean(plogis(candidate_intercept + linear_predictor)) -
        target_event_fraction
    },
    interval = c(-20, 20)
  )$root
  predictors$outcome <- rbinom(
    sample_size,
    size = 1,
    prob = plogis(intercept + linear_predictor)
  )
  predictors
}

development_data <- generate_synthetic_cohort(sample_size = 5000)
raw_dataset <- generate_synthetic_cohort(sample_size = 1000)
logistic_model <- glm(
  reformulate(predictor_names, response = "outcome"),
  data = development_data,
  family = binomial()
)

raw_dataset$predicted_prob <- predict(
  logistic_model,
  newdata = raw_dataset,
  type = "response"
)

write.csv(
  raw_dataset[, c(predictor_names, "outcome"), drop = FALSE],
  file.path(raw_data_dir, "raw_dataset.csv"),
  row.names = FALSE
)
write.csv(
  raw_dataset[, c("outcome", "predicted_prob"), drop = FALSE],
  file.path(process_data_dir, "intermediate_validation_results.csv"),
  row.names = FALSE
)
}
#
#
#
#
#
#| code-summary: "Show setup and data import"
#| cache: false
if (file.exists("renv.lock")) {
  renv::restore(prompt = FALSE)
}
library(pROC)
library(dplyr)
library(ggplot2)
library(synthpop)
library(gt)
library(dcurves)

format_results_table <- function(
  data,
  file_name,
  decimals = 2,
  count_columns = character(),
  percent_columns = character()
) {
  result_table <- gt(data) |>
    opt_row_striping() |>
    tab_options(
      table.font.size = px(13),
      table.border.top.width = px(2),
      table.border.top.color = "#1f4e5f",
      table.border.bottom.width = px(2),
      table.border.bottom.color = "#1f4e5f"
    )

  numeric_columns <- setdiff(
    names(data)[vapply(data, is.numeric, logical(1))],
    c(count_columns, percent_columns)
  )
  if (length(numeric_columns) > 0) {
    result_table <- result_table |>
      fmt_number(columns = all_of(numeric_columns), decimals = decimals)
  }
  if (length(count_columns) > 0) {
    result_table <- result_table |>
      fmt_number(columns = all_of(count_columns), decimals = 0)
  }
  if (length(percent_columns) > 0) {
    result_table <- result_table |>
      fmt_percent(columns = all_of(percent_columns), decimals = 1)
  }
  gt::gtsave(result_table, file.path(tables_dir, file_name))
  result_table
}

data_path <- file.path(process_data_dir, "intermediate_validation_results.csv")
use_file_chooser <- FALSE
if (use_file_chooser && interactive()) {
  data_path <- file.choose()
}

raw_data <- read.csv(data_path, stringsAsFactors = FALSE, check.names = FALSE)
normalised_names <- tolower(gsub("[^a-z0-9]", "", names(raw_data)))

find_column <- function(candidates, label) {
  matches <- which(normalised_names %in% candidates)
  if (length(matches) == 0) {
    stop(
      "Could not identify the ", label, ". Accepted names are: ",
      paste(candidates, collapse = ", "),
      ". Available columns are: ", paste(names(raw_data), collapse = ", ")
    )
  }
  if (length(matches) > 1) {
    stop("More than one possible ", label, " column was found: ", paste(names(raw_data)[matches], collapse = ", "))
  }
  matches
}

outcome_column <- find_column(
  c("outcome", "y", "event", "target", "observed", "status"),
  "outcome"
)
probability_column <- find_column(
  c("predictedprob", "p", "risk", "prediction", "predictedrisk", "probability", "predictedprobability"),
  "predicted probability"
)
if (outcome_column == probability_column) {
  stop("The outcome and predicted probability must be different columns.")
}

n_initial <- nrow(raw_data)
validation_data <- raw_data |>
  transmute(
    outcome = raw_data[[outcome_column]],
    predicted_prob = raw_data[[probability_column]]
  ) |>
  filter(!is.na(outcome), !is.na(predicted_prob))
n_excluded <- n_initial - nrow(validation_data)
if (n_excluded > 0) {
  warning(
    "Missing data detected: ", n_excluded, " of ", n_initial,
    " participants (", round(100 * n_excluded / n_initial, 1),
    "%) had missing outcome or predicted probability and were excluded (complete-case analysis). ",
    "In accordance with methodological guidelines, consider multiple imputation if missingness is substantial."
  )
}

if (!all(validation_data$outcome %in% c(0, 1))) {
  stop("outcome must contain only 0 and 1.")
}

# Bound extreme predicted probabilities to avoid numerical errors in logit transformation (e.g. tree-based models)
eps_prob <- 1e-4
if (any(validation_data$predicted_prob <= 0 | validation_data$predicted_prob >= 1)) {
  warning(
    "Some predicted probabilities were outside (0, 1). Bounding values to [",
    eps_prob, ", ", 1 - eps_prob, "] to enable logit transformation."
  )
  validation_data$predicted_prob <- pmin(pmax(validation_data$predicted_prob, eps_prob), 1 - eps_prob)
}

if (length(unique(validation_data$outcome)) < 2) {
  stop("Both outcome classes are required for validation.")
}

validation_data$logit_prediction <- qlogis(validation_data$predicted_prob)
event_rate <- mean(validation_data$outcome)
sample_size <- nrow(validation_data)
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#| label: fig-risk-distribution
#| fig-cap: "Predicted-risk density curves and violin plots by observed outcome; points show individual participants."
#| code-summary: "Show predicted-risk distribution code"
#| cache: false
#| fig-show: hold
#| layout-ncol: 2
#| fig-subcap:
#|   - "Predicted-risk density by observed outcome"
#|   - "Predicted-risk violin plot with jittered participant values"
risk_distribution_data <- validation_data |>
  mutate(
    outcome_group = factor(
      outcome,
      levels = c(0, 1),
      labels = c("No event", "Event")
    )
  )

risk_density_plot <- ggplot(
  risk_distribution_data,
  aes(predicted_prob, fill = outcome_group, colour = outcome_group)
) +
  geom_density(alpha = 0.20, linewidth = 0.8) +
  scale_x_continuous(limits = c(0, 1), labels = scales::label_percent()) +
  labs(
    x = "Predicted risk",
    y = "Density",
    fill = "Observed outcome",
    colour = "Observed outcome"
  ) +
  theme_classic()

risk_violin_plot <- ggplot(
  risk_distribution_data,
  aes(outcome_group, predicted_prob, fill = outcome_group)
) +
  geom_violin(trim = FALSE, alpha = 0.65, colour = "grey25") +
  geom_jitter(
    width = 0.12,
    height = 0,
    alpha = 0.3,
    size = 0.8,
    colour = "black"
  ) +
  scale_y_continuous(limits = c(0, 1), labels = scales::label_percent()) +
  labs(
    x = "Observed outcome",
    y = "Predicted risk",
    fill = "Observed outcome"
  ) +
  theme_classic()

ggsave(
  file.path(figures_dir, "risk_distribution.png"),
  plot = risk_density_plot,
  width = 8,
  height = 5,
  dpi = 300
)
ggsave(
  file.path(figures_dir, "risk_distribution_violin.png"),
  plot = risk_violin_plot,
  width = 8,
  height = 5,
  dpi = 300
)
print(risk_density_plot)
print(risk_violin_plot)
#
#
#
#
#
#
#
#
#| label: tbl-discrimination
#| tbl-cap: "Discrimination performance"
#| code-summary: "Show discrimination analysis"
#| cache: false
roc_obj <- roc(validation_data$outcome, validation_data$predicted_prob, quiet = TRUE)
auroc <- as.numeric(auc(roc_obj))
auroc_ci <- as.numeric(ci.auc(roc_obj, method = "delong"))
discrimination_results <- data.frame(
  measure = "AUROC",
  estimate = auroc,
  lower_95 = auroc_ci[1],
  upper_95 = auroc_ci[3]
)
write.csv(discrimination_results, file.path(tables_dir, "discrimination_results.csv"), row.names = FALSE)
format_results_table(
  discrimination_results,
  file_name = "discrimination_results.html",
  decimals = 2
) |>
  cols_label(
    measure = "Measure",
    estimate = "Estimate",
    lower_95 = "Lower 95% CI",
    upper_95 = "Upper 95% CI"
  )
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#| label: tbl-calibration
#| tbl-cap: "Calibration performance measures with closed-form 95% confidence intervals"
#| code-summary: "Show calibration analysis"
#| cache: false
# 1. Calibration-in-the-large (CITL) using offset
citl_model <- glm(
  outcome ~ 1,
  offset = logit_prediction,
  data = validation_data,
  family = binomial()
)
citl_est <- unname(coef(citl_model)[1])
citl_ci <- unname(confint.default(citl_model)[1, ])

# 2. Calibration slope (and intercept) from logistic recalibration framework
calibration_model <- glm(
  outcome ~ logit_prediction,
  data = validation_data,
  family = binomial()
)
slope_est <- unname(coef(calibration_model)[2])
slope_ci <- unname(confint.default(calibration_model)[2, ])

# 3. Observed-to-expected (O/E) ratio with Poisson log-scale CI
observed_events <- sum(validation_data$outcome)
expected_events <- sum(validation_data$predicted_prob)
oe_ratio <- observed_events / expected_events
se_ln_oe <- 1 / sqrt(observed_events)
oe_ci <- exp(log(oe_ratio) + c(-1.96, 1.96) * se_ln_oe)


calibration_results <- data.frame(
  measure = c("Calibration-in-the-large", "Calibration slope", "O/E ratio"),
  estimate = c(citl_est, slope_est, oe_ratio),
  lower_95 = c(citl_ci[1], slope_ci[1], oe_ci[1]),
  upper_95 = c(citl_ci[2], slope_ci[2], oe_ci[2])
)
write.csv(calibration_results, file.path(tables_dir, "calibration_results.csv"), row.names = FALSE)
format_results_table(
  calibration_results,
  file_name = "calibration_results.html",
  decimals = 3
) |>
  cols_label(
    measure = "Measure",
    estimate = "Estimate",
    lower_95 = "Lower 95% CI",
    upper_95 = "Upper 95% CI"
  )
#
#
#
#
#| label: fig-calibration
#| fig-cap: "Calibration plot comparing observed and predicted risk."
#| fig-alt: "Flexible calibration curve of observed proportion against predicted risk with a diagonal line for perfect calibration."
#| code-summary: "Show calibration plot code"
#| cache: false
#| fig-subcap: 
#|   - "LOESS smoothing"
#|   - "Restricted cubic spline smoothing"
library(CalibrationCurves)

calibration_curve <- CalibrationCurves::valProbggplot(
  p = validation_data$predicted_prob,
  y = validation_data$outcome,
  smooth = "loess",
  CL.smooth = "fill",
  logistic.cal = FALSE,
  dostats = FALSE,
  xlab = "Predicted risk",
  ylab = "Observed proportion"
)
ggsave(
  file.path(figures_dir, "calibration.png"),
  plot = calibration_curve$ggPlot,
  width = 8,
  height = 5,
  dpi = 300
)

calibration_curve_rcs <- CalibrationCurves::valProbggplot(
  p = validation_data$predicted_prob,
  y = validation_data$outcome,
  smooth = "rcs",
  CL.smooth = "fill",
  logistic.cal = FALSE,
  dostats = FALSE,
  xlab = "Predicted risk",
  ylab = "Observed proportion"
)
ggsave(
  file.path(figures_dir, "calibration2.png"),
  plot = calibration_curve_rcs$ggPlot,
  width = 8,
  height = 5,
  dpi = 300
)
calibration_curve$ggPlot
calibration_curve_rcs$ggPlot

#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#| label: fig-decision-curve
#| fig-cap: "Decision-curve analysis across threshold probabilities."
#| fig-alt: "Net benefit of the model, treat-all and treat-none strategies across threshold probabilities."
#| code-summary: "Show decision-curve analysis"
#| cache: false
thresholds <- seq(0.01, 0.99, by = 0.01)
dca_results <- dca(
  outcome ~ predicted_prob,
  data = validation_data,
  thresholds = thresholds,
  label = list(predicted_prob = "Model")
)
decision_curve <- dca_results |>
  as_tibble() |>
  select(threshold, variable, net_benefit) |>
  tidyr::pivot_wider(names_from = variable, values_from = net_benefit) |>
  transmute(
    threshold,
    model = predicted_prob,
    treat_none = none,
    treat_all = all
  )
write.csv(decision_curve, file.path(tables_dir, "decision_curve_results.csv"), row.names = FALSE)

p_decision_curve <- plot(dca_results, smooth = TRUE) +
  labs(x = "Threshold probability", y = "Net benefit") +
  theme_classic()

ggsave(
  file.path(figures_dir, "decision_curve.png"),
  plot = p_decision_curve,
  width = 8,
  height = 5,
  dpi = 300
)
p_decision_curve
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#| label: tbl-synthetic-performance
#| tbl-cap: "Observed and synthetic performance comparison"
#| code-summary: "Show synthpop data-generation code"
#| cache: true
set.seed(analysis_seeds[["synthetic_data"]])
synthetic_sample_size <- sample_size
synthetic_replicates <- 100

performance_from_data <- function(data) {
  candidate_roc <- roc(data$outcome, data$predicted_prob, quiet = TRUE)
  candidate_calibration <- glm(
    outcome ~ logit_prediction,
    data = data,
    family = binomial()
  )
  c(
    auroc = as.numeric(auc(candidate_roc)),
    calibration_intercept = unname(coef(candidate_calibration)[1]),
    calibration_slope = unname(coef(candidate_calibration)[2]),
    event_rate = mean(data$outcome)
  )
}

target_performance <- c(
  auroc = auroc,
  calibration_intercept = calibration_intercept,
  calibration_slope = calibration_slope,
  event_rate = event_rate
)

synthetic_input <- validation_data |>
  transmute(
    outcome = factor(outcome, levels = c(0, 1)),
    predicted_prob = predicted_prob
  )

synthpop_result <- synthpop::syn(
  synthetic_input,
  method = c("logreg", "normrank"),
  visit.sequence = c(2, 1),
  m = synthetic_replicates,
  k = synthetic_sample_size,
  proper = TRUE,
  print.flag = FALSE,
  seed = analysis_seeds[["synthetic_data"]]
)

prepare_synthetic_data <- function(data) {
  data |>
    transmute(
      outcome = as.numeric(as.character(outcome)),
      predicted_prob = pmin(pmax(as.numeric(predicted_prob), .Machine$double.eps), 1 - .Machine$double.eps)
    ) |>
    mutate(logit_prediction = qlogis(predicted_prob))
}

synthetic_candidates <- lapply(seq_len(synthetic_replicates), function(iteration) {
  candidate_data <- prepare_synthetic_data(synthpop_result$syn[[iteration]])
  candidate_performance <- performance_from_data(candidate_data)
  candidate_distance <- sum(
    ((candidate_performance - target_performance) /
       c(0.02, 0.20, 0.20, 0.02))^2
  )
  list(
    data = candidate_data,
    performance = candidate_performance,
    distance = candidate_distance
  )
})

best_candidate <- synthetic_candidates[[which.min(
  vapply(synthetic_candidates, function(candidate) candidate$distance, numeric(1))
)]]
synthetic_data <- best_candidate$data
synthetic_performance <- best_candidate$performance
write.csv(synthetic_data, file.path(process_data_dir, "synthetic_validation_data.csv"), row.names = FALSE)
write.csv(
  data.frame(
    measure = names(target_performance),
    observed = unname(target_performance),
    synthetic = unname(synthetic_performance)
  ),
  file.path(tables_dir, "synthetic_performance_comparison.csv"),
  row.names = FALSE
)

synthetic_comparison <- data.frame(
  measure = names(target_performance),
  observed = unname(target_performance),
  synthetic = unname(synthetic_performance)
)
format_results_table(
  synthetic_comparison,
  file_name = "synthetic_performance_comparison.html",
  decimals = 3
) |>
  cols_label(
    measure = "Measure",
    observed = "Observed",
    synthetic = "Synthetic"
  )
#
#
#
#
#| label: fig-synthetic-distribution
#| fig-cap: "Observed and synthetic predicted-probability distributions."
#| fig-alt: "Predicted-probability distributions of the observed validation data and the synthetic data shown together for comparison."
#| code-summary: "Show observed-versus-synthetic plot code"
#| cache: false
plot_data <- bind_rows(
  validation_data |>
    transmute(dataset = "Observed", predicted_prob),
  synthetic_data |>
    transmute(dataset = "Synthetic", predicted_prob)
)

synthetic_distribution_plot <- ggplot(
  plot_data,
  aes(predicted_prob, colour = dataset, fill = dataset)
) +
  geom_density(alpha = 0.15) +
  labs(
    x = "Predicted probability",
    y = "Density"
  ) +
  theme_classic()

ggsave(
  file.path(figures_dir, "synthetic_distribution.png"),
  plot = synthetic_distribution_plot,
  width = 8,
  height = 5,
  dpi = 300
)
synthetic_distribution_plot
#
#
#
#
#| label: tbl-cohort-summary
#| tbl-cap: "Summary of the validation cohort"
#| code-summary: "Show result-export code"
#| cache: false
write.csv(validation_data, file.path(process_data_dir, "validation_predictions_used.csv"), row.names = FALSE)
write.csv(discrimination_results, file.path(tables_dir, "discrimination_results.csv"), row.names = FALSE)
write.csv(calibration_results, file.path(tables_dir, "calibration_results.csv"), row.names = FALSE)
write.csv(decision_curve, file.path(tables_dir, "decision_curve_results.csv"), row.names = FALSE)
write.csv(synthetic_data, file.path(process_data_dir, "synthetic_validation_data.csv"), row.names = FALSE)
write.csv(synthetic_comparison, file.path(tables_dir, "synthetic_performance_comparison.csv"), row.names = FALSE)

cohort_summary <- data.frame(
  sample_size = sample_size,
  events = sum(validation_data$outcome == 1),
  non_events = sum(validation_data$outcome == 0),
  observed_event_rate = event_rate
)
write.csv(cohort_summary, file.path(tables_dir, "cohort_summary.csv"), row.names = FALSE)
format_results_table(
  cohort_summary,
  file_name = "cohort_summary.html",
  decimals = 3,
  count_columns = c("sample_size", "events", "non_events"),
  percent_columns = "observed_event_rate"
) |>
  cols_label(
    sample_size = "Sample size",
    events = "Events",
    non_events = "Non-events",
    observed_event_rate = "Observed event rate"
  )
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#| output: asis
#| code-summary: "Show manuscript-text generation code"
format_number <- function(value, digits = 2) {
  formatC(value, format = "f", digits = digits)
}

citl_row <- calibration_results |> filter(measure == "Calibration-in-the-large")
slope_row <- calibration_results |> filter(measure == "Calibration slope")
oe_row <- calibration_results |> filter(measure == "O/E ratio")

best_net_benefit <- decision_curve |>
  slice_max(model, n = 1, with_ties = FALSE)

cat(
  "The validation cohort included ", cohort_summary$sample_size,
  " participants, of whom ", cohort_summary$events, " (",
  format_number(100 * cohort_summary$observed_event_rate, 1),
  "%) experienced the outcome. The AUROC was ", format_number(auroc, 2),
  " (95% CI ", format_number(auroc_ci[1], 2), " to ",
  format_number(auroc_ci[3], 2), "; @tbl-discrimination). The calibration-in-the-large was ",
  format_number(citl_row$estimate, 2), " (95% CI ",
  format_number(citl_row$lower_95, 2), " to ",
  format_number(citl_row$upper_95, 2), "), the calibration slope was ",
  format_number(slope_row$estimate, 2), " (95% CI ",
  format_number(slope_row$lower_95, 2), " to ",
  format_number(slope_row$upper_95, 2), "), the observed-to-expected (O/E) ratio was ",
  format_number(oe_row$estimate, 2), " (95% CI ",
  format_number(oe_row$lower_95, 2), " to ",
  format_number(oe_row$upper_95, 2), "; @tbl-calibration). The greatest observed model net benefit was ",
  format_number(best_net_benefit$model, 3), " at a threshold probability of ",
  format_number(best_net_benefit$threshold, 2), " (@fig-decision-curve)."
)

cat(
  "\n\nThe selected synthetic dataset contained ", nrow(synthetic_data),
  " records and had an AUROC of ", format_number(synthetic_performance["auroc"], 2),
  ", compared with ", format_number(auroc, 2), " in the validation cohort. Its event rate was ",
  format_number(100 * synthetic_performance["event_rate"], 1),
  "% compared with ", format_number(100 * event_rate, 1),
  "% in the validation cohort (@tbl-synthetic-performance). The synthetic dataset is intended to reproduce the analysis workflow and approximate aggregate performance, not to support clinical or scientific conclusions about the original participants."
)
#
#
#
#
#
#
#
#
#
#
#
#
#| label: tbl-seeds
#| tbl-cap: "Random seeds used in the analysis"
#| code-summary: "Show seed table"
#| cache: false
data.frame(
  step = c("Illustrative example data", "Synthetic data generation"),
  seed = unname(analysis_seeds)
) |>
  gt() |>
  fmt_number(columns = seed, decimals = 0, use_seps = FALSE) |>
  cols_label(step = "Step", seed = "Seed")
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#
#| label: template-source-code
#| echo: false
#| output: asis
#| cache: false
template_content <- readLines("template_validation_workflow.qmd", warn = FALSE)
cat("````markdown\n", paste(template_content, collapse = "\n"), "\n````\n", sep = "")
```
#
#
#
#
#
#
#| label: session-info
#| code-summary: "Show session information"
#| cache: false
sessionInfo()
```
#
#
#
#
