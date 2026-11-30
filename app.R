# ==============================================================================
# Clinical Prediction Model External Validation Suite
# Shiny Application for Reproducible Evaluation of Binary Clinical Prediction Models
# Follows prediction model validation guidelines (Van Calster et al., 2025)
# ==============================================================================

suppressPackageStartupMessages({
  library(shiny)
  library(bslib)
  library(pROC)
  library(CalibrationCurves)
  library(dcurves)
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(gt)
  library(scales)
  library(rms)
  library(gridExtra)
  library(pmvalsampsize)
  library(gtsummary)
})

# Optional synthpop for synthetic data generation
has_synthpop <- requireNamespace("synthpop", quietly = TRUE)

# Increase file upload size limit to 50MB
options(shiny.maxRequestSize = 50 * 1024^2)

# Plot colors aligned with notebook (notebook_validation.qmd)
DEFAULT_PRIMARY <- "#2A6EBB"   # Primary blue from template
DEFAULT_SECONDARY <- "#F0AB00" # Secondary yellow/ochre from template
EPS_PROB <- 1e-4

# Helper function to find best matching column name
find_col_match <- function(cols, candidates) {
  cols_lower <- tolower(cols)
  for (cand in candidates) {
    idx <- which(cols_lower == cand)
    if (length(idx) > 0) return(cols[idx[1]])
  }
  for (cand in candidates) {
    idx <- which(grepl(paste0("^", cand), cols_lower))
    if (length(idx) > 0) return(cols[idx[1]])
  }
  return(NULL)
}

# Helper to save ggplot objects across requested formats (png, pdf, svg, tiff)
save_plot_custom <- function(file, plot, width, height, format = "png", dpi = 300) {
  format <- tolower(format)
  if (format == "svg") {
    if (requireNamespace("svglite", quietly = TRUE)) {
      ggplot2::ggsave(file, plot = plot, width = width, height = height, device = "svg")
    } else {
      ggplot2::ggsave(file, plot = plot, width = width, height = height, device = grDevices::svg)
    }
  } else if (format == "tiff") {
    ggplot2::ggsave(file, plot = plot, width = width, height = height, dpi = dpi, device = "tiff", compression = "lzw")
  } else if (format == "pdf") {
    ggplot2::ggsave(file, plot = plot, width = width, height = height, device = "pdf")
  } else {
    ggplot2::ggsave(file, plot = plot, width = width, height = height, dpi = dpi, device = "png")
  }
}

# Helper to render a space-saving compact KPI metric pill on top (minimalist)
compact_kpi_card <- function(title, output_id, icon_name = NULL) {
  div(
    class = "flex-fill px-3 py-2 bg-white border rounded text-center shadow-none",
    style = "min-width: 130px; border-color: #E2E8F0 !important;",
    div(
      style = "font-size: 0.68rem; font-weight: 600; text-transform: uppercase; color: #64748B; letter-spacing: 0.5px; white-space: nowrap;",
      if (!is.null(icon_name)) icon(icon_name, class = "me-1 text-muted", style = "font-size: 0.72rem;"),
      title
    ),
    div(
      style = "font-size: 0.95rem; font-weight: 700; color: #0F172A; white-space: nowrap; margin-top: 2px;",
      textOutput(output_id, inline = TRUE)
    )
  )
}

# ==============================================================================
# UI
# ==============================================================================
ui <- page_navbar(
  id = "main_nav",
  theme = bs_theme(
    version = 5,
    bootswatch = "flatly",
    primary = "#1E293B",
    secondary = "#64748B",
    base_font = font_google("Inter"),
    code_font = font_google("Fira Code"),
    heading_font = font_google("Inter")
  ),
  title = tags$span(
    style = "font-size: 1.15rem; font-weight: 700; color: #FFFFFF !important; letter-spacing: -0.3px; white-space: nowrap;",
    "CPM Validation"
  ),
  
  # Sidebar (displayed on all analysis tabs, hidden on Getting Started)
  sidebar = sidebar(
    id = "app_sidebar",
    width = 330,
    open = "always",
    
    div(
      class = "mb-3",
      tags$h6(class = "fw-bold text-dark mb-1", icon("database", class = "text-muted me-1"), " Step 1: Select Data"),
      tags$p(class = "text-muted small mb-2", "Upload a CSV, TSV, or RDS file with outcomes and risks (max. 50 MB), or test with sample data:"),
      fileInput(
        "file_upload",
        label = NULL,
        accept = c(".csv", ".tsv", ".txt", ".rds"),
        buttonLabel = "Browse...",
        placeholder = "Upload CSV / TSV / RDS"
      ),
      tags$div(class = "text-muted small mb-2", style = "font-size: 0.74rem;", icon("circle-info", class = "me-1"), "Maximum allowed file size: 50 MB"),
      actionButton(
        "btn_load_demo",
        "Load Example Dataset",
        icon = icon("table"),
        class = "btn-outline-secondary btn-sm w-100 mb-2 shadow-none"
      ),
      uiOutput("upload_status")
    ),
    
    div(
      class = "mb-3",
      tags$h6(class = "fw-bold text-dark mb-1", icon("sliders", class = "text-muted me-1"), " Step 2: Confirm Columns"),
      selectInput("col_outcome", "Outcome column (0 / 1):", choices = NULL),
      selectInput("col_prob", "Estimated risk column (0 to 1):", choices = NULL),
      uiOutput("col_validation_info")
    ),
    
    div(
      class = "mb-3",
      tags$h6(class = "fw-bold text-dark mb-1", icon("file-export", class = "text-muted me-1"), " Step 3: Plot Export & Style"),
      selectInput(
        "plot_format",
        "Plot file format:",
        choices = c(
          "PNG (.png)" = "png",
          "PDF (.pdf)" = "pdf",
          "SVG (.svg)" = "svg",
          "TIFF (.tiff)" = "tiff"
        ),
        selected = "png"
      ),
      sliderInput(
        "plot_font_size",
        "Plot font size (pt):",
        min = 8,
        max = 24,
        value = 13,
        step = 1
      ),
      helpText("Format and typography for all plots and export bundle.")
    ),
    
    accordion(
      open = FALSE,
      accordion_panel(
        title = "Optional Settings",
        icon = icon("gear"),
        value = "settings_panel",
        
        checkboxInput(
          "cal_scale_99",
          "Scale calibration axes to 99% of data",
          value = TRUE
        ),
        
        textInput(
          "tbl_thresholds",
          "Summary Table Thresholds (%):",
          value = "10"
        ),
        helpText("Decision threshold(s) for the summary table (e.g. 10 or 10, 20, 30)."),
        
        sliderInput(
          "dca_range",
          "DCA Range (%):",
          min = 1,
          max = 99,
          value = c(1, 99),
          step = 1
        ),
        
        selectInput(
          "cal_smoother",
          "Calibration Smoother:",
          choices = c(
            "LOESS" = "loess",
            "Restricted Cubic Splines (RCS)" = "rcs"
          ),
          selected = "loess"
        ),
        
        numericInput("digits", "Decimal places:", value = 3, min = 1, max = 5),
        
        tags$hr(class = "my-2"),
        tags$h6(class = "small fw-bold text-muted", "Plot Colors"),
        textInput("col_primary", "Primary plot color:", value = DEFAULT_PRIMARY),
        textInput("col_secondary", "Secondary plot color:", value = DEFAULT_SECONDARY)
      )
    ),
    
    div(
      class = "mt-3 pt-2 border-top text-muted small",
      tags$p(
        icon("circle-check"),
        " Conforms to prediction model validation guidance (Van Calster et al., 2025)."
      ),
      tags$p(
        icon("gitlab"),
        tags$a(" GitLab Repository", href = "https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow", target = "_blank", class = "text-decoration-none text-muted"),
        " · ",
        tags$a("Zenodo DOI", href = "https://doi.org/10.5281/zenodo.24193026", target = "_blank", class = "text-decoration-none text-muted")
      ),
      tags$p(
        icon("robot"),
        " Code was generated in R and translated using generative AI under supervision to Python. We welcome improvements into the Python and R code."
      )
    )
  ),
  
  # Page Header: CSS/JS to hide sidebar on Getting Started, and conditional KPI topbar
  header = tagList(
    tags$head(
      tags$style(HTML("
        /* Busy animation: top progress bar while the server is working */
        html.shiny-busy::before {
          content: '';
          position: fixed; top: 0; left: 0; height: 3px; width: 40%;
          background: linear-gradient(90deg, transparent, #0d6efd, transparent);
          z-index: 20000;
          animation: busy-bar 1.1s ease-in-out infinite;
        }
        @keyframes busy-bar { from { left: -40%; } to { left: 100%; } }

        /* Spinner on any output that is recalculating */
        .shiny-bound-output.recalculating {
          position: relative;
          opacity: 0.45 !important;
          transition: opacity 0.2s;
        }
        .shiny-bound-output.recalculating::after {
          content: '';
          position: absolute; top: 50%; left: 50%;
          width: 38px; height: 38px; margin: -19px 0 0 -19px;
          border: 4px solid rgba(13, 110, 253, 0.25);
          border-top-color: #0d6efd;
          border-radius: 50%;
          animation: busy-spin 0.8s linear infinite;
          z-index: 10;
        }
        @keyframes busy-spin { to { transform: rotate(360deg); } }

        /* Ensure top navbar and all navigation headers fit strictly in one line */
        .navbar {
          padding-top: 0.35rem !important;
          padding-bottom: 0.35rem !important;
          white-space: nowrap !important;
          overflow-x: auto !important;
        }
        .navbar-brand {
          white-space: nowrap !important;
          margin-right: 0.85rem !important;
          padding: 0 !important;
          flex-shrink: 0 !important;
        }
        .navbar-nav {
          flex-wrap: nowrap !important;
          display: flex !important;
          flex-direction: row !important;
          align-items: center !important;
        }
        .navbar .nav-item {
          white-space: nowrap !important;
          flex-shrink: 0 !important;
        }
        .navbar .nav-link {
          white-space: nowrap !important;
          padding: 0.35rem 0.65rem !important;
          font-size: 0.88rem !important;
        }

        /* Minimalist styling for Getting Started step indicator */
        .landing-step-num {
          width: 28px;
          height: 28px;
          font-size: 0.8rem;
          font-weight: 600;
          border-radius: 50%;
          display: flex;
          align-items: center;
          justify-content: center;
          flex-shrink: 0;
          background-color: #F8FAFC;
          color: #475569;
          border: 1px solid #CBD5E1;
        }

        /* Ensure metric ribbon cards fit in one horizontal row */
        .kpi-ribbon-container {
          display: flex !important;
          flex-wrap: nowrap !important;
          gap: 0.5rem !important;
          overflow-x: auto !important;
          width: 100% !important;
        }
        .compact-kpi {
          flex: 1 1 0px !important;
          min-width: 120px !important;
          white-space: nowrap !important;
        }
        .compact-kpi span,
        .compact-kpi div {
          white-space: nowrap !important;
          overflow: hidden !important;
          text-overflow: ellipsis !important;
        }

        /* Ensure card headers fit in one line */
        .card-header {
          padding: 0.5rem 0.85rem !important;
          white-space: nowrap !important;
        }
        .card-header span,
        .card-header h5,
        .card-header h6 {
          white-space: nowrap !important;
          overflow: hidden !important;
          text-overflow: ellipsis !important;
        }
        .card-header .btn {
          white-space: nowrap !important;
          flex-shrink: 0 !important;
        }

        /* Code block modal styling */
        .code-modal-pre {
          background-color: #0f172a !important;
          color: #f8fafc !important;
          border: 1px solid #334155 !important;
          border-radius: 8px !important;
          padding: 1.1rem !important;
          max-height: 480px !important;
          overflow: auto !important;
          font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, 'Liberation Mono', 'Courier New', monospace !important;
          font-size: 0.84rem !important;
          line-height: 1.55 !important;
          margin-bottom: 0 !important;
          white-space: pre !important;
        }
        .code-modal-pre code {
          color: #e2e8f0 !important;
          background: transparent !important;
          padding: 0 !important;
          font-size: inherit !important;
          font-family: inherit !important;
        }
      ")),
      tags$script(HTML("
        function updatePlotDlLabels(fmt) {
          if (!fmt) return;
          var upperFmt = fmt.toUpperCase();
          $('.plot-dl-btn').each(function() {
            var icon = $(this).find('i');
            $(this).html((icon.length ? icon.prop('outerHTML') + ' ' : '') + upperFmt);
          });
        }

        Shiny.addCustomMessageHandler('update_plot_dl_labels', function(fmt) {
          updatePlotDlLabels(fmt);
        });

        $(document).on('change', '#plot_format', function() {
          updatePlotDlLabels($(this).val());
        });

        Shiny.addCustomMessageHandler('set_metrics_btn_state', function(active) {
          var btn = document.getElementById('btn_toggle_cal_metrics');
          if (btn) {
            if (active) {
              btn.classList.remove('btn-outline-secondary');
              btn.classList.add('btn-primary');
            } else {
              btn.classList.remove('btn-primary');
              btn.classList.add('btn-outline-secondary');
            }
          }
        });

        function copyCodeToClipboard(elementId, btnElement) {
          var codeEl = document.getElementById(elementId);
          if (!codeEl) return;
          var text = codeEl.innerText || codeEl.textContent;
          if (navigator.clipboard && navigator.clipboard.writeText) {
            navigator.clipboard.writeText(text).then(function() {
              if (btnElement) {
                var origHtml = btnElement.innerHTML;
                btnElement.innerHTML = \"<i class='fas fa-check text-success me-1'></i> Copied!\";
                btnElement.classList.add('btn-light');
                setTimeout(function() {
                  btnElement.innerHTML = origHtml;
                  btnElement.classList.remove('btn-light');
                }, 2000);
              }
            }).catch(function(err) {
              fallbackCopyText(text, btnElement);
            });
          } else {
            fallbackCopyText(text, btnElement);
          }
        }

        function fallbackCopyText(text, btnElement) {
          var textArea = document.createElement('textarea');
          textArea.value = text;
          textArea.style.position = 'fixed';
          textArea.style.left = '-999999px';
          textArea.style.top = '-999999px';
          document.body.appendChild(textArea);
          textArea.focus();
          textArea.select();
          try {
            document.execCommand('copy');
            if (btnElement) {
              var origHtml = btnElement.innerHTML;
              btnElement.innerHTML = \"<i class='fas fa-check text-success me-1'></i> Copied!\";
              btnElement.classList.add('btn-light');
              setTimeout(function() {
                btnElement.innerHTML = origHtml;
                btnElement.classList.remove('btn-light');
              }, 2000);
            }
          } catch (e) {
            console.error('Fallback copy failed: ', e);
          }
          document.body.removeChild(textArea);
        }

        Shiny.addCustomMessageHandler('copy_code_direct', function(text) {
          if (navigator.clipboard && navigator.clipboard.writeText) {
            navigator.clipboard.writeText(text).catch(function(err) {
              // Non-blocking catch
            });
          }
        });
      "))
    ),
    conditionalPanel(
      condition = "input.main_nav != 'tab_data' && input.main_nav != 'tab_table' && input.main_nav != 'tab_reproducibility'",
      div(
        class = "kpi-ribbon-container mb-3",
        compact_kpi_card("Sample Size", "kpi_n", "users"),
        compact_kpi_card("Events / Rate", "kpi_events", "heart-pulse"),
        compact_kpi_card("AUROC [95% CI]", "kpi_auroc", "chart-area"),
        compact_kpi_card("CAL INT [95% CI]", "kpi_citl", "bullseye"),
        compact_kpi_card("Cal Slope [95% CI]", "kpi_slope", "ruler-combined"),
        compact_kpi_card("O/E Ratio [95% CI]", "kpi_oe", "scale-balanced")
      )
    )
  ),
  
  # ============================================================================
  # TAB 1: DATA EXPLORATION & COLUMN MAPPING
  # ============================================================================
  nav_panel(
    title = "Data Exploration",
    icon = icon("table"),
    value = "tab_data",
    
    div(
      class = "container-fluid px-0 py-2",
      
      # 1. Dataset Source & Column Mapping Card
      card(
        class = "shadow-none border mb-3",
        card_header(
          class = "d-flex justify-content-between align-items-center",
          tags$span(class = "fw-bold text-dark", icon("database", class = "text-muted me-1"), " Dataset & Column Selection"),
          uiOutput("eda_active_dataset_badge", inline = TRUE)
        ),
        card_body(
          layout_column_wrap(
            width = 1/2,
            # Left: Data source guidance & example cohort
            div(
              tags$label(class = "form-label fw-semibold small mb-1", "Data Source:"),
              tags$p(class = "text-muted small mb-2",
                     "Upload your validation data (CSV, TSV, or RDS, max. 50 MB) or load the example cohort (GUSTO-I) using ", tags$strong("Step 1: Select Data"), " in the sidebar."),
              tags$p(class = "text-muted small mb-2",
                     "The validation cohort should include observed binary outcomes (0/1) and estimated risks (0 to 1)."),
              tags$div(
                class = "alert alert-danger py-1 px-2 mb-0 small",
                style = "border-left: 3px solid #dc3545; font-size: 0.8rem;",
                icon("triangle-exclamation", class = "me-1"),
                tags$strong("Online memory limit: "),
                "Server RAM limits apply when used online. For large datasets, run ",
                tags$code("app.R"), " or ", tags$code("notebook_validation.qmd"), " locally."
              )
            ),
            # Right: Column selection and live validation
            div(
              div(
                class = "row g-2",
                div(
                  class = "col-md-6",
                  selectInput(
                    "tab_col_outcome",
                    "Observed Outcome (0 / 1):",
                    choices = NULL
                  )
                ),
                div(
                  class = "col-md-6",
                  selectInput(
                    "tab_col_prob",
                    "Estimated Risk / Prob (0 to 1):",
                    choices = NULL
                  )
                )
              ),
              uiOutput("eda_validation_badge"),
              actionButton(
                "btn_eda_to_table",
                "Proceed to Performance Evaluation",
                icon = icon("arrow-right"),
                class = "btn btn-dark btn-sm w-100 shadow-none mt-2 fw-semibold"
              )
            )
          )
        )
      ),
      
      # 2. Cohort Summary KPIs
      uiOutput("eda_kpis_ui"),
      # 2b. Sample Size Adequacy & Precision Planning Card (pmvalsampsize)
      card(
        class = "shadow-none border mb-3",
        card_header(
          div(
            class = "d-flex justify-content-between align-items-center",
            tags$span(class = "fw-semibold text-truncate", icon("calculator", class = "text-muted me-1"), " Sample Size Adequacy & Precision Planning (pmvalsampsize)"),
            div(
              class = "d-flex align-items-center gap-2",
              uiOutput("eda_sampsize_badge_ui", inline = TRUE),
              actionButton("btn_code_eda_sampsize", "Code", icon = icon("code"), class = "btn-sm btn-outline-secondary shadow-none")
            )
          )
        ),
        card_body(
          div(
            class = "p-2 bg-light border rounded mb-3",
            div(
              class = "row g-2 align-items-end",
              div(
                class = "col-md-5",
                numericInput(
                  "sampsize_input_prev",
                  "Anticipated Outcome Prevalence:",
                  value = 0.070,
                  min = 0.001,
                  max = 0.999,
                  step = 0.005
                )
              ),
              div(
                class = "col-md-5",
                numericInput(
                  "sampsize_input_cstat",
                  "Anticipated c-statistic (AUROC):",
                  value = 0.82,
                  min = 0.51,
                  max = 0.99,
                  step = 0.01
                )
              ),
              div(
                class = "col-md-2",
                actionButton(
                  "btn_sampsize_reset",
                  "Reset to Data",
                  icon = icon("rotate-left"),
                  class = "btn btn-outline-secondary btn-sm w-100 shadow-none mb-1"
                )
              )
            )
          ),
          uiOutput("eda_sampsize_results_ui")
        )
      ),
      
      # 3. Exploratory Distribution Visualizations
      layout_column_wrap(
        width = 1/2,
        card(
          class = "shadow-none border mb-3",
          card_header(
            div(class = "d-flex justify-content-between align-items-center",
                tags$span(class = "fw-semibold text-truncate", icon("chart-pie", class = "text-muted me-1"), " Observed Outcome Distribution"),
                actionButton("btn_code_eda_outcome", "Code", icon = icon("code"), class = "btn-sm btn-outline-secondary shadow-none")
            )
          ),
          card_body(
            plotOutput("plot_eda_outcome", height = "280px")
          )
        ),
        card(
          class = "shadow-none border mb-3",
          card_header(
            div(class = "d-flex justify-content-between align-items-center",
                tags$span(class = "fw-semibold text-truncate", icon("chart-bar", class = "text-muted me-1"), " Estimated Risk Distribution"),
                actionButton("btn_code_eda_risk", "Code", icon = icon("code"), class = "btn-sm btn-outline-secondary shadow-none")
            )
          ),
          card_body(
            plotOutput("plot_eda_risk", height = "280px")
          )
        )
      ),
      
      # 4. Predictor Distribution Table
      card(
        class = "shadow-none border mb-3",
        card_header(
          div(
            class = "d-flex justify-content-between align-items-center flex-wrap gap-2",
            tags$span(class = "fw-semibold text-truncate", icon("table-list", class = "text-muted me-1"), " Distribution of Clinical Predictors"),
            div(
              class = "d-flex align-items-center gap-2",
              actionButton("btn_code_eda_pred", "Code", icon = icon("code"), class = "btn-sm btn-outline-secondary shadow-none"),
              downloadButton("dl_pred_csv", "Download CSV", class = "btn-sm btn-outline-secondary"),
              downloadButton("dl_pred_html", "Download HTML", class = "btn-sm btn-outline-secondary")
            )
          )
        ),
        card_body(
          uiOutput("eda_predictors_ui")
        )
      ),
      
      # 5. Interactive Dataset Preview Table
      card(
        class = "shadow-none border mb-3",
        card_header(
          class = "d-flex justify-content-between align-items-center",
          tags$span(class = "fw-semibold text-truncate", icon("table-cells", class = "text-muted me-1"), " Interactive Dataset Explorer"),
          tags$span(class = "text-muted small", "First 100 rows preview with interactive search, sorting, and pagination")
        ),
        card_body(
          gt_output("eda_table_gt")
        )
      ),
      
      # 6. Methodological Reference Accordion
      accordion(
        open = FALSE,
        class = "shadow-none mb-3",
        accordion_panel(
          title = "Validation Guidance & Data Requirements (Click to expand)",
          icon = icon("circle-question"),
          value = "eda_guide_panel",
          div(
            class = "small text-muted",
            tags$h6(class = "fw-bold text-dark mb-1", "Required Data Format"),
            tags$p("The application requires two essential columns per participant in an external validation cohort:"),
            tags$ul(
              tags$li(tags$strong("Observed Outcome (0 / 1): "), "A binary indicator where 1 = clinical event occurred and 0 = non-event (control)."),
              tags$li(tags$strong("Estimated Risk (0 to 1): "), "The model-estimated probability strictly between 0.0 and 1.0.")
            ),
            tags$h6(class = "fw-bold text-dark mt-3 mb-1", "Evaluation Framework (Van Calster et al., 2025)"),
            tags$p("A comprehensive evaluation of a binary clinical prediction model assesses:"),
            tags$ol(
              tags$li(tags$strong("Discrimination: "), "Ability to differentiate events from non-events, quantified by the concordance index (AUROC) and classification curves across decision thresholds."),
              tags$li(tags$strong("Calibration: "), "Agreement between estimated probabilities and observed proportions, assessed via Calibration intercept (CAL INT), Calibration slope, O/E ratio, and flexible calibration curves (restricted cubic splines or LOESS) scaled to the 99th percentile."),
              tags$li(tags$strong("Clinical Utility: "), "Decision Curve Analysis (DCA) comparing the net benefit of model-guided interventions against default treat-all and treat-none strategies across clinical thresholds.")
            )
          )
        )
      )
    )
  ),
  
  # ============================================================================
  # TAB 1: Performance Summary Table
  # ============================================================================
  nav_panel(
    title = "Performance Table",
    icon = icon("table-list"),
    value = "tab_table",
    layout_sidebar(
      sidebar = sidebar(
        position = "right",
        width = 280,
        open = "open",
        tags$h6(class = "fw-bold text-dark", "Table Exports"),
        p(class = "text-muted small", "Download the performance results:"),
        downloadButton("dl_perf_csv", "Download CSV", class = "btn-outline-secondary btn-sm w-100 mb-2"),
        downloadButton("dl_perf_html", "Download HTML", class = "btn-outline-secondary btn-sm w-100 mb-3"),
        tags$hr(),
        tags$h6(class = "fw-bold text-dark", "Methodological Notes"),
        tags$div(
          class = "small text-muted",
          tags$p(
            tags$strong("Evaluation Domains:"),
            " Discrimination, calibration, overall performance, clinical utility, and classification per Van Calster et al. (2025)."
          ),
          tags$p(
            tags$strong("Highlighted in Blue:"),
            " Core essential measures recommended for primary reporting in clinical prediction model evaluations."
          ),
          tags$p(
            tags$strong("95% Confidence Intervals:"),
            " Analytical methods (logit-based for AUROC, Poisson log for O/E ratio, Wald for calibration intercept and slope); percentile bootstrap (200 resamples) for moderate calibration, overall performance, clinical utility, and classification."
          )
        )
      ),
      card_body(
        gt_output("perf_table_gt")
      )
    )
  ),
  
  # ============================================================================
  # TAB 2: Estimated Risk Distribution
  # ============================================================================
  nav_panel(
    title = "Risk Distribution",
    icon = icon("chart-simple"),
    value = "tab_risk",
    layout_column_wrap(
      width = 1/2,
      card(
        card_header(
          div(class = "d-flex justify-content-between align-items-center",
              tags$span(class = "fw-semibold text-truncate", "Histograms"),
              div(class = "d-flex align-items-center gap-2",
                  actionButton("btn_code_hist", "Code", icon = icon("code"), class = "btn-sm btn-outline-secondary shadow-none"),
                  downloadButton("dl_plot_hist", "PNG", class = "btn-sm btn-outline-secondary plot-dl-btn")
              )
          )
        ),
        card_body(
          plotOutput("plot_risk_histogram", height = "400px"),
          p(class = "text-muted small mt-2",
            "Proportion histogram on a shared axis: outcome 0 (non-events) bars extend upward; outcome 1 (events) bars extend downward.")
        )
      ),
      card(
        card_header(
          div(class = "d-flex justify-content-between align-items-center",
              tags$span(class = "fw-semibold text-truncate", "Violin Distribution Plot"),
              div(class = "d-flex align-items-center gap-2",
                  actionButton("btn_code_violin", "Code", icon = icon("code"), class = "btn-sm btn-outline-secondary shadow-none"),
                  downloadButton("dl_plot_violin", "PNG", class = "btn-sm btn-outline-secondary plot-dl-btn")
              )
          )
        ),
        card_body(
          plotOutput("plot_risk_violin", height = "400px"),
          p(class = "text-muted small mt-2",
            "Violin distribution of estimated risks stratified by observed outcome.")
        )
      )
    )
  ),
  
  # ============================================================================
  # TAB 3: Discrimination
  # ============================================================================
  nav_panel(
    title = "Classification",
    icon = icon("chart-line"),
    value = "tab_discrimination",
    card(
      card_header(
        div(class = "d-flex justify-content-between align-items-center",
            tags$span(class = "fw-semibold text-truncate", "Sensitivity & Specificity Plot"),
            div(class = "d-flex align-items-center gap-2",
                actionButton("btn_code_class", "Code", icon = icon("code"), class = "btn-sm btn-outline-secondary shadow-none"),
                downloadButton("dl_plot_class", "PNG", class = "btn-sm btn-outline-secondary plot-dl-btn")
            )
        )
      ),
      card_body(
        plotOutput("plot_classification", height = "460px"),
        p(class = "text-muted small mt-2 mb-2",
          "Sensitivity (true positive rate) and specificity (true negative rate) as a function of the risk threshold (Verbakel et al., 2020)."),
        uiOutput("discrimination_narrative")
      )
    )
  ),
  
  # ============================================================================
  # TAB 4: Calibration
  # ============================================================================
  nav_panel(
    title = "Calibration",
    icon = icon("sliders"),
    value = "tab_calibration",
    card(
      card_header(
        div(class = "d-flex justify-content-between align-items-center flex-wrap gap-2",
            tags$span(class = "fw-semibold text-truncate", "Flexible Calibration Curve"),
            div(class = "d-flex align-items-center gap-2",
                actionButton(
                  "btn_toggle_cal_metrics",
                  "Show Metrics",
                  icon = icon("chart-line"),
                  class = "btn-sm btn-outline-secondary shadow-none"
                ),
                actionButton("btn_code_cal", "Code", icon = icon("code"), class = "btn-sm btn-outline-secondary shadow-none"),
                downloadButton("dl_plot_cal", "PNG", class = "btn-sm btn-outline-secondary plot-dl-btn")
            )
        )
      ),
      card_body(
        div(
          style = "position: relative; width: 100%;",
          plotOutput("plot_calibration", height = "520px"),
          uiOutput("cal_metrics_overlay")
        ),
        tags$div(
          class = "alert alert-light border mt-3 small",
          icon("info-circle"),
          " Flexible calibration curve matching the manuscript design (homogeneous with risk distribution and DCA). The solid red line indicates perfect calibration, with a shaded ribbon for the 95% confidence interval. Coordinates are scaled to the 99th percentile of estimated risks (or full 0-1 range). Numerical metrics (CAL INT, slope, c-statistic) can be displayed directly on the plot via the 'Show Metrics' button above."
        )
      )
    )
  ),
  
  # ============================================================================
  # TAB 5: Clinical Utility (DCA)
  # ============================================================================
  nav_panel(
    title = "Decision Curves",
    icon = icon("stethoscope"),
    value = "tab_dca",
    layout_column_wrap(
      width = 1/2,
      card(
        card_header(
          div(class = "d-flex justify-content-between align-items-center",
              tags$span(class = "fw-semibold text-truncate", "Decision Curve Analysis"),
              div(class = "d-flex align-items-center gap-2",
                  actionButton("btn_code_dca", "Code", icon = icon("code"), class = "btn-sm btn-outline-secondary shadow-none"),
                  downloadButton("dl_plot_dca", "PNG", class = "btn-sm btn-outline-secondary plot-dl-btn")
              )
          )
        ),
        card_body(
          plotOutput("plot_dca", height = "420px"),
          p(class = "text-muted small mt-2",
            "Net benefit of using the model to guide decisions compared to treat-all (red) and treat-none (green) strategies across decision thresholds.")
        )
      ),
      card(
        card_header(
          div(class = "d-flex justify-content-between align-items-center",
              tags$span(class = "fw-semibold text-truncate", "Net Benefit Summary"),
              downloadButton("dl_dca_csv", "Download CSV", class = "btn-sm btn-outline-primary"))
        ),
        card_body(
          gt_output("dca_summary_gt")
        )
      )
    )
  ),
  
  # ============================================================================
  # TAB 6: Synthetic Data (Optional)
  # ============================================================================
  nav_panel(
    title = "Synthetic Data",
    icon = icon("shield-halved"),
    value = "tab_synthetic",
    card(
      card_header(tags$span(class = "fw-semibold text-truncate", "Generate Synthetic Dataset")),
      card_body(
        p("When patient-level validation data cannot be shared publicly due to privacy regulations, a synthetic dataset can be generated with ",
          tags$code("synthpop"), " to replicate key performance metrics (AUROC, CAL INT, calibration slope, event rate) without containing real patient records."),
        layout_column_wrap(
          width = 1/3,
          numericInput("syn_replicates", "Candidate replicates:", value = 10, min = 2, max = 50),
          numericInput("syn_seed", "Random seed:", value = 20261016),
          div(class = "d-flex align-items-end",
              actionButton("btn_gen_synthetic", "Generate Synthetic Data", icon = icon("wand-magic-sparkles"), class = "btn-primary w-100"))
        ),
        uiOutput("synthetic_results_ui")
      )
    )
  ),
  
  # ============================================================================
  # TAB 7: Reproducibility Suite
  # ============================================================================
  nav_panel(
    title = "Reproducibility",
    icon = icon("box-archive"),
    value = "tab_reproducibility",
    card(
      fill = FALSE,
      card_header(tags$span(class = "fw-semibold text-truncate", "Export Reproducibility Bundle")),
      card_body(
        fillable = FALSE,
        p("Download a complete ZIP package containing analysis-ready data, performance tables (CSV and HTML), publication-ready high-resolution figures in all formats (PNG, PDF, SVG, TIFF at 300 DPI), the Figure 1 validation panel, synthetic/observed comparison plots, and an R reproduction script."),
        div(
          class = "d-flex gap-2 flex-wrap mb-3",
          tags$span(class = "badge bg-secondary-subtle text-secondary border", icon("file-image"), " PNG (300 DPI)"),
          tags$span(class = "badge bg-secondary-subtle text-secondary border", icon("file-pdf"), " PDF (Vector)"),
          tags$span(class = "badge bg-secondary-subtle text-secondary border", icon("bezier-curve"), " SVG (Vector)"),
          tags$span(class = "badge bg-secondary-subtle text-secondary border", icon("image"), " TIFF (LZW lossless)"),
          tags$span(class = "badge bg-secondary-subtle text-secondary border", icon("table"), " CSV & HTML (Table S1)"),
          tags$span(class = "badge bg-primary-subtle text-primary border", icon("chart-pie"), " Figure 1 Validation Panel"),
          tags$span(class = "badge bg-success-subtle text-success border", icon("shield-halved"), " Synthetic Comparison Plot"),
          tags$span(class = "badge bg-secondary-subtle text-secondary border", icon("code"), " R Script")
        ),
        card(
          fill = FALSE,
          class = "shadow-none border mb-3",
          card_header(
            div(class = "d-flex justify-content-between align-items-center",
                tags$span(class = "fw-semibold text-truncate", "Figure 1: Validation Panel"),
                downloadButton("dl_plot_val_panel", "PNG", class = "btn-sm btn-outline-secondary plot-dl-btn")
            )
          ),
          card_body(
            fillable = FALSE,
            style = "overflow: visible; padding: 0.5rem;",
            plotOutput("plot_val_panel_preview", height = "560px")
          ),
          card_footer(
            class = "bg-light border-top text-muted small py-2 px-3",
            tags$p(
              class = "mb-0",
              "Validation panel integrating (A) flexible calibration curve with 95% CI stacked above the histograms of risk distribution by outcome, (B) decision curve analysis across clinical thresholds, and a summary table of AUROC and net benefit at the 10% threshold."
            )
          )
        ),
        p(class = "text-muted small mb-3",
          "Figures included across all 4 formats: Figure 1 validation panel, synthetic/observed comparison plot, histograms, violin distribution, sensitivity & specificity curves, flexible calibration curve, and decision curves."),
        downloadButton("dl_bundle_zip", "Download validation_reproducible.zip (All Formats & Figures)", class = "btn-success btn-lg mb-0", icon = icon("file-zipper"))
      )
    )
  ),
  nav_spacer(),
  nav_item(
    tags$a(
      icon("gitlab"), " GitLab",
      href = "https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow",
      target = "_blank",
      class = "nav-link text-white fw-semibold"
    )
  ),
  nav_item(
    tags$a(
      icon("bookmark"), " Zenodo DOI",
      href = "https://doi.org/10.5281/zenodo.24193026",
      target = "_blank",
      class = "nav-link text-white fw-semibold"
    )
  )
)

# ==============================================================================
# Server
# ==============================================================================
server <- function(input, output, session) {
  
  # Reactive container for raw imported dataset
  loaded_data <- reactiveVal(NULL)
  data_source_name <- reactiveVal("None")
  
  # Helper to load demo dataset (capped at 2,000 rows to optimize online performance)
  load_demo_data <- function() {
    sample_path <- file.path("process_data", "validation_sample_2000.csv")
    full_path <- file.path("process_data", "intermediate_validation_results.csv")
    
    if (file.exists(sample_path)) {
      df <- read.csv(sample_path, stringsAsFactors = FALSE)
      if (nrow(df) > 2000) {
        set.seed(20261008)
        df <- df[sample(nrow(df), 2000), ]
      }
      loaded_data(df)
      data_source_name("GUSTO-I")
    } else if (file.exists(full_path)) {
      df <- read.csv(full_path, stringsAsFactors = FALSE)
      if (nrow(df) > 2000) {
        set.seed(20261008)
        df <- df[sample(nrow(df), 2000), ]
      }
      loaded_data(df)
      data_source_name("GUSTO-I (subsample)")
    } else {
      set.seed(42)
      n_sim <- 500
      true_lp <- rnorm(n_sim, mean = -1.2, sd = 1.1)
      p_sim <- plogis(true_lp)
      y_sim <- rbinom(n_sim, size = 1, prob = p_sim)
      df <- data.frame(outcome = y_sim, predicted_prob = round(p_sim, 4))
      loaded_data(df)
      data_source_name("Simulated example dataset")
    }
  }
  
  # Load example dataset from sidebar or from first tab
  observeEvent(input$btn_load_demo, { load_demo_data() })
  
  # Initialize with demo dataset on launch
  observe({
    if (is.null(loaded_data())) {
      load_demo_data()
    }
  })
  
  # Helper for file upload processing (loads full uploaded user dataset)
  handle_file_upload <- function(file_info) {
    req(file_info)
    ext <- tolower(tools::file_ext(file_info$name))
    
    df <- tryCatch({
      if (ext == "rds") {
        readRDS(file_info$datapath)
      } else if (ext %in% c("tsv", "txt")) {
        read.delim(file_info$datapath, stringsAsFactors = FALSE)
      } else {
        read.csv(file_info$datapath, stringsAsFactors = FALSE)
      }
    }, error = function(e) {
      showNotification(paste("Error reading file:", e$message), type = "error")
      NULL
    })
    
    if (!is.null(df) && is.data.frame(df) && nrow(df) > 0) {
      loaded_data(df)
      data_source_name(file_info$name)
    }
  }
  
  observeEvent(input$file_upload, { handle_file_upload(input$file_upload) })
  
  # Update column selectors dynamically upon new data
  observe({
    df <- loaded_data()
    req(df)
    cols <- names(df)
    
    # Auto-detect outcome
    outcome_guess <- find_col_match(cols, c("outcome", "y", "event", "target", "observed", "status"))
    if (is.null(outcome_guess)) outcome_guess <- cols[1]
    
    # Auto-detect predicted risk
    prob_guess <- find_col_match(cols, c("predicted_prob", "p", "risk", "prediction", "predicted_risk", "probability", "predicted_probability"))
    if (is.null(prob_guess)) {
      remaining <- setdiff(cols, outcome_guess)
      prob_guess <- if (length(remaining) > 0) remaining[1] else cols[1]
    }
    
    updateSelectInput(session, "col_outcome", choices = cols, selected = outcome_guess)
    updateSelectInput(session, "col_prob", choices = cols, selected = prob_guess)
    updateSelectInput(session, "tab_col_outcome", choices = cols, selected = outcome_guess)
    updateSelectInput(session, "tab_col_prob", choices = cols, selected = prob_guess)
  })
  
  # Synchronize column selectors between first tab and sidebar
  observeEvent(input$tab_col_outcome, {
    if (!is.null(input$tab_col_outcome) && nzchar(input$tab_col_outcome) && 
        !is.null(input$col_outcome) && input$tab_col_outcome != input$col_outcome) {
      updateSelectInput(session, "col_outcome", selected = input$tab_col_outcome)
    }
  }, ignoreInit = TRUE)
  
  observeEvent(input$col_outcome, {
    if (!is.null(input$col_outcome) && nzchar(input$col_outcome) && 
        !is.null(input$tab_col_outcome) && input$col_outcome != input$tab_col_outcome) {
      updateSelectInput(session, "tab_col_outcome", selected = input$col_outcome)
    }
  }, ignoreInit = TRUE)
  
  observeEvent(input$tab_col_prob, {
    if (!is.null(input$tab_col_prob) && nzchar(input$tab_col_prob) && 
        !is.null(input$col_prob) && input$tab_col_prob != input$col_prob) {
      updateSelectInput(session, "col_prob", selected = input$tab_col_prob)
    }
  }, ignoreInit = TRUE)
  
  observeEvent(input$col_prob, {
    if (!is.null(input$col_prob) && nzchar(input$col_prob) && 
        !is.null(input$tab_col_prob) && input$col_prob != input$tab_col_prob) {
      updateSelectInput(session, "tab_col_prob", selected = input$col_prob)
    }
  }, ignoreInit = TRUE)
  
  observeEvent(input$btn_eda_to_table, {
    nav_select("main_nav", "tab_table")
  })
  
  # Calibration metrics display state & synchronization
  # Calibration metrics overlay toggle state (on-plot only, no plot regeneration)
  cal_show_metrics <- reactiveVal(FALSE)
  
  observeEvent(input$btn_toggle_cal_metrics, {
    cal_show_metrics(!cal_show_metrics())
  })
  
  observe({
    show <- cal_show_metrics()
    updateActionButton(
      session,
      "btn_toggle_cal_metrics",
      label = if (show) "Hide Metrics" else "Show Metrics",
      icon = icon(if (show) "eye-slash" else "chart-line")
    )
    session$sendCustomMessage("set_metrics_btn_state", show)
  })
  
  # Upload status UI
  output$upload_status <- renderUI({
    df <- loaded_data()
    if (is.null(df)) {
      tags$div(class = "badge bg-warning text-dark w-100 p-2", "No dataset loaded. Upload a CSV/RDS or load demo data.")
    } else {
      tags$div(
        class = "badge bg-success-subtle text-success border border-success-subtle w-100 p-2 text-start",
        icon("check-circle"), paste0(" Active: ", data_source_name(), " (", format(nrow(df), big.mark = ","), " rows)")
      )
    }
  })
  
  # Sanitized, processed validation data reactive
  clean_data <- reactive({
    df <- loaded_data()
    shiny::validate(
      shiny::need(!is.null(df), "Please upload a dataset or click 'Load Example Dataset'."),
      shiny::need(nzchar(input$col_outcome), "Please select the outcome column."),
      shiny::need(nzchar(input$col_prob), "Please select the estimated risk column."),
      shiny::need(input$col_outcome != input$col_prob, "Outcome and estimated risk must be different columns.")
    )
    
    shiny::validate(
      shiny::need(input$col_outcome %in% names(df), "Outcome column not found in dataset."),
      shiny::need(input$col_prob %in% names(df), "Estimated risk column not found in dataset.")
    )
    
    raw_y <- df[[input$col_outcome]]
    raw_p <- df[[input$col_prob]]
    
    # Filter complete cases
    complete_idx <- !is.na(raw_y) & !is.na(raw_p)
    shiny::validate(
      shiny::need(sum(complete_idx) > 0, "No complete cases found: all rows have missing outcome or predicted risk.")
    )
    raw_y <- raw_y[complete_idx]
    raw_p <- raw_p[complete_idx]
    
    # Validate outcome binary
    unique_y <- sort(unique(raw_y))
    # Outcome must be coded 0/1, as in the manuscript and notebook
    shiny::validate(
      shiny::need(
        all(unique_y %in% c(0, 1)) && length(unique_y) == 2,
        paste0("Outcome must be coded 0/1 with both classes present. Found: ", paste(unique_y, collapse = ", "))
      )
    )
    y <- as.numeric(raw_y)
    
    # Validate and bound probabilities
    p_num <- suppressWarnings(as.numeric(raw_p))
    shiny::validate(
      shiny::need(!any(is.na(p_num)), "Estimated risk column must contain valid numeric probabilities."),
      shiny::need(min(p_num) >= 0 && max(p_num) <= 1, "Estimated risk values must be probabilities between 0 and 1.")
    )
    
    # Bound away from exact 0 and 1
    p_bounded <- pmin(pmax(p_num, EPS_PROB), 1 - EPS_PROB)
    lp <- qlogis(p_bounded)
    
    data.frame(
      outcome = y,
      predicted_prob = p_bounded,
      logit_prediction = lp,
      raw_prob = p_num
    )
  })
  
  # Data validation info badge
  output$col_validation_info <- renderUI({
    cd <- tryCatch(clean_data(), error = function(e) NULL)
    if (is.null(cd)) return(NULL)
    
    n_total <- nrow(loaded_data())
    n_used <- nrow(cd)
    n_excluded <- n_total - n_used
    bounded_count <- sum(cd$raw_prob <= EPS_PROB | cd$raw_prob >= 1 - EPS_PROB)
    
    tags$div(
      class = "mt-2",
      if (n_excluded > 0) {
        tags$div(
          class = "alert alert-danger p-2 mb-2 border-danger",
          style = "border-left: 5px solid #dc3545 !important; background-color: #f8d7da; color: #842029;",
          div(
            class = "d-flex align-items-center mb-1",
            icon("triangle-exclamation", class = "fs-5 text-danger me-2"),
            tags$span(class = "fw-bold text-danger", style = "font-size: 0.95rem;", "Missing Data Warning")
          ),
          div(
            style = "font-size: 0.88rem; font-weight: 600;",
            sprintf("Excluded %s rows with missing values (%.1f%% of cohort).", format(n_excluded, big.mark = ","), 100 * n_excluded / n_total)
          ),
          div(
            class = "text-muted",
            style = "font-size: 0.78rem; margin-top: 2px;",
            sprintf("Observations included in the validation analysis: %s. Consider multiple or simple imputation to avoid complete case analysis: impute the missing data, calculate the estimated probabilities, and run the workflow again.", format(n_used, big.mark = ","))
          )
        )
      },
      if (bounded_count > 0) {
        tags$div(
          class = "small text-muted",
          icon("circle-info"), paste0(" Bounded ", bounded_count, " probabilities at limits [1e-4, 1-1e-4].")
        )
      }
    )
  })

  # ----------------------------------------------------------------------------
  # Data Exploration Tab (Tab 1) Outputs
  # ----------------------------------------------------------------------------
  
  output$eda_active_dataset_badge <- renderUI({
    df <- loaded_data()
    if (is.null(df)) {
      tags$span(class = "badge bg-warning text-dark", "No data loaded")
    } else {
      tags$span(
        class = "badge bg-success-subtle text-success border border-success-subtle",
        icon("check-circle"), paste0(" Active: ", data_source_name(), " (", format(nrow(df), big.mark = ","), " rows × ", ncol(df), " cols)")
      )
    }
  })
  
  output$eda_validation_badge <- renderUI({
    df <- loaded_data()
    if (is.null(df)) {
      return(tags$div(class = "alert alert-warning py-1 px-2 small mb-0 mt-2", icon("triangle-exclamation"), " Upload data or load the example dataset to begin."))
    }
    y_col <- input$tab_col_outcome
    p_col <- input$tab_col_prob
    if (is.null(y_col) || !nzchar(y_col) || is.null(p_col) || !nzchar(p_col)) {
      return(tags$div(class = "alert alert-info py-1 px-2 small mb-0 mt-2", icon("info-circle"), " Select outcome and estimated risk columns above."))
    }
    if (y_col == p_col) {
      return(tags$div(class = "alert alert-danger py-1 px-2 small mb-0 mt-2", icon("circle-xmark"), " Outcome and predicted risk cannot be the same column."))
    }
    
    cd <- tryCatch(clean_data(), error = function(e) e)
    if (inherits(cd, "error") || is.null(cd)) {
      err_msg <- if (inherits(cd, "error")) conditionMessage(cd) else "Invalid column selection."
      return(tags$div(class = "alert alert-danger py-1 px-2 small mb-0 mt-2", icon("circle-xmark"), " ", err_msg))
    }
    
    n_tot <- nrow(df)
    n_used <- nrow(cd)
    n_excl <- n_tot - n_used
    ev_n <- sum(cd$outcome == 1)
    ev_rt <- ev_n / n_used
    
    tagList(
      if (n_excl > 0) {
        tags$div(
          class = "alert alert-danger p-3 mb-2 mt-2 border-danger shadow-sm",
          style = "border-left: 6px solid #dc3545 !important; background-color: #f8d7da; color: #842029;",
          div(
            class = "d-flex align-items-center mb-1",
            icon("triangle-exclamation", class = "fs-4 text-danger me-2"),
            tags$span(
              class = "fw-bold text-danger",
              style = "font-size: 1.05rem;",
              sprintf("Missing Data Warning: %s rows excluded (%.1f%% of cohort)", format(n_excl, big.mark = ","), 100 * n_excl / n_tot)
            )
          ),
          tags$div(
            style = "font-size: 0.92rem; line-height: 1.45;",
            sprintf(
              "Missing values were detected in the outcome or estimated risk column. These %s rows were excluded; the validation analysis includes %s observations (%s events, %.1f%%). Consider multiple or simple imputation to avoid complete case analysis: impute the missing data, calculate the estimated probabilities, and run the workflow again (TRIPOD+AI Item 11).",
              format(n_excl, big.mark = ","), format(n_used, big.mark = ","), format(ev_n, big.mark = ","), ev_rt * 100
            )
          )
        )
      },
      tags$div(
        class = if (n_excl > 0) "alert alert-light border py-1 px-2 small mb-0" else "alert alert-success py-1 px-2 small mb-0 mt-2",
        icon(if (n_excl > 0) "circle-info" else "circle-check", class = "me-1 text-success"),
        tags$strong("Columns validated: "),
        sprintf("%s complete cases (%s events, %.1f%%). ", format(n_used, big.mark = ","), format(ev_n, big.mark = ","), ev_rt * 100),
        if (n_excl == 0) "No missing values."
      )
    )
  })
  
  output$eda_kpis_ui <- renderUI({
    cd <- tryCatch(clean_data(), error = function(e) NULL)
    if (is.null(cd)) return(NULL)
    div(
      class = "kpi-ribbon-container mb-3",
      compact_kpi_card("Sample Size (N)", "eda_kpi_n", "users"),
      compact_kpi_card("Events / Rate", "eda_kpi_events", "heart-pulse"),
      compact_kpi_card("Non-Events", "eda_kpi_nonevents", "user-check"),
      compact_kpi_card("Median Risk [IQR]", "eda_kpi_median", "chart-column"),
      compact_kpi_card("99th Pct Risk", "eda_kpi_q99", "arrow-up-right-dots")
    )
  })
  
  output$eda_kpi_n <- renderText({
    cd <- tryCatch(clean_data(), error = function(e) NULL)
    if (is.null(cd)) "--" else format(nrow(cd), big.mark = ",")
  })
  
  output$eda_kpi_events <- renderText({
    cd <- tryCatch(clean_data(), error = function(e) NULL)
    if (is.null(cd)) "--" else {
      ev <- sum(cd$outcome == 1)
      paste0(format(ev, big.mark = ","), " (", sprintf("%.1f%%", (ev / nrow(cd)) * 100), ")")
    }
  })
  
  output$eda_kpi_nonevents <- renderText({
    cd <- tryCatch(clean_data(), error = function(e) NULL)
    if (is.null(cd)) "--" else {
      nev <- sum(cd$outcome == 0)
      paste0(format(nev, big.mark = ","), " (", sprintf("%.1f%%", (nev / nrow(cd)) * 100), ")")
    }
  })
  
  output$eda_kpi_median <- renderText({
    cd <- tryCatch(clean_data(), error = function(e) NULL)
    if (is.null(cd)) "--" else {
      d <- if (!is.null(input$digits)) input$digits else 3
      q <- stats::quantile(cd$predicted_prob, c(0.25, 0.5, 0.75), na.rm = TRUE)
      paste0(round(q[2], d), " [", round(q[1], d), "-", round(q[3], d), "]")
    }
  })
  
  output$eda_kpi_q99 <- renderText({
    cd <- tryCatch(clean_data(), error = function(e) NULL)
    if (is.null(cd)) "--" else {
      d <- if (!is.null(input$digits)) input$digits else 3
      round(stats::quantile(cd$predicted_prob, 0.99, na.rm = TRUE), d)
    }
  })

  # Observer to initialize or reset custom sample size inputs when dataset loads
  observeEvent(clean_data(), {
    cd <- tryCatch(clean_data(), error = function(e) NULL)
    req(!is.null(cd), nrow(cd) > 10)
    obs_prev <- mean(cd$outcome)
    
    r <- rank(cd$predicted_prob)
    n1 <- sum(cd$outcome == 1)
    n0 <- sum(cd$outcome == 0)
    obs_cstat <- if (n1 > 0 && n0 > 0) {
      (sum(r[cd$outcome == 1]) - n1 * (n1 + 1) / 2) / (as.numeric(n1) * n0)
    } else 0.80
    obs_cstat <- max(0.51, min(0.99, round(obs_cstat, 2)))
    
    updateNumericInput(session, "sampsize_input_prev", value = round(obs_prev, 3))
    updateNumericInput(session, "sampsize_input_cstat", value = obs_cstat)
  })
  
  observeEvent(input$btn_sampsize_reset, {
    cd <- tryCatch(clean_data(), error = function(e) NULL)
    req(!is.null(cd), nrow(cd) > 10)
    obs_prev <- mean(cd$outcome)
    
    r <- rank(cd$predicted_prob)
    n1 <- sum(cd$outcome == 1)
    n0 <- sum(cd$outcome == 0)
    obs_cstat <- if (n1 > 0 && n0 > 0) {
      (sum(r[cd$outcome == 1]) - n1 * (n1 + 1) / 2) / (as.numeric(n1) * n0)
    } else 0.80
    obs_cstat <- max(0.51, min(0.99, round(obs_cstat, 2)))
    
    updateNumericInput(session, "sampsize_input_prev", value = round(obs_prev, 3))
    updateNumericInput(session, "sampsize_input_cstat", value = obs_cstat)
  })
  
  # Reactive sample size calculation via pmvalsampsize (Riley et al., 2021)
  eda_sampsize_calc <- reactive({
    cd <- tryCatch(clean_data(), error = function(e) NULL)
    if (is.null(cd) || nrow(cd) < 10) return(NULL)
    
    prev <- if (!is.null(input$sampsize_input_prev) && !is.na(input$sampsize_input_prev)) {
      max(0.001, min(0.999, as.numeric(input$sampsize_input_prev)))
    } else {
      mean(cd$outcome)
    }
    
    cstat <- if (!is.null(input$sampsize_input_cstat) && !is.na(input$sampsize_input_cstat)) {
      max(0.51, min(0.99, as.numeric(input$sampsize_input_cstat)))
    } else {
      0.80
    }
    
    # Calibrate LP parameters to user-specified anticipated prevalence and c-statistic
    # (Archer et al., 2020; Riley et al., 2021)
    mu_lp <- stats::qlogis(prev)
    sd_lp <- max(0.1, sqrt(2) * stats::qnorm(cstat))
    
    tryCatch({
      set.seed(20261016)
      pmvalsampsize::pmvalsampsize(
        type = "b",
        prevalence = prev,
        cstatistic = cstat,
        lpnormal = c(mu_lp, sd_lp),
        simobs = 10000,
        graph = FALSE,
        trace = FALSE
      )
    }, error = function(e) {
      warning("pmvalsampsize calculation failed: ", conditionMessage(e))
      NULL
    })
  })
  
  output$eda_sampsize_badge_ui <- renderUI({
    cd <- tryCatch(clean_data(), error = function(e) NULL)
    ss <- eda_sampsize_calc()
    if (is.null(cd) || is.null(ss)) return(NULL)
    n_curr <- nrow(cd)
    n_req <- as.integer(ceiling(ss$sample_size))
    if (n_curr >= n_req) {
      tags$span(
        class = "badge bg-success-subtle text-success border border-success-subtle px-2 py-1",
        icon("circle-check", class = "me-1"),
        "Adequate: Target Precision Met"
      )
    } else {
      tags$span(
        class = "badge bg-warning-subtle text-warning border border-warning-subtle px-2 py-1",
        icon("triangle-exclamation", class = "me-1"),
        "Caution: Below Target Precision"
      )
    }
  })
  
  output$eda_sampsize_results_ui <- renderUI({
    cd <- tryCatch(clean_data(), error = function(e) NULL)
    if (is.null(cd)) return(NULL)
    ss <- eda_sampsize_calc()
    if (is.null(ss)) {
      return(div(
        class = "alert alert-secondary py-2 px-3 small mb-0",
        icon("info-circle", class = "me-1"),
        "Please enter valid prevalence (0 < p < 1) and c-statistic (0.50 < c < 1.00) values to calculate minimum sample size."
      ))
    }
    
    n_curr <- as.integer(nrow(cd))
    e_curr <- as.integer(sum(cd$outcome == 1))
    n_req <- as.integer(ceiling(ss$sample_size))
    e_req <- as.integer(ceiling(ss$events))
    is_adequate <- (n_curr >= n_req)
    
    prev <- ss$prevalence
    cstat <- ss$cstatistic
    
    alert_ui <- if (is_adequate) {
      div(
        class = "alert alert-success py-2 px-3 small mb-3 border-success-subtle",
        tags$strong(icon("circle-check", class = "me-1"), "Adequate Validation Sample Size: "),
        sprintf(
          "Available cohort of %s participants (%s events) exceeds the formal minimum sample size of %s participants (%s anticipated events) calculated using pmvalsampsize (Riley et al., 2021) at anticipated prevalence %.1f%% and c-statistic %.2f to achieve target 95%% CI widths: O/E ratio (<= 0.20), calibration slope (<= 0.20), and c-statistic (<= 0.10).",
          format(n_curr, big.mark = ","),
          format(e_curr, big.mark = ","),
          format(n_req, big.mark = ","),
          format(e_req, big.mark = ","),
          prev * 100,
          cstat
        )
      )
    } else {
      div(
        class = "alert alert-warning py-2 px-3 small mb-3 border-warning-subtle",
        tags$strong(icon("triangle-exclamation", class = "me-1"), "Sample Size Caution: "),
        sprintf(
          "Available cohort has %s participants (%s events), which is below the recommended minimum of %s participants (%s anticipated events) calculated using pmvalsampsize (Riley et al., 2021) at anticipated prevalence %.1f%% and c-statistic %.2f. Performance measures (especially calibration slope) may have wider confidence intervals than desirable.",
          format(n_curr, big.mark = ","),
          format(e_curr, big.mark = ","),
          format(n_req, big.mark = ","),
          format(e_req, big.mark = ","),
          prev * 100,
          cstat
        )
      )
    }
    
    rt <- as.data.frame(ss$results_table)
    c1_n <- as.integer(ceiling(rt["Criteria 1 - O/E", "Samp_size"]))
    c1_e <- as.integer(ceiling(c1_n * prev))
    c2_n <- as.integer(ceiling(rt["Criteria 2 - C-slope", "Samp_size"]))
    c2_e <- as.integer(ceiling(c2_n * prev))
    c3_n <- as.integer(ceiling(rt["Criteria 3 - C statistic", "Samp_size"]))
    c3_e <- as.integer(ceiling(c3_n * prev))
    
    c1_met <- (n_curr >= c1_n)
    c2_met <- (n_curr >= c2_n)
    c3_met <- (n_curr >= c3_n)
    
    table_ui <- tags$div(
      class = "table-responsive mb-2",
      tags$table(
        class = "table table-sm table-bordered align-middle mb-0 small",
        tags$thead(
          class = "table-light",
          tags$tr(
            tags$th("Evaluation Criterion (Riley et al., 2021)"),
            tags$th(class = "text-center", "Target Performance"),
            tags$th(class = "text-center", "Target 95% CI Width"),
            tags$th(class = "text-center", "Required Events"),
            tags$th(class = "text-center", "Required Sample Size (N)"),
            tags$th(class = "text-center", "Cohort Status")
          )
        ),
        tags$tbody(
          tags$tr(
            tags$td(tags$strong("Criterion 1:"), " Observed-to-Expected (O/E) Ratio"),
            tags$td(class = "text-center", "O/E = 1.00"),
            tags$td(class = "text-center", "0.20"),
            tags$td(class = "text-center", format(c1_e, big.mark = ",")),
            tags$td(class = "text-center", format(c1_n, big.mark = ",")),
            tags$td(class = "text-center", if (c1_met) tags$span(class = "text-success fw-bold", "✓ Met") else tags$span(class = "text-danger fw-bold", "✗ Shortfall"))
          ),
          tags$tr(
            tags$td(tags$strong("Criterion 2:"), " Calibration Slope"),
            tags$td(class = "text-center", "Slope = 1.00"),
            tags$td(class = "text-center", "0.20"),
            tags$td(class = "text-center", format(c2_e, big.mark = ",")),
            tags$td(class = "text-center", format(c2_n, big.mark = ",")),
            tags$td(class = "text-center", if (c2_met) tags$span(class = "text-success fw-bold", "✓ Met") else tags$span(class = "text-danger fw-bold", "✗ Shortfall"))
          ),
          tags$tr(
            tags$td(tags$strong("Criterion 3:"), " Concordance Index / AUROC"),
            tags$td(class = "text-center", sprintf("c = %.2f", cstat)),
            tags$td(class = "text-center", "0.10"),
            tags$td(class = "text-center", format(c3_e, big.mark = ",")),
            tags$td(class = "text-center", format(c3_n, big.mark = ",")),
            tags$td(class = "text-center", if (c3_met) tags$span(class = "text-success fw-bold", "✓ Met") else tags$span(class = "text-danger fw-bold", "✗ Shortfall"))
          ),
          tags$tr(
            class = "table-secondary fw-bold",
            tags$td("Overall Benchmark (Max across criteria)"),
            tags$td(class = "text-center", "—"),
            tags$td(class = "text-center", "All targets met"),
            tags$td(class = "text-center", format(e_req, big.mark = ",")),
            tags$td(class = "text-center", format(n_req, big.mark = ",")),
            tags$td(class = "text-center", if (is_adequate) tags$span(class = "text-success", sprintf("✓ Exceeded (%s available)", format(n_curr, big.mark = ","))) else tags$span(class = "text-warning", sprintf("Caution (%s available)", format(n_curr, big.mark = ","))))
          )
        )
      )
    )
    
    tagList(
      alert_ui,
      table_ui,
      tags$p(
        class = "text-muted small mb-0 mt-2",
        tags$em("* Calculated via pmvalsampsize (Riley et al., 2021; Archer et al., 2020). Sample sizes and required events are rounded up to the nearest integer. Modify the anticipated prevalence and c-statistic above to test custom sample size planning scenarios.")
      )
    )
  })
  
  output$plot_eda_outcome <- renderPlot({
    cd <- tryCatch(clean_data(), error = function(e) NULL)
    req(cd)
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    sec <- if (!is.null(input$col_secondary)) input$col_secondary else DEFAULT_SECONDARY
    fs <- current_font_size()
    
    df_out <- data.frame(outcome = factor(cd$outcome, levels = c(0, 1), labels = c("No event (0)", "Event (1)"))) |>
      count(outcome) |>
      mutate(pct = n / sum(n))
    
    ggplot(df_out, aes(x = outcome, y = n, fill = outcome)) +
      geom_col(width = 0.45, alpha = 0.85, show.legend = FALSE) +
      geom_text(aes(label = sprintf("%s\n(%.1f%%)", format(n, big.mark = ","), pct * 100)),
                vjust = -0.3, size = round(fs * 0.28, 1), fontface = "bold") +
      scale_fill_manual(values = c(pri, sec)) +
      scale_y_continuous(labels = scales::label_comma(), expand = expansion(mult = c(0, 0.2))) +
      labs(x = NULL, y = "Participant count") +
      theme_classic(base_size = fs)
  })
  
  output$plot_eda_risk <- renderPlot({
    cd <- tryCatch(clean_data(), error = function(e) NULL)
    req(cd)
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    fs <- current_font_size()
    scale_99 <- if (!is.null(input$cal_scale_99)) isTRUE(input$cal_scale_99) else TRUE
    
    p_vec <- cd$predicted_prob
    p_q99 <- as.numeric(stats::quantile(p_vec, 0.99, na.rm = TRUE))
    p_mean <- mean(p_vec, na.rm = TRUE)
    max_x_eda <- if (scale_99) min(1, max(0.05, ceiling(p_q99 * 100) / 100)) else 1
    
    ggplot(data.frame(prob = p_vec), aes(x = prob)) +
      geom_histogram(bins = 35, fill = pri, alpha = 0.65, colour = "white") +
      geom_vline(xintercept = p_mean, linetype = "dotted", color = "#1E293B", linewidth = 1.0) +
      geom_vline(xintercept = p_q99, linetype = "dashed", color = "#DC2626", linewidth = 1.0) +
      annotate("text", x = p_mean, y = Inf, label = paste0(" Mean: ", round(p_mean, 3)),
               vjust = 2.2, hjust = -0.05, color = "#1E293B", fontface = "bold", size = round(fs * 0.26, 1)) +
      annotate("text", x = p_q99, y = Inf, label = paste0(" 99th pct: ", round(p_q99, 3)),
               vjust = 3.8, hjust = if (scale_99) 1.05 else -0.05, color = "#DC2626", fontface = "bold", size = round(fs * 0.26, 1)) +
      coord_cartesian(xlim = c(0, max_x_eda)) +
      scale_x_continuous(labels = scales::label_percent()) +
      scale_y_continuous(labels = scales::label_comma(), expand = expansion(mult = c(0, 0.15))) +
      labs(x = "Estimated risk", y = "Count") +
      theme_classic(base_size = fs)
  })
  
  output$eda_table_gt <- render_gt({
    df <- loaded_data()
    req(df)
    
    preview_df <- head(df, 100)
    
    gt(preview_df) |>
      opt_interactive(
        use_pagination = TRUE,
        page_size_default = 10,
        use_search = TRUE,
        use_sorting = TRUE
      ) |>
      tab_options(
        table.font.size = px(13)
      )
  })
  
  # Predictor distribution table reactive
  pred_table_obj <- reactive({
    df <- loaded_data()
    req(df)
    
    y_col <- input$col_outcome
    p_col <- input$col_prob
    if (is.null(y_col) || is.null(p_col) || !nzchar(y_col) || !nzchar(p_col) || y_col == p_col) {
      return(NULL)
    }
    
    pred_cols <- setdiff(names(df), c(y_col, p_col))
    if (length(pred_cols) == 0) {
      return(NULL)
    }
    
    sub_df <- df[, c(y_col, pred_cols), drop = FALSE]
    
    # Binary outcome formatting
    is_binary <- all(na.omit(sub_df[[y_col]]) %in% c(0, 1))
    if (is_binary) {
      is_gusto <- identical(data_source_name(), "GUSTO-I") || 
                  all(c("killip", "htn") %in% tolower(names(df)))
      if (is_gusto) {
        sub_df[[y_col]] <- factor(sub_df[[y_col]], levels = c(0, 1), labels = c("Survived (30 days)", "Died (30 days)"))
      } else {
        sub_df[[y_col]] <- factor(sub_df[[y_col]], levels = c(0, 1), labels = c("Non-event (0)", "Event (1)"))
      }
    } else {
      sub_df[[y_col]] <- as.factor(sub_df[[y_col]])
    }
    
    # Clinical variable label dictionary matching manuscript Table 1
    clinical_labels <- list(
      age = "Age (years)",
      sex = "Sex",
      htn = "Hypertension",
      killip = "Killip class",
      hyp = "Hypotension",
      hrt = "Tachycardia (heart rate > 100 bpm)",
      pmi = "Previous myocardial infarction",
      ste = "Number of leads with ST elevation"
    )
    
    label_list <- list()
    for (col in pred_cols) {
      col_lower <- tolower(col)
      if (col_lower %in% names(clinical_labels)) {
        label_list[[col]] <- clinical_labels[[col_lower]]
      }
    }
    
    tbl <- tryCatch({
      tbl_res <- gtsummary::tbl_summary(
        sub_df,
        by = dplyr::all_of(y_col),
        label = if (length(label_list) > 0) label_list else NULL,
        statistic = list(
          gtsummary::all_continuous() ~ "{median} ({p25}, {p75}) [{min}, {max}]",
          gtsummary::all_categorical() ~ "{n} ({p}%)"
        ),
        missing = "no"
      ) |>
        gtsummary::add_overall(last = FALSE) |>
        gtsummary::bold_labels()
      tbl_res
    }, error = function(e) {
      tryCatch({
        gtsummary::tbl_summary(
          sub_df[, pred_cols, drop = FALSE],
          label = if (length(label_list) > 0) label_list else NULL,
          statistic = list(
            gtsummary::all_continuous() ~ "{median} ({p25}, {p75}) [{min}, {max}]",
            gtsummary::all_categorical() ~ "{n} ({p}%)"
          ),
          missing = "no"
        ) |>
          gtsummary::bold_labels()
      }, error = function(e2) NULL)
    })
    
    tbl
  })
  
  output$eda_predictors_ui <- renderUI({
    df <- loaded_data()
    if (is.null(df)) {
      return(tags$div(class = "alert alert-warning py-2 px-3 small mb-0", icon("triangle-exclamation"), " Upload data or load the example dataset to display predictor distributions."))
    }
    
    tbl <- pred_table_obj()
    if (is.null(tbl)) {
      div(
        class = "alert alert-light border py-3 px-3 mb-0",
        div(
          class = "d-flex align-items-center mb-1",
          icon("circle-info", class = "text-primary me-2 fs-5"),
          tags$span(class = "fw-semibold", "No Predictor Columns Detected in Current Dataset")
        ),
        p(
          class = "text-muted small mb-0",
          "The active dataset contains only the outcome and estimated risk columns. To display and download a predictor distribution table (as in Table 1 of the manuscript), include predictor variables (such as age, sex, laboratory values, or clinical findings) in your uploaded file alongside the outcome and estimated probability."
        )
      )
    } else {
      gt_output("eda_predictors_gt")
    }
  })
  
  output$eda_predictors_gt <- render_gt({
    tbl <- pred_table_obj()
    req(tbl)
    gtsummary::as_gt(tbl) |>
      tab_options(
        table.font.size = px(13)
      )
  })
  
  output$dl_pred_csv <- downloadHandler(
    filename = function() "predictor_summary.csv",
    content = function(file) {
      tbl <- pred_table_obj()
      req(tbl)
      write.csv(gtsummary::as_tibble(tbl, col_labels = TRUE), file, row.names = FALSE)
    }
  )
  
  output$dl_pred_html <- downloadHandler(
    filename = function() "predictor_summary.html",
    content = function(file) {
      tbl <- pred_table_obj()
      req(tbl)
      gt::gtsave(gtsummary::as_gt(tbl), file)
    }
  )
  
  # Core performance calculations reactive
  results <- reactive({
    data <- clean_data()
    y <- data$outcome
    p <- data$predicted_prob
    lp <- data$logit_prediction
    
    # Sample size and counts
    n <- length(y)
    events <- sum(y == 1)
    non_events <- sum(y == 0)
    event_rate <- events / n
    
    # 1. Discrimination (AUROC + logit-based CI)
    roc_obj <- pROC::roc(y, p, quiet = TRUE)
    auroc <- as.numeric(pROC::auc(roc_obj))
    # Logit-based 95% CI (SE transformed to logit scale via delta method)
    auroc_se_logit <- sqrt(pROC::var(roc_obj)) / (auroc * (1 - auroc))
    auroc_ci_logit <- plogis(qlogis(auroc) + c(-1.96, 1.96) * auroc_se_logit)
    auroc_ci <- c(auroc_ci_logit[1], auroc, auroc_ci_logit[2])
    
    # 2. Calibration
    # Calibration intercept
    citl_model <- glm(y ~ 1, offset = lp, family = binomial())
    citl_est <- unname(coef(citl_model)[1])
    citl_ci <- unname(confint.default(citl_model)[1, ])
    
    # Slope
    cal_model <- glm(y ~ lp, family = binomial())
    slope_est <- unname(coef(cal_model)[2])
    slope_ci <- unname(confint.default(cal_model)[2, ])
    
    # O/E Ratio
    expected_events <- sum(p)
    oe_ratio <- events / expected_events
    se_ln_oe <- 1 / sqrt(events)
    oe_ci <- exp(log(oe_ratio) + c(-1.96, 1.96) * se_ln_oe)
    
    # 3. Decision Curve Analysis
    dca_range <- if (!is.null(input$dca_range) && length(input$dca_range) >= 2) input$dca_range / 100 else c(0.01, 0.99)
    threshold_seq <- seq(dca_range[1], dca_range[2], by = 0.01)
    
    dca_results <- dcurves::dca(
      outcome ~ predicted_prob,
      data = data,
      thresholds = threshold_seq,
      label = list(predicted_prob = "Model")
    )
    
    list(
      n = n,
      events = events,
      non_events = non_events,
      event_rate = event_rate,
      roc_obj = roc_obj,
      auroc = auroc,
      auroc_ci = auroc_ci,
      citl_est = citl_est,
      citl_ci = citl_ci,
      slope_est = slope_est,
      slope_ci = slope_ci,
      oe_ratio = oe_ratio,
      oe_ci = oe_ci,
      dca_results = dca_results,
      threshold_seq = threshold_seq
    )
  })
  
  # KPI Value Box Outputs
  output$kpi_n <- renderText({
    res <- results()
    format(res$n, big.mark = ",")
  })
  
  output$kpi_events <- renderText({
    res <- results()
    paste0(res$events, " (", sprintf("%.1f%%", res$event_rate * 100), ")")
  })
  
  output$kpi_auroc <- renderText({
    res <- results()
    d <- if (!is.null(input$digits)) input$digits else 3
    paste0(round(res$auroc, d), " [", round(res$auroc_ci[1], d), ", ", round(res$auroc_ci[3], d), "]")
  })
  
  output$kpi_citl <- renderText({
    res <- results()
    d <- if (!is.null(input$digits)) input$digits else 3
    paste0(round(res$citl_est, d), " [", round(res$citl_ci[1], d), ", ", round(res$citl_ci[2], d), "]")
  })
  
  output$kpi_slope <- renderText({
    res <- results()
    d <- if (!is.null(input$digits)) input$digits else 3
    paste0(round(res$slope_est, d), " [", round(res$slope_ci[1], d), ", ", round(res$slope_ci[2], d), "]")
  })
  
  output$kpi_oe <- renderText({
    res <- results()
    d <- if (!is.null(input$digits)) input$digits else 3
    paste0(round(res$oe_ratio, d), " [", round(res$oe_ci[1], d), ", ", round(res$oe_ci[2], d), "]")
  })
  
  # Reactive dataframe of performance results (Van Calster et al., 2025 Table 3)
  perf_df <- reactive({
    data <- clean_data()
    req(data)
    res <- results()
    
    y_vec <- data$outcome
    p_vec <- data$predicted_prob
    lp_vec <- data$logit_prediction
    n_val <- length(y_vec)
    prev_val <- mean(y_vec)
    d <- if (!is.null(input$digits)) input$digits else 3
    
    # Primary evaluation threshold
    req_thresholds <- suppressWarnings({
      tbl_thresh_input <- if (!is.null(input$tbl_thresholds)) input$tbl_thresholds else "10, 20, 30"
      raw <- unlist(strsplit(tbl_thresh_input, "[,;\\s]+"))
      raw <- raw[nzchar(raw)]
      as.numeric(raw) / 100
    })
    req_thresholds <- req_thresholds[!is.na(req_thresholds) & req_thresholds > 0 & req_thresholds < 1]
    t_eval <- if (length(req_thresholds) > 0) req_thresholds[1] else 0.10
    t_pct_str <- sprintf("%.0f%%", t_eval * 100)
    
    # 1. Discrimination (AUROC + logit-based CI)
    auroc <- res$auroc
    auroc_ci <- res$auroc_ci
    
    # 2. Calibration (O/E, Intercept, Slope)
    oe_ratio <- res$oe_ratio
    oe_ci <- res$oe_ci
    citl_est <- res$citl_est
    citl_ci <- res$citl_ci
    slope_est <- res$slope_est
    slope_ci <- res$slope_ci
    
    # Moderate calibration point estimates
    rcs_mat <- cbind(1, rms::rcs(lp_vec, 5))
    cal_fit <- glm.fit(rcs_mat, y_vec, family = binomial())
    p_cal_rcs <- plogis(rcs_mat %*% cal_fit$coefficients)
    diff_cal <- abs(p_vec - p_cal_rcs)
    ici_est <- mean(diff_cal)
    emax_est <- max(diff_cal)
    e90_est <- as.numeric(quantile(diff_cal, 0.90))
    eci_est <- mean((p_vec - p_cal_rcs)^2) / mean((p_vec - prev_val)^2)
    
    decile_bins <- cut(p_vec, breaks = quantile(p_vec, probs = seq(0, 1, 0.1)), include.lowest = TRUE)
    ece_est <- sum(tapply(seq_len(n_val), decile_bins, function(idx) {
      length(idx) / n_val * abs(mean(p_vec[idx]) - mean(y_vec[idx]))
    }))
    
    # 3. Overall performance point estimates
    ll_model_est <- sum(y_vec * log(p_vec) + (1 - y_vec) * log(1 - p_vec))
    ll_null_est <- sum(y_vec * log(prev_val) + (1 - y_vec) * log(1 - prev_val))
    log_loss_est <- -ll_model_est / n_val
    brier_est <- mean((p_vec - y_vec)^2)
    brier_null_est <- prev_val * (1 - prev_val)
    brier_scaled_est <- 1 - (brier_est / brier_null_est)
    r2_mcfadden_est <- 1 - (ll_model_est / ll_null_est)
    r2_coxsnell_est <- 1 - exp((2 / n_val) * (ll_null_est - ll_model_est))
    max_coxsnell <- 1 - exp((2 / n_val) * ll_null_est)
    r2_nagelkerke_est <- r2_coxsnell_est / max_coxsnell
    
    # 4. Clinical utility & classification (at t_eval)
    c_fn <- 1 - t_eval
    c_fp <- t_eval
    tp_t <- sum(p_vec >= t_eval & y_vec == 1)
    fp_t <- sum(p_vec >= t_eval & y_vec == 0)
    fn_t <- sum(p_vec < t_eval & y_vec == 1)
    tn_t <- sum(p_vec < t_eval & y_vec == 0)
    
    nb_t <- (tp_t / n_val) - (fp_t / n_val) * (t_eval / (1 - t_eval))
    snb_t <- if (prev_val > 0) nb_t / prev_val else NA_real_
    ec_t <- (fn_t / n_val) * c_fn + (fp_t / n_val) * c_fp
    
    sens_t <- if ((tp_t + fn_t) > 0) tp_t / (tp_t + fn_t) else NA_real_
    spec_t <- if ((tn_t + fp_t) > 0) tn_t / (tn_t + fp_t) else NA_real_
    ppv_t <- if ((tp_t + fp_t) > 0) tp_t / (tp_t + fp_t) else NA_real_
    npv_t <- if ((tn_t + fn_t) > 0) tn_t / (tn_t + fn_t) else NA_real_
    
    # 5. Bootstrap Confidence Intervals (200 resamples)
    B_reps <- 200
    set.seed(20261029)
    boot_mat <- matrix(NA_real_, nrow = B_reps, ncol = 19)
    colnames(boot_mat) <- c(
      "ici", "emax", "e90", "eci", "ece",
      "brier", "bss", "ll", "logloss", "mfr2", "csr2", "nr2",
      "nb", "snb", "ec",
      "sens", "spec", "ppv", "npv"
    )
    nb_all_vec <- numeric(B_reps)
    opt_nb_vec <- numeric(B_reps)
    
    for (b in seq_len(B_reps)) {
      b_idx <- sample.int(n_val, replace = TRUE)
      yb <- y_vec[b_idx]
      pb <- p_vec[b_idx]
      Xb <- rcs_mat[b_idx, ]
      prev_b <- mean(yb)
      
      b_fit <- tryCatch(glm.fit(Xb, yb, family = binomial()), error = function(e) NULL)
      if (!is.null(b_fit) && all(!is.na(b_fit$coefficients))) {
        pb_cal <- plogis(Xb %*% b_fit$coefficients)
        diff_b <- abs(pb - pb_cal)
        ici_b <- mean(diff_b)
        emax_b <- max(diff_b)
        e90_b <- as.numeric(quantile(diff_b, 0.90))
        denom_eci <- mean((pb - prev_b)^2)
        eci_b <- if (denom_eci > 0) mean((pb - pb_cal)^2) / denom_eci else NA_real_
      } else {
        ici_b <- NA_real_; emax_b <- NA_real_; e90_b <- NA_real_; eci_b <- NA_real_
      }
      
      bins_b <- cut(pb, breaks = quantile(pb, probs = seq(0, 1, 0.1)), include.lowest = TRUE)
      ece_b <- sum(tapply(seq_len(n_val), bins_b, function(i) {
        length(i) / n_val * abs(mean(pb[i]) - mean(yb[i]))
      }))
      
      ll_b <- sum(yb * log(pb) + (1 - yb) * log(1 - pb))
      ll0_b <- sum(yb * log(prev_b) + (1 - yb) * log(1 - prev_b))
      logloss_b <- -ll_b / n_val
      brier_b <- mean((pb - yb)^2)
      bss_b <- 1 - (brier_b / (prev_b * (1 - prev_b)))
      mfr2_b <- 1 - (ll_b / ll0_b)
      csr2_b <- 1 - exp((2 / n_val) * (ll0_b - ll_b))
      nr2_b <- csr2_b / (1 - exp((2 / n_val) * ll0_b))
      
      tp_b <- sum(pb >= t_eval & yb == 1)
      fp_b <- sum(pb >= t_eval & yb == 0)
      fn_b <- sum(pb < t_eval & yb == 1)
      tn_b <- sum(pb < t_eval & yb == 0)
      
      nb_b <- (tp_b / n_val) - (fp_b / n_val) * (t_eval / (1 - t_eval))
      snb_b <- if (prev_b > 0) nb_b / prev_b else NA_real_
      ec_b <- (fn_b / n_val) * c_fn + (fp_b / n_val) * c_fp
      sens_b <- if ((tp_b + fn_b) > 0) tp_b / (tp_b + fn_b) else NA_real_
      spec_b <- if ((tn_b + fp_b) > 0) tn_b / (tn_b + fp_b) else NA_real_
      ppv_b <- if ((tp_b + fp_b) > 0) tp_b / (tp_b + fp_b) else NA_real_
      npv_b <- if ((tn_b + fn_b) > 0) tn_b / (tn_b + fn_b) else NA_real_
      
      nb_all_b <- prev_b - (1 - prev_b) * (t_eval / (1 - t_eval))
      nb_all_vec[b] <- nb_all_b
      opt_nb_vec[b] <- max(0, nb_b, nb_all_b)
      
      boot_mat[b, ] <- c(
        ici_b, emax_b, e90_b, eci_b, ece_b,
        brier_b, bss_b, ll_b, logloss_b, mfr2_b, csr2_b, nr2_b,
        nb_b, snb_b, ec_b,
        sens_b, spec_b, ppv_b, npv_b
      )
    }
    
    boot_ci_all <- apply(boot_mat, 2, quantile, probs = c(0.025, 0.975), na.rm = TRUE)
    
    fmt_val <- function(x, digits_val = d) {
      if (is.na(x)) return("-")
      sprintf(paste0("%.", digits_val, "f"), x)
    }
    
    fmt_ci_val <- function(l, u, digits_val = d) {
      if (is.na(l) || is.na(u)) return("-")
      paste0("[", fmt_val(l, digits_val), ", ", fmt_val(u, digits_val), "]")
    }
    
    dplyr::tribble(
      ~category, ~measure, ~estimate, ~ci_95, ~target_value,
      # Discrimination
      "Discrimination", "AUROC / concordance (c) statistic", fmt_val(auroc), fmt_ci_val(auroc_ci[1], auroc_ci[3]), "1.00",
      
      # Calibration
      "Calibration", "Observed-to-Expected (O/E) ratio", fmt_val(oe_ratio), fmt_ci_val(oe_ci[1], oe_ci[2]), "1.00",
      "Calibration", "Calibration intercept (CAL INT)", fmt_val(citl_est), fmt_ci_val(citl_ci[1], citl_ci[2]), "0.00",
      "Calibration", "Calibration slope", fmt_val(slope_est), fmt_ci_val(slope_ci[1], slope_ci[2]), "1.00",
      "Calibration", "Integrated Calibration Index (ICI / Eavg)", fmt_val(ici_est), fmt_ci_val(boot_ci_all["2.5%", "ici"], boot_ci_all["97.5%", "ici"]), "0.00",
      "Calibration", "Emax (Maximum calibration error)", fmt_val(emax_est), fmt_ci_val(boot_ci_all["2.5%", "emax"], boot_ci_all["97.5%", "emax"]), "0.00",
      "Calibration", "E90 (90th percentile calibration error)", fmt_val(e90_est), fmt_ci_val(boot_ci_all["2.5%", "e90"], boot_ci_all["97.5%", "e90"]), "0.00",
      "Calibration", "Estimated Calibration Index (ECI)", fmt_val(eci_est), fmt_ci_val(boot_ci_all["2.5%", "eci"], boot_ci_all["97.5%", "eci"]), "0.00",
      "Calibration", "Expected Calibration Error (ECE, 10 deciles)", fmt_val(ece_est), fmt_ci_val(boot_ci_all["2.5%", "ece"], boot_ci_all["97.5%", "ece"]), "0.00",
      
      # Overall performance
      "Overall performance", "Brier score", fmt_val(brier_est), fmt_ci_val(boot_ci_all["2.5%", "brier"], boot_ci_all["97.5%", "brier"]), "0.00",
      "Overall performance", "Scaled Brier score (IPA / BSS)", fmt_val(brier_scaled_est), fmt_ci_val(boot_ci_all["2.5%", "bss"], boot_ci_all["97.5%", "bss"]), "1.00",
      "Overall performance", "Log-likelihood", fmt_val(ll_model_est, 1), fmt_ci_val(boot_ci_all["2.5%", "ll"], boot_ci_all["97.5%", "ll"], digits_val = 1), "0.0",
      "Overall performance", "Log loss / cross-entropy", fmt_val(log_loss_est), fmt_ci_val(boot_ci_all["2.5%", "logloss"], boot_ci_all["97.5%", "logloss"]), "0.00",
      "Overall performance", "McFadden R-squared", fmt_val(r2_mcfadden_est), fmt_ci_val(boot_ci_all["2.5%", "mfr2"], boot_ci_all["97.5%", "mfr2"]), "1.00",
      "Overall performance", "Cox-Snell R-squared", fmt_val(r2_coxsnell_est), fmt_ci_val(boot_ci_all["2.5%", "csr2"], boot_ci_all["97.5%", "csr2"]), "< 1.00",
      "Overall performance", "Nagelkerke R-squared", fmt_val(r2_nagelkerke_est), fmt_ci_val(boot_ci_all["2.5%", "nr2"], boot_ci_all["97.5%", "nr2"]), "1.00",
      
      # Clinical utility
      "Clinical utility", paste0("Net benefit (threshold = ", t_pct_str, ")"), fmt_val(nb_t), fmt_ci_val(boot_ci_all["2.5%", "nb"], boot_ci_all["97.5%", "nb"]), fmt_val(prev_val),
      "Clinical utility", paste0("Standardized net benefit (threshold = ", t_pct_str, ")"), fmt_val(snb_t), fmt_ci_val(boot_ci_all["2.5%", "snb"], boot_ci_all["97.5%", "snb"]), "1.00",
      "Clinical utility", paste0("Expected cost (threshold = ", t_pct_str, ", cost 9:1)"), fmt_val(ec_t), fmt_ci_val(boot_ci_all["2.5%", "ec"], boot_ci_all["97.5%", "ec"]), "0.00",
      
      # Classification
      "Classification (descriptive pairs: Sensitivity & Specificity and PPV & NPV should be displayed together)", paste0("Sensitivity (threshold = ", t_pct_str, ")"), fmt_val(sens_t), fmt_ci_val(boot_ci_all["2.5%", "sens"], boot_ci_all["97.5%", "sens"]), "1.00",
      "Classification (descriptive pairs: Sensitivity & Specificity and PPV & NPV should be displayed together)", paste0("Specificity (threshold = ", t_pct_str, ")"), fmt_val(spec_t), fmt_ci_val(boot_ci_all["2.5%", "spec"], boot_ci_all["97.5%", "spec"]), "1.00",
      "Classification (descriptive pairs: Sensitivity & Specificity and PPV & NPV should be displayed together)", paste0("PPV (threshold = ", t_pct_str, ")"), fmt_val(ppv_t), fmt_ci_val(boot_ci_all["2.5%", "ppv"], boot_ci_all["97.5%", "ppv"]), "1.00",
      "Classification (descriptive pairs: Sensitivity & Specificity and PPV & NPV should be displayed together)", paste0("NPV (threshold = ", t_pct_str, ")"), fmt_val(npv_t), fmt_ci_val(boot_ci_all["2.5%", "npv"], boot_ci_all["97.5%", "npv"]), "1.00"
    )
  })
  
  # Build GT table
  build_gt_table <- reactive({
    df <- perf_df()
    d <- if (!is.null(input$digits)) input$digits else 3
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    
    gt(df, groupname_col = "category") |>
      sub_missing(missing_text = "-") |>
      opt_row_striping() |>
      tab_options(
        table.width = pct(100),
        table.font.size = px(12),
        table.border.top.width = px(2),
        table.border.top.color = pri,
        table.border.bottom.width = px(2),
        table.border.bottom.color = pri,
        row_group.font.weight = "bold",
        row_group.background.color = "#f4f7f8"
      ) |>
      cols_width(
        measure ~ pct(50),
        estimate ~ pct(14),
        ci_95 ~ pct(22),
        target_value ~ pct(14)
      ) |>
      cols_label(
        measure = "Performance Measure",
        estimate = "Estimate",
        ci_95 = "95% CI",
        target_value = "Ideal Target"
      ) |>
      tab_style(
        style = list(
          cell_fill(color = "#e8f4f8"),
          cell_text(weight = "bold")
        ),
        locations = cells_body(
          rows = measure %in% c(
            "AUROC / concordance (c) statistic",
            "Observed-to-Expected (O/E) ratio",
            grep("^Net benefit \\(threshold", df$measure, value = TRUE)
          )
        )
      ) |>
      tab_source_note(
        source_note = gt::md(
          "**Highlighted in blue (Essential):** Core validation measures recommended for primary reporting in clinical prediction model evaluations (Van Calster et al., 2025). Note: 95% confidence intervals are calculated using analytical methods (logit-based for AUROC, Poisson log for O/E ratio, Wald for calibration intercept and slope) and percentile bootstrap (200 resamples) for moderate calibration, overall performance, clinical utility, and descriptive classification measures. Classification measures (**Sensitivity & Specificity** and **PPV & NPV**) should always be displayed together as pairs."
        )
      )
  })
  
  output$perf_table_gt <- render_gt({
    build_gt_table()
  })
  
  # Table downloads
  output$dl_perf_csv <- downloadHandler(
    filename = function() "performance_results_extended.csv",
    content = function(file) {
      write.csv(perf_df(), file, row.names = FALSE)
    }
  )
  
  output$dl_perf_html <- downloadHandler(
    filename = function() "performance_results_extended.html",
    content = function(file) {
      gt::gtsave(build_gt_table(), file)
    }
  )
  
  # ----------------------------------------------------------------------------
  # Plot Generators
  # ----------------------------------------------------------------------------
  
  current_plot_format <- reactive({
    if (!is.null(input$plot_format) && nzchar(input$plot_format)) {
      tolower(input$plot_format)
    } else {
      "png"
    }
  })
  
  current_font_size <- reactive({
    if (!is.null(input$plot_font_size) && is.numeric(input$plot_font_size)) {
      input$plot_font_size
    } else {
      13
    }
  })
  
  observe({
    fmt <- toupper(current_plot_format())
    session$sendCustomMessage("update_plot_dl_labels", fmt)
  })
  
  # Plot: Histograms (Risk Distribution)
  plot_risk_hist_reactive <- reactive({
    data <- clean_data()
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    sec <- if (!is.null(input$col_secondary)) input$col_secondary else DEFAULT_SECONDARY
    fs <- current_font_size()
    scale_99 <- if (!is.null(input$cal_scale_99)) isTRUE(input$cal_scale_99) else TRUE
    q99_hist <- as.numeric(stats::quantile(data$predicted_prob, 0.99, na.rm = TRUE))
    max_val_hist <- if (scale_99) min(1, max(0.05, ceiling(q99_hist * 100) / 100)) else 1
    
    binwidth_risk <- 0.05
    breaks_risk <- seq(0, 1 + binwidth_risk, by = binwidth_risk)
    hist_data <- data |>
      mutate(
        outcome_group = factor(outcome, levels = c(0, 1), labels = c("No event", "Event")),
        risk_bin = cut(
          predicted_prob,
          breaks = breaks_risk,
          labels = FALSE,
          include.lowest = TRUE,
          right = FALSE
        ),
        bin_midpoint = (risk_bin - 0.5) * binwidth_risk
      ) |>
      count(outcome_group, bin_midpoint, name = "count") |>
      group_by(outcome_group) |>
      mutate(
        prop = count / sum(count),
        plot_prop = if_else(outcome_group == "Event", -prop, prop)
      ) |>
      ungroup() |>
      filter(bin_midpoint <= max_val_hist)
    
    max_prop_risk <- max(hist_data$prop, na.rm = TRUE)
    y_lim_risk <- ceiling(max_prop_risk * 10) / 10
    if (y_lim_risk < 0.2) y_lim_risk <- 0.2
    y_breaks_risk <- if (y_lim_risk <= 0.4) c(-0.2, 0, 0.2) else if (y_lim_risk <= 0.6) c(-0.4, 0, 0.4) else c(-0.6, 0, 0.6)
    
    ggplot() +
      geom_col(
        data = hist_data |> filter(outcome_group == "No event"),
        aes(bin_midpoint, plot_prop),
        width = binwidth_risk,
        fill = alpha(pri, 0.30),
        color = pri,
        linewidth = 0.4
      ) +
      geom_col(
        data = hist_data |> filter(outcome_group == "Event"),
        aes(bin_midpoint, plot_prop),
        width = binwidth_risk,
        fill = alpha(sec, 0.45),
        color = "#C88A00",
        linewidth = 0.4
      ) +
      geom_hline(yintercept = 0, linetype = "dashed", colour = "grey55", linewidth = 0.4) +
      annotate(
        "text",
        x = max_val_hist * 0.52,
        y = y_lim_risk * 0.68,
        label = "NO EVENT",
        color = pri,
        size = fs / 3.6,
        fontface = "bold"
      ) +
      annotate(
        "text",
        x = max_val_hist * 0.52,
        y = -y_lim_risk * 0.68,
        label = "EVENT",
        color = "#996500",
        size = fs / 3.6,
        fontface = "bold"
      ) +
      coord_cartesian(xlim = c(0, max_val_hist), ylim = c(-y_lim_risk, y_lim_risk), expand = FALSE) +
      scale_x_continuous(
        breaks = seq(0, 1, by = if (max_val_hist <= 0.4) 0.1 else 0.2),
        labels = scales::label_percent()
      ) +
      scale_y_continuous(
        breaks = y_breaks_risk,
        labels = function(x) sprintf("%.2f", abs(x))
      ) +
      labs(
        x = "Estimated risk",
        y = "Proportion"
      ) +
      theme_classic(base_size = fs) +
      theme(
        axis.title = element_text(size = fs * 0.82),
        axis.text = element_text(size = fs * 0.73),
        panel.border = element_rect(color = "black", fill = NA, linewidth = 0.45),
        axis.line = element_blank()
      )
  })
  
  output$plot_risk_histogram <- renderPlot({
    plot_risk_hist_reactive()
  })
  
  output$dl_plot_hist <- downloadHandler(
    filename = function() paste0("risk_distribution.", current_plot_format()),
    content = function(file) {
      save_plot_custom(file, plot = plot_risk_hist_reactive(), width = 8, height = 5, format = current_plot_format())
    }
  )
  
  # Plot: Violin Distribution Plot
  plot_risk_violin_reactive <- reactive({
    data <- clean_data()
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    sec <- if (!is.null(input$col_secondary)) input$col_secondary else DEFAULT_SECONDARY
    fs <- current_font_size()
    
    v_data <- data |>
      mutate(outcome_group = factor(outcome, levels = c(0, 1), labels = c("No event", "Event")))
    
    ggplot(v_data, aes(outcome_group, predicted_prob, fill = outcome_group)) +
      geom_violin(trim = FALSE, alpha = 0.65, colour = "grey25") +
      scale_y_continuous(limits = c(0, 1), labels = scales::label_percent()) +
      labs(
        x = "Observed outcome",
        y = "Estimated risk",
        fill = "Observed outcome"
      ) +
      theme_classic(base_size = fs) +
      scale_fill_manual(values = c(pri, sec)) +
      theme(legend.position = "none")
  })
  
  output$plot_risk_violin <- renderPlot({
    plot_risk_violin_reactive()
  })
  
  output$dl_plot_violin <- downloadHandler(
    filename = function() paste0("risk_distribution_violin.", current_plot_format()),
    content = function(file) {
      save_plot_custom(file, plot = plot_risk_violin_reactive(), width = 8, height = 5, format = current_plot_format())
    }
  )
  
  # Plot: Classification Plot (Sensitivity & Specificity across thresholds)
  plot_class_reactive <- reactive({
    data <- clean_data()
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    sec <- if (!is.null(input$col_secondary)) input$col_secondary else DEFAULT_SECONDARY
    fs <- current_font_size()
    
    thresholds <- seq(0.01, 0.99, by = 0.01)
    y <- data$outcome
    p <- data$predicted_prob
    n_events <- sum(y == 1)
    n_non_events <- sum(y == 0)
    
    perf <- lapply(thresholds, function(th) {
      pred_pos <- p >= th
      sens <- if (n_events > 0) sum(pred_pos & y == 1) / n_events else NA_real_
      spec <- if (n_non_events > 0) sum(!pred_pos & y == 0) / n_non_events else NA_real_
      data.frame(threshold = th, Sensitivity = sens, Specificity = spec)
    })
    perf_df <- bind_rows(perf) |>
      pivot_longer(cols = c(Sensitivity, Specificity), names_to = "Metric", values_to = "Value")
    
    ggplot(perf_df, aes(x = threshold, y = Value, colour = Metric, linetype = Metric)) +
      geom_line(linewidth = 1.1) +
      scale_x_continuous(limits = c(0, 1), labels = scales::label_percent()) +
      scale_y_continuous(limits = c(0, 1), labels = scales::label_percent()) +
      labs(
        x = "Decision threshold probability",
        y = "Metric value",
        colour = "Metric",
        linetype = "Metric"
      ) +
      theme_classic(base_size = fs) +
      scale_color_manual(values = c(pri, sec)) +
      theme(legend.position = "top")
  })
  
  output$plot_classification <- renderPlot({
    plot_class_reactive()
  })
  
  output$dl_plot_class <- downloadHandler(
    filename = function() paste0("classification_plot.", current_plot_format()),
    content = function(file) {
      save_plot_custom(file, plot = plot_class_reactive(), width = 8, height = 5, format = current_plot_format())
    }
  )
  
  output$discrimination_narrative <- renderUI({
    res <- results()
    d <- input$digits
    tags$div(
      class = "small text-muted mt-2",
      p(
        "The concordance index (AUROC) of ", tags$strong(round(res$auroc, d)),
        " (95% CI ", round(res$auroc_ci[1], d), " to ", round(res$auroc_ci[3], d), ")",
        " indicates the probability that a randomly chosen event case had a higher estimated risk than a non-event participant."
      )
    )
  })
  
  # Plot: Flexible Calibration Plot (matching manuscript design) - does NOT regenerate on metrics toggle
  plot_cal_reactive <- reactive({
    data <- clean_data()
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    smoother <- if (!is.null(input$cal_smoother)) input$cal_smoother else "loess"
    scale_99 <- if (!is.null(input$cal_scale_99)) input$cal_scale_99 else TRUE
    fs <- current_font_size()
    
    p_vec <- data$predicted_prob
    y_vec <- data$outcome
    
    q99 <- as.numeric(stats::quantile(p_vec, 0.99, na.rm = TRUE))
    max_val <- if (scale_99) min(1, max(0.05, ceiling(q99 * 100) / 100)) else 1
    
    # Subsample if LOESS with large N to avoid memory issues
    p_sub <- if (smoother == "loess" && length(p_vec) > 20000) head(p_vec, 20000) else p_vec
    y_sub <- if (smoother == "loess" && length(y_vec) > 20000) head(y_vec, 20000) else y_vec
    
    cal_res <- CalibrationCurves::valProbggplot(
      p = p_sub,
      y = y_sub,
      smooth = smoother,
      nr.knots = 4,
      riskdist = FALSE,
      logistic.cal = FALSE,
      dostats = FALSE,
      xlab = "Estimated risk",
      ylab = "Observed proportion"
    )
    
    raw_df <- cal_res$CalibrationCurves[[1]]
    curve_data <- data.frame(
      x = raw_df$x,
      xbeta = if ("xbeta" %in% names(raw_df)) raw_df$xbeta else raw_df$y,
      lower = if ("lower" %in% names(raw_df)) raw_df$lower else raw_df$ymin,
      upper = if ("upper" %in% names(raw_df)) raw_df$upper else raw_df$ymax
    )
    ideal_data <- data.frame(x = c(0, max_val), y = c(0, max_val))
    smooth_label <- if (smoother == "loess") "Flexible calibration (LOESS)" else "Flexible calibration (RCS)"
    
    ggplot(curve_data, aes(x = x)) +
      geom_ribbon(aes(ymin = pmax(0, lower), ymax = pmin(1, upper), fill = "95% CI"), alpha = 0.22) +
      geom_line(data = ideal_data, aes(x = x, y = y, color = "Ideal"), linetype = "solid", linewidth = 0.65) +
      geom_line(aes(y = xbeta, color = smooth_label), linewidth = 0.75) +
      scale_color_manual(
        name = NULL,
        values = stats::setNames(c("red", pri), c("Ideal", smooth_label)),
        breaks = c("Ideal", smooth_label)
      ) +
      scale_fill_manual(
        name = NULL,
        values = c("95% CI" = pri)
      ) +
      guides(
        color = guide_legend(order = 1, override.aes = list(linewidth = 0.65)),
        fill = guide_legend(order = 2, override.aes = list(alpha = 0.3))
      ) +
      coord_cartesian(xlim = c(0, max_val), ylim = c(0, max_val), expand = FALSE) +
      scale_x_continuous(
        breaks = seq(0, 1, by = if (max_val <= 0.4) 0.1 else 0.2),
        labels = scales::label_number(accuracy = 0.01)
      ) +
      scale_y_continuous(
        breaks = seq(0, 1, by = if (max_val <= 0.4) 0.1 else 0.2),
        labels = scales::label_number(accuracy = 0.01)
      ) +
      labs(
        x = "Estimated risk",
        y = "Observed proportion"
      ) +
      theme_classic(base_size = fs) +
      theme(
        axis.title = element_text(size = fs),
        axis.text = element_text(size = round(fs * 0.88)),
        legend.position = c(0.04, 0.96),
    legend.justification = c(0, 1),
        legend.text = element_text(size = round(fs * 0.8)),
        legend.background = element_rect(fill = alpha("white", 0.8), color = NA),
        legend.margin = margin(t = 2, r = 3, b = 2, l = 3),
        legend.key.size = unit(0.35, "cm"),
        legend.spacing.y = unit(0.04, "cm"),
        aspect.ratio = 1
      )
  })
  
  output$plot_calibration <- renderPlot({
    plot_cal_reactive()
  })
  
  # Calibration metrics overlay directly on plot (does not regenerate plot)
  output$cal_metrics_overlay <- renderUI({
    req(cal_show_metrics())
    res <- tryCatch(results(), error = function(e) NULL)
    req(res)
    d <- if (!is.null(input$digits)) input$digits else 3
    
    tags$div(
      id = "cal_metrics_overlay_box",
      style = paste0(
        "position: absolute; ",
        "top: 18px; left: 68px; ",
        "background: rgba(255, 255, 255, 0.94); ",
        "backdrop-filter: blur(4px); ",
        "-webkit-backdrop-filter: blur(4px); ",
        "border: 1px solid #cbd5e1; ",
        "border-radius: 8px; ",
        "padding: 10px 14px; ",
        "box-shadow: 0 4px 12px rgba(0, 0, 0, 0.08); ",
        "z-index: 10; ",
        "max-width: 310px; ",
        "font-size: 0.80rem;"
      ),
      div(
        class = "d-flex justify-content-between align-items-center mb-1 pb-1 border-bottom",
        tags$span(class = "fw-bold text-dark", icon("calculator", class = "text-primary me-1"), " Calibration Metrics"),
        tags$button(
          type = "button",
          class = "btn-close",
          style = "font-size: 0.65rem; margin-left: 8px;",
          onclick = "Shiny.setInputValue('btn_toggle_cal_metrics', Math.random());"
        )
      ),
      tags$div(
        class = "lh-sm",
        tags$div(class = "text-muted fw-bold text-uppercase mt-1 mb-1", style = "font-size: 0.65rem; letter-spacing: 0.5px;", "Calibration"),
        tags$div(
          tags$span(class = "text-muted", "CAL INT: "),
          tags$strong(round(res$citl_est, d)),
          tags$span(class = "text-muted small", paste0(" (", round(res$citl_ci[1], d), " to ", round(res$citl_ci[2], d), ")"))
        ),
        tags$div(
          tags$span(class = "text-muted", "Slope: "),
          tags$strong(round(res$slope_est, d)),
          tags$span(class = "text-muted small", paste0(" (", round(res$slope_ci[1], d), " to ", round(res$slope_ci[2], d), ")"))
        ),
        tags$div(
          tags$span(class = "text-muted", "O/E ratio: "),
          tags$strong(round(res$oe_ratio, d)),
          tags$span(class = "text-muted small", paste0(" (", round(res$oe_ci[1], d), " to ", round(res$oe_ci[2], d), ")"))
        ),
        tags$div(class = "text-muted fw-bold text-uppercase mt-2 mb-1", style = "font-size: 0.65rem; letter-spacing: 0.5px;", "Discrimination"),
        tags$div(
          tags$span(class = "text-muted", "c-statistic (AUROC): "),
          tags$strong(round(res$auroc, d)),
          tags$span(class = "text-muted small", paste0(" (", round(res$auroc_ci[1], d), " to ", round(res$auroc_ci[3], d), ")"))
        )
      )
    )
  })
  
  output$dl_plot_cal <- downloadHandler(
    filename = function() paste0("calibration.", current_plot_format()),
    content = function(file) {
      save_plot_custom(file, plot = plot_cal_reactive(), width = 7, height = 7, format = current_plot_format())
    }
  )
  
  # Plot: Decision Curve Analysis
  plot_dca_reactive <- reactive({
    res <- results()
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    fs <- current_font_size()
    
    p <- plot(res$dca_results, smooth = TRUE) +
      labs(x = "Threshold probability", y = "Net benefit") +
      theme_classic(base_size = fs) +
      scale_color_manual(values = c("#F8766D", "#00BA38", pri)) +
      theme(
        legend.position = c(0.96, 0.96),
        legend.justification = c(1, 1),
        legend.title = element_blank(),
        legend.background = element_rect(fill = alpha("white", 0.85), color = NA)
      )
    p
  })
  
  output$plot_dca <- renderPlot({
    plot_dca_reactive()
  })
  
  output$dl_plot_dca <- downloadHandler(
    filename = function() paste0("decision_curve.", current_plot_format()),
    content = function(file) {
      save_plot_custom(file, plot = plot_dca_reactive(), width = 8, height = 5, format = current_plot_format())
    }
  )
  
  # DCA summary table
  dca_full_df <- reactive({
    res <- results()
    as_tibble(res$dca_results) |>
      dplyr::select(threshold, variable, net_benefit) |>
      tidyr::pivot_wider(names_from = variable, values_from = net_benefit) |>
      dplyr::transmute(
        threshold = threshold,
        model = predicted_prob,
        treat_none = none,
        treat_all = all
      )
  })
  
  output$dca_summary_gt <- render_gt({
    df <- dca_full_df()
    d <- input$digits
    
    # Filter to 5% increments for clean display
    display_df <- df |>
      filter(round(threshold * 100) %% 5 == 0)
    
    gt(display_df) |>
      fmt_percent(columns = threshold, decimals = 0) |>
      fmt_number(columns = c(model, treat_all, treat_none), decimals = d) |>
      cols_label(
        threshold = "Threshold",
        model = "Model",
        treat_all = "Treat All",
        treat_none = "Treat None"
      ) |>
      opt_row_striping() |>
      tab_options(table.font.size = px(13))
  })
  
  output$dl_dca_csv <- downloadHandler(
    filename = function() "decision_curve_results.csv",
    content = function(file) {
      write.csv(dca_full_df(), file, row.names = FALSE)
    }
  )
  
  # ----------------------------------------------------------------------------
  # Synthetic Data Generator
  # ----------------------------------------------------------------------------
  synthetic_res <- reactiveVal(NULL)
  
  # Reset synthetic results on dataset or column change
  observeEvent(loaded_data(), {
    synthetic_res(NULL)
  }, ignoreInit = TRUE)
  
  observeEvent(list(input$col_outcome, input$col_prob), {
    synthetic_res(NULL)
  }, ignoreInit = TRUE)
  
  observeEvent(input$btn_gen_synthetic, {
    if (!has_synthpop) {
      showNotification("Package 'synthpop' is not installed in the R library.", type = "error")
      return()
    }
    
    data <- clean_data()
    n_reps <- if (!is.null(input$syn_replicates) && !is.na(input$syn_replicates)) max(2, as.integer(input$syn_replicates)) else 10
    seed_val <- if (!is.null(input$syn_seed) && !is.na(input$syn_seed)) as.integer(input$syn_seed) else 20261016
    
    withProgress(message = "Synthesizing validation dataset...", value = 0.15, {
      set.seed(seed_val)
      
      # Target metrics (matching notebook_validation.qmd and manuscript/reproducible_workflow.qmd)
      cal_fit <- glm(outcome ~ logit_prediction, data = data, family = binomial())
      roc_orig <- pROC::roc(data$outcome, data$predicted_prob, quiet = TRUE)
      target_perf <- c(
        auroc = as.numeric(pROC::auc(roc_orig)),
        intercept = unname(coef(cal_fit)[1]),
        slope = unname(coef(cal_fit)[2]),
        event_rate = mean(data$outcome)
      )
      
      incProgress(0.25, detail = "Fitting non-parametric CART & normrank synthesis...")
      syn_obj <- tryCatch({
        synthpop::syn(
          data |> transmute(outcome = factor(outcome, levels = c(0, 1)), predicted_prob),
          method = c("cart", "normrank"),
          visit.sequence = c(2, 1),
          m = n_reps,
          k = nrow(data),
          proper = TRUE,
          print.flag = FALSE,
          seed = seed_val
        )
      }, error = function(e) {
        showNotification(paste("synthpop synthesis failed:", e$message), type = "error", duration = 8)
        NULL
      })
      
      if (is.null(syn_obj)) return()
      
      incProgress(0.35, detail = "Optimizing candidate dataset matching...")
      observed_preds <- data$predicted_prob
      syn_candidates_raw <- if (is.data.frame(syn_obj$syn)) list(syn_obj$syn) else syn_obj$syn
      
      # Clean candidate and evaluate distance
      candidates <- lapply(seq_along(syn_candidates_raw), function(i) {
        cand <- syn_candidates_raw[[i]] |>
          transmute(
            outcome = as.numeric(as.character(outcome)),
            predicted_prob = pmin(pmax(as.numeric(predicted_prob), EPS_PROB), 1 - EPS_PROB)
          ) |>
          mutate(logit_prediction = qlogis(predicted_prob))
        
        # Jitter duplicates so no synthetic record coincides with an observed participant
        for (j in seq_len(20)) {
          matched <- cand$predicted_prob %in% observed_preds
          if (!any(matched)) break
          cand$logit_prediction[matched] <- cand$logit_prediction[matched] + rnorm(sum(matched), sd = 0.01)
          cand$predicted_prob[matched] <- plogis(cand$logit_prediction[matched])
        }
        
        perf <- tryCatch({
          c_fit <- glm(outcome ~ logit_prediction, data = cand, family = binomial())
          c_roc <- pROC::roc(cand$outcome, cand$predicted_prob, quiet = TRUE)
          c(
            auroc = as.numeric(pROC::auc(c_roc)),
            intercept = unname(coef(c_fit)[1]),
            slope = unname(coef(c_fit)[2]),
            event_rate = mean(cand$outcome)
          )
        }, error = function(e) {
          c(auroc = 0.5, intercept = 999, slope = 999, event_rate = 0)
        })
        
        dist <- sum(((perf - target_perf) / c(0.02, 0.10, 0.10, 0.02))^2)
        list(data = cand, perf = perf, dist = dist)
      })
      
      best_idx <- which.min(vapply(candidates, function(c) c$dist, numeric(1)))
      best_candidate <- candidates[[best_idx]]
      
      comp_df <- data.frame(
        measure = c("AUROC (c-statistic)", "Calibration intercept", "Calibration slope", "Event rate"),
        observed = unname(target_perf),
        synthetic = unname(best_candidate$perf)
      )
      
      synthetic_res(list(
        df = best_candidate$data,
        comparison = comp_df
      ))
      
      incProgress(0.25, detail = "Done!")
    })
  })
  
  # Reactive for Figure 1: Validation Panel (2 panels: A stacked calibration+risk distribution, B DCA)
  plot_validation_panel_reactive <- reactive({
    data <- clean_data()
    req(data)
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    sec <- if (!is.null(input$col_secondary)) input$col_secondary else DEFAULT_SECONDARY
    fs <- current_font_size()
    smoother <- if (!is.null(input$cal_smoother)) input$cal_smoother else "rcs"
    scale_99 <- if (!is.null(input$cal_scale_99)) isTRUE(input$cal_scale_99) else TRUE
    
    # Scale coordinates to 99th percentile (or full 0-1 range when unchecked)
    q99_panel <- as.numeric(stats::quantile(data$predicted_prob, 0.99, na.rm = TRUE))
    max_val_panel <- if (scale_99) min(1, max(0.05, ceiling(q99_panel * 100) / 100)) else 1
    
    cal_panel_obj <- CalibrationCurves::valProbggplot(
      p = data$predicted_prob,
      y = data$outcome,
      smooth = if (smoother == "loess") "loess" else "rcs",
      nr.knots = 4,
      riskdist = FALSE,
      logistic.cal = FALSE,
      dostats = FALSE,
      xlab = "Estimated risk",
      ylab = "Observed proportion"
    )
    
    raw_df_panel <- cal_panel_obj$CalibrationCurves[[1]]
    curve_data_panel <- data.frame(
      x = raw_df_panel$x,
      xbeta = if ("xbeta" %in% names(raw_df_panel)) raw_df_panel$xbeta else raw_df_panel$y,
      lower = if ("lower" %in% names(raw_df_panel)) raw_df_panel$lower else raw_df_panel$ymin,
      upper = if ("upper" %in% names(raw_df_panel)) raw_df_panel$upper else raw_df_panel$ymax
    )
    ideal_data_panel <- data.frame(x = c(0, max_val_panel), y = c(0, max_val_panel))
    
    # Top tier: Flexible calibration curve
    panel_a_top <- ggplot(curve_data_panel, aes(x = x)) +
      geom_ribbon(aes(ymin = pmax(0, lower), ymax = pmin(1, upper), fill = "95% CI"), alpha = 0.22) +
      geom_line(data = ideal_data_panel, aes(x = x, y = y, color = "Ideal"), linetype = "dashed", linewidth = 0.65) +
      geom_line(aes(y = xbeta, color = "Flexible calibration"), linewidth = 0.75) +
      scale_color_manual(
        name = NULL,
        values = c(
          "Flexible calibration" = pri,
          "Ideal" = "grey40"
        ),
        breaks = c("Flexible calibration", "Ideal")
      ) +
      scale_fill_manual(
        name = NULL,
        values = c("95% CI" = pri)
      ) +
      guides(
        color = guide_legend(order = 1, override.aes = list(linewidth = 0.65)),
        fill = guide_legend(order = 2, override.aes = list(alpha = 0.3))
      ) +
      coord_cartesian(xlim = c(0, max_val_panel), ylim = c(0, max_val_panel), expand = FALSE) +
      scale_x_continuous(
        breaks = seq(0, 1, by = if (max_val_panel <= 0.4) 0.1 else 0.2),
        labels = scales::label_number(accuracy = 0.01)
      ) +
      scale_y_continuous(
        breaks = seq(0, 1, by = if (max_val_panel <= 0.4) 0.1 else 0.2),
        labels = scales::label_number(accuracy = 0.01)
      ) +
      labs(
        title = "A. Flexible Calibration & Risk Distribution",
        x = NULL,
        y = "Observed proportion"
      ) +
      theme_classic(base_size = fs) +
      theme(
        plot.title = element_text(size = round(fs * 0.9), face = "bold", hjust = 0),
        axis.title.y = element_text(size = round(fs * 0.8)),
        axis.text.y = element_text(size = round(fs * 0.75)),
        axis.title.x = element_blank(),
        axis.text.x = element_blank(),
        axis.ticks.x = element_line(colour = "black", linewidth = 0.35),
        panel.border = element_rect(color = "black", fill = NA, linewidth = 0.45),
        axis.line = element_blank(),
        legend.position = c(0.03, 0.97),
    legend.justification = c(0, 1),
        legend.text = element_text(size = round(fs * 0.6)),
        legend.key.size = unit(0.30, "cm"),
        legend.margin = margin(t = 2, r = 3, b = 2, l = 3),
        legend.background = element_rect(fill = alpha("white", 0.85), color = NA),
        legend.spacing.y = unit(0.04, "cm"),
        plot.margin = margin(t = 3, r = 6, b = 7, l = 4)
      )
    
    # Bottom tier: Risk distribution histogram
    binwidth_risk <- 0.05
    breaks_risk <- seq(0, 1 + binwidth_risk, by = binwidth_risk)
    v_data <- data |>
      mutate(outcome_group = factor(outcome, levels = c(0, 1), labels = c("No event", "Event")))
    
    hist_panel_data <- v_data |>
      mutate(
        risk_bin = cut(
          predicted_prob,
          breaks = breaks_risk,
          labels = FALSE,
          include.lowest = TRUE,
          right = FALSE
        ),
        bin_midpoint = (risk_bin - 0.5) * binwidth_risk
      ) |>
      count(outcome_group, bin_midpoint, name = "count") |>
      group_by(outcome_group) |>
      mutate(
        prop = count / sum(count),
        plot_prop = if_else(outcome_group == "Event", -prop, prop)
      ) |>
      ungroup() |>
      filter(bin_midpoint <= max_val_panel)
    
    max_hist_prop <- max(hist_panel_data$prop, na.rm = TRUE)
    y_hist_lim <- ceiling(max_hist_prop * 10) / 10
    if (y_hist_lim < 0.2) y_hist_lim <- 0.2
    y_hist_breaks <- if (y_hist_lim <= 0.4) c(-0.2, 0, 0.2) else if (y_hist_lim <= 0.6) c(-0.4, 0, 0.4) else c(-0.6, 0, 0.6)
    
    panel_a_bottom <- ggplot() +
      geom_col(
        data = hist_panel_data |> filter(outcome_group == "No event"),
        aes(x = bin_midpoint, y = plot_prop),
        width = binwidth_risk,
        fill = alpha(pri, 0.30),
        color = pri,
        linewidth = 0.35
      ) +
      geom_col(
        data = hist_panel_data |> filter(outcome_group == "Event"),
        aes(x = bin_midpoint, y = plot_prop),
        width = binwidth_risk,
        fill = alpha(sec, 0.45),
        color = "#C88A00",
        linewidth = 0.35
      ) +
      geom_hline(yintercept = 0, linetype = "dashed", colour = "grey55", linewidth = 0.4) +
      annotate(
        "text",
        x = max_val_panel * 0.52,
        y = y_hist_lim * 0.68,
        label = "NO EVENT",
        color = pri,
        size = 2.6,
        fontface = "bold"
      ) +
      annotate(
        "text",
        x = max_val_panel * 0.52,
        y = -y_hist_lim * 0.68,
        label = "EVENT",
        color = "#996500",
        size = 2.6,
        fontface = "bold"
      ) +
      coord_cartesian(xlim = c(0, max_val_panel), ylim = c(-y_hist_lim, y_hist_lim), expand = FALSE) +
      scale_x_continuous(
        breaks = seq(0, 1, by = if (max_val_panel <= 0.4) 0.1 else 0.2),
        labels = scales::label_number(accuracy = 0.01)
      ) +
      scale_y_continuous(
        breaks = y_hist_breaks,
        labels = function(y) sprintf("%.2f", abs(y))
      ) +
      labs(
        x = "Estimated risk",
        y = "Proportion"
      ) +
      theme_classic(base_size = fs) +
      theme(
        axis.title = element_text(size = round(fs * 0.8)),
        axis.text = element_text(size = round(fs * 0.75)),
        panel.border = element_rect(color = "black", fill = NA, linewidth = 0.45),
        axis.line = element_blank(),
        plot.margin = margin(t = 3, r = 6, b = 4, l = 4)
      )
    
    g_top <- ggplotGrob(panel_a_top)
    g_bottom <- ggplotGrob(panel_a_bottom)
    max_w <- grid::unit.pmax(g_top$widths, g_bottom$widths)
    g_top$widths <- max_w
    g_bottom$widths <- max_w
    
    panel_a <- gridExtra::arrangeGrob(g_top, g_bottom, heights = c(3.1, 1.1), ncol = 1)
    
    # Panel B: Decision curve analysis
    panel_b <- plot_dca_reactive() +
      labs(
        title = "B. Decision Curve Analysis",
        x = "Threshold probability",
        y = "Net benefit"
      ) +
      theme_classic(base_size = fs) +
      theme(
        plot.title = element_text(size = round(fs * 0.9), face = "bold", hjust = 0),
        axis.title = element_text(size = round(fs * 0.8)),
        axis.text = element_text(size = round(fs * 0.75)),
        legend.position = c(0.97, 0.97),
        legend.justification = c(1, 1),
        legend.title = element_blank(),
        legend.text = element_text(size = round(fs * 0.65)),
        legend.background = element_rect(fill = alpha("white", 0.85), color = NA),
        panel.border = element_rect(color = "black", fill = NA, linewidth = 0.45),
        axis.line = element_blank(),
        plot.margin = margin(t = 3, r = 6, b = 4, l = 4)
      )
    
    plots_row <- gridExtra::arrangeGrob(
      panel_a,
      panel_b,
      ncol = 2,
      widths = c(1.02, 1.0)
    )
    
    # Table summary below plots
    roc_obj <- pROC::roc(data$outcome, data$predicted_prob, quiet = TRUE)
    auroc <- as.numeric(pROC::auc(roc_obj))
    # Logit-based 95% CI (SE transformed to logit scale via delta method)
    auroc_se_logit <- sqrt(pROC::var(roc_obj)) / (auroc * (1 - auroc))
    auroc_ci_logit <- plogis(qlogis(auroc) + c(-1.96, 1.96) * auroc_se_logit)
    auroc_ci <- c(auroc_ci_logit[1], auroc, auroc_ci_logit[2])
    
    dca_val <- dca_full_df()
    req_thresholds_panel <- suppressWarnings({
      tbl_thresh_input <- if (!is.null(input$tbl_thresholds)) input$tbl_thresholds else "10"
      raw <- unlist(strsplit(tbl_thresh_input, "[,;\\s]+"))
      raw <- raw[nzchar(raw)]
      vals <- as.numeric(raw)
      vals <- ifelse(vals > 1, vals / 100, vals)
      vals[!is.na(vals) & vals > 0 & vals < 1]
    })
    if (length(req_thresholds_panel) == 0) req_thresholds_panel <- 0.10
    
    fmt_pct_panel <- function(p) {
      pct <- p * 100
      ifelse(abs(pct - round(pct)) < 1e-6, sprintf("%.0f%%", pct), sprintf("%.1f%%", pct))
    }
    
    nb_labels_panel <- character(0)
    nb_ests_panel <- character(0)
    if (!is.null(dca_val) && nrow(dca_val) > 0) {
      matched_idx <- unique(vapply(req_thresholds_panel, function(t) which.min(abs(dca_val$threshold - t)), integer(1)))
      for (idx in matched_idx) {
        th_val <- dca_val$threshold[idx]
        nb_val <- dca_val$model[idx]
        nb_labels_panel <- c(nb_labels_panel, paste0("Net Benefit (at ", fmt_pct_panel(th_val), " threshold)"))
        nb_ests_panel <- c(nb_ests_panel, if (!is.na(nb_val)) sprintf("%.3f", nb_val) else "—")
      }
    } else {
      nb_labels_panel <- "Net Benefit (at 10% threshold)"
      nb_ests_panel <- "—"
    }
    
    tbl_val_summary <- data.frame(
      `Validation Metric` = c("AUROC (c-statistic)", nb_labels_panel),
      Estimate = c(sprintf("%.2f", auroc), nb_ests_panel),
      `95% CI` = c(sprintf("[%.2f, %.2f]", auroc_ci[1], auroc_ci[3]), rep("—", length(nb_labels_panel))),
      check.names = FALSE
    )
    
    table_theme <- gridExtra::ttheme_minimal(
      base_size = round(fs * 0.75),
      padding = unit(c(10, 4), "mm"),
      core = list(
        fg_params = list(hjust = 0.5, x = 0.5),
        bg_params = list(fill = c("#fbfcfe", "#ffffff"), col = "#e2e8f0", lwd = 0.5)
      ),
      colhead = list(
        fg_params = list(hjust = 0.5, x = 0.5, fontface = "bold"),
        bg_params = list(fill = "#f1f5f9", col = "#cbd5e1", lwd = 1)
      )
    )
    
    tg <- gridExtra::tableGrob(tbl_val_summary, rows = NULL, theme = table_theme)
    
    table_centered <- gridExtra::arrangeGrob(
      grid::nullGrob(),
      tg,
      grid::nullGrob(),
      ncol = 3,
      widths = c(0.18, 0.64, 0.18)
    )
    
    tbl_h_ratio <- 0.95 + max(0, nrow(tbl_val_summary) - 2) * 0.28
    gridExtra::arrangeGrob(
      plots_row,
      table_centered,
      ncol = 1,
      heights = c(4.8, tbl_h_ratio)
    )
  })
  
  # Preview Figure 1: Validation panel
  output$plot_val_panel_preview <- renderPlot({
    panel <- plot_validation_panel_reactive()
    req(panel)
    grid::grid.newpage()
    grid::grid.draw(panel)
  })
  
  output$dl_plot_val_panel <- downloadHandler(
    filename = function() paste0("validation_panel.", current_plot_format()),
    content = function(file) {
      save_plot_custom(file, plot = plot_validation_panel_reactive(), width = 9.8, height = 5.75, format = current_plot_format())
    }
  )
  
  # Reactive for Synthetic Distribution Comparison Plot (Observed vs Synthetic)
  plot_synthetic_distribution_reactive <- reactive({
    data <- clean_data()
    req(data)
    sr <- synthetic_res()
    
    syn_df <- if (!is.null(sr)) {
      sr$df
    } else if (has_synthpop) {
      set.seed(if (!is.null(input$syn_seed) && !is.na(input$syn_seed)) as.integer(input$syn_seed) else 12345)
      syn_obj <- tryCatch({
        synthpop::syn(
          data |> transmute(outcome = factor(outcome, levels = c(0, 1)), predicted_prob),
          method = c("cart", "normrank"),
          visit.sequence = c(2, 1),
          m = 1,
          k = nrow(data),
          proper = TRUE,
          print.flag = FALSE
        )
      }, error = function(e) NULL)
      if (!is.null(syn_obj)) {
        cand_df <- if (is.data.frame(syn_obj$syn)) syn_obj$syn else syn_obj$syn[[1]]
        cand_df |>
          transmute(
            outcome = as.numeric(as.character(outcome)),
            predicted_prob = pmin(pmax(as.numeric(predicted_prob), EPS_PROB), 1 - EPS_PROB)
          )
      } else {
        NULL
      }
    } else {
      NULL
    }
    req(syn_df)
    
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    sec <- if (!is.null(input$col_secondary)) input$col_secondary else DEFAULT_SECONDARY
    fs <- current_font_size()
    scale_99 <- if (!is.null(input$cal_scale_99)) isTRUE(input$cal_scale_99) else TRUE
    q99_syn <- as.numeric(stats::quantile(data$predicted_prob, 0.99, na.rm = TRUE))
    max_val_syn <- if (scale_99) min(1, max(0.05, ceiling(q99_syn * 100) / 100)) else 1
    
    plot_df <- bind_rows(
      data |>
        transmute(
          dataset = factor("Observed", levels = c("Observed", "Synthetic")),
          outcome_group = factor(outcome, levels = c(0, 1), labels = c("No event", "Event")),
          predicted_prob
        ),
      syn_df |>
        transmute(
          dataset = factor("Synthetic", levels = c("Observed", "Synthetic")),
          outcome_group = factor(outcome, levels = c(0, 1), labels = c("No event", "Event")),
          predicted_prob
        )
    )
    
    ggplot(plot_df, aes(predicted_prob, colour = dataset, fill = dataset)) +
      geom_density(alpha = 0.15) +
      facet_wrap(vars(outcome_group), ncol = 1, scales = "free_y") +
      coord_cartesian(xlim = c(0, max_val_syn)) +
      labs(
        title = "Comparison of Observed vs. Synthetic Risk Distributions",
        x = "Estimated risk",
        y = "Density",
        colour = "Dataset",
        fill = "Dataset"
      ) +
      theme_classic(base_size = fs) +
      scale_color_manual(values = c("Observed" = pri, "Synthetic" = sec)) +
      scale_fill_manual(values = c("Observed" = pri, "Synthetic" = sec)) +
      theme(
        plot.title = element_text(size = round(fs * 0.95), face = "bold"),
        legend.position = "top"
      )
  })
  
  output$plot_synthetic_comparison <- renderPlot({
    plot_synthetic_distribution_reactive()
  })
  
  output$dl_plot_synthetic <- downloadHandler(
    filename = function() paste0("synthetic_distribution.", current_plot_format()),
    content = function(file) {
      save_plot_custom(file, plot = plot_synthetic_distribution_reactive(), width = 8, height = 5, format = current_plot_format())
    }
  )

  output$tbl_synthetic_comparison <- render_gt({
    sr <- synthetic_res()
    req(sr)
    gt(sr$comparison) |>
      fmt_number(columns = c(observed, synthetic), decimals = input$digits) |>
      cols_label(
        measure = "Measure",
        observed = "Observed Data",
        synthetic = "Synthetic Data"
      ) |>
      opt_row_striping()
  })

  output$synthetic_results_ui <- renderUI({
    sr <- synthetic_res()
    if (is.null(sr)) {
      tags$div(class = "text-muted small mt-3", "Click 'Generate Synthetic Data' above to create an illustrative synthetic version of this validation dataset (not a privacy guarantee).")
    } else {
      tagList(
        tags$h6(class = "fw-bold text-success mt-4", icon("check-double"), " Synthetic Dataset Ready"),
        p(class = "small text-muted", "The candidate closest in discrimination, calibration, and outcome proportion was selected:"),
        layout_column_wrap(
          width = 1/2,
          card(
            class = "shadow-none border",
            card_header(tags$span(class = "fw-semibold small", "Key Metric Alignment")),
            card_body(
              gt_output("tbl_synthetic_comparison")
            )
          ),
          card(
            class = "shadow-none border",
            card_header(
              div(class = "d-flex justify-content-between align-items-center",
                  tags$span(class = "fw-semibold small", "Observed vs. Synthetic Distribution"),
                  downloadButton("dl_plot_synthetic", "PNG", class = "btn-sm btn-outline-secondary plot-dl-btn")
              )
            ),
            card_body(
              plotOutput("plot_synthetic_comparison", height = "280px")
            )
          )
        ),
        div(
          class = "d-flex gap-2 mt-3",
          downloadButton("dl_synthetic_csv", "Download synthetic_validation_data.csv", class = "btn-outline-success btn-sm")
        )
      )
    }
  })
  
  output$dl_synthetic_csv <- downloadHandler(
    filename = function() "synthetic_validation_data.csv",
    content = function(file) {
      sr <- synthetic_res()
      req(sr)
      out_df <- sr$df[, c("outcome", "predicted_prob")] |>
        mutate(predicted_prob = round(predicted_prob, 4))
      write.csv(out_df, file, row.names = FALSE)
    }
  )
  
  # ----------------------------------------------------------------------------
  # Reproducible Zip Bundle Export
  # ----------------------------------------------------------------------------
  output$dl_bundle_zip <- downloadHandler(
    filename = function() "validation_reproducible.zip",
    content = function(zipfile) {
      tmpdir <- tempfile("bundle_")
      dir.create(tmpdir)
      data_dir <- file.path(tmpdir, "data")
      tables_dir <- file.path(tmpdir, "tables")
      figures_dir <- file.path(tmpdir, "figures")
      dir.create(data_dir)
      dir.create(tables_dir)
      dir.create(figures_dir)
      
      # 1. Data
      data <- clean_data()
      write.csv(
        data[, c("outcome", "predicted_prob")] |> mutate(predicted_prob = round(predicted_prob, 4)),
        file.path(data_dir, "validation_predictions_used.csv"),
        row.names = FALSE
      )
      
      # Synthetic Data (if available or generate fast replica)
      sr <- synthetic_res()
      if (is.null(sr) && has_synthpop) {
        set.seed(if (!is.null(input$syn_seed) && !is.na(input$syn_seed)) as.integer(input$syn_seed) else 20261016)
        syn_obj <- tryCatch({
          synthpop::syn(
            data |> transmute(outcome = factor(outcome, levels = c(0, 1)), predicted_prob),
            method = c("cart", "normrank"),
            visit.sequence = c(2, 1),
            m = 1,
            k = nrow(data),
            proper = TRUE,
            print.flag = FALSE
          )
        }, error = function(e) NULL)
        if (!is.null(syn_obj)) {
          cand_df <- if (is.data.frame(syn_obj$syn)) syn_obj$syn else syn_obj$syn[[1]]
          cand_data <- cand_df |>
            transmute(
              outcome = as.numeric(as.character(outcome)),
              predicted_prob = pmin(pmax(as.numeric(predicted_prob), EPS_PROB), 1 - EPS_PROB)
            )
          
          # Compute comparison metrics for bundle
          cal_orig <- glm(outcome ~ logit_prediction, data = data, family = binomial())
          roc_orig <- pROC::roc(data$outcome, data$predicted_prob, quiet = TRUE)
          c_fit <- glm(outcome ~ qlogis(predicted_prob), data = cand_data, family = binomial())
          c_roc <- pROC::roc(cand_data$outcome, cand_data$predicted_prob, quiet = TRUE)
          
          comp_df <- data.frame(
            measure = c("AUROC (c-statistic)", "Calibration intercept", "Calibration slope", "Event rate"),
            observed = c(
              as.numeric(pROC::auc(roc_orig)),
              unname(coef(cal_orig)[1]),
              unname(coef(cal_orig)[2]),
              mean(data$outcome)
            ),
            synthetic = c(
              as.numeric(pROC::auc(c_roc)),
              unname(coef(c_fit)[1]),
              unname(coef(c_fit)[2]),
              mean(cand_data$outcome)
            )
          )
          sr <- list(df = cand_data, comparison = comp_df)
        }
      }
      if (!is.null(sr)) {
        write.csv(
          sr$df[, c("outcome", "predicted_prob")] |> mutate(predicted_prob = round(predicted_prob, 4)),
          file.path(data_dir, "synthetic_validation_data.csv"),
          row.names = FALSE
        )
        if (!is.null(sr$comparison)) {
          write.csv(sr$comparison, file.path(tables_dir, "synthetic_performance_comparison.csv"), row.names = FALSE)
          syn_gt <- gt(sr$comparison) |>
            fmt_number(columns = c(observed, synthetic), decimals = if (!is.null(input$digits)) input$digits else 3) |>
            cols_label(
              measure = "Measure",
              observed = "Observed validation data",
              synthetic = "Synthetic data"
            ) |>
            opt_row_striping()
          gt::gtsave(syn_gt, file.path(tables_dir, "synthetic_performance_comparison.html"))
        }
      }
      
      # 2. Tables (matching notebook_validation.qmd and manuscript/reproducible_workflow.qmd)
      res_obj <- results()
      ss_obj <- eda_sampsize_calc()
      n_req_val <- if (!is.null(ss_obj)) as.integer(ceiling(ss_obj$sample_size)) else NA_integer_
      e_req_val <- if (!is.null(ss_obj)) as.integer(ceiling(ss_obj$events)) else NA_integer_
      is_adeq_val <- !is.na(n_req_val) && !is.na(e_req_val) && (res_obj$n >= n_req_val) && (res_obj$events >= e_req_val)
      cohort_summary_df <- data.frame(
        sample_size = as.integer(res_obj$n),
        events = as.integer(res_obj$events),
        non_events = as.integer(res_obj$non_events),
        observed_event_rate = res_obj$event_rate,
        required_sample_size = n_req_val,
        required_events = e_req_val,
        sample_size_adequacy = if (is_adeq_val) "Adequate (pmvalsampsize criteria met)" else "Caution (below pmvalsampsize target)"
      )
      write.csv(cohort_summary_df, file.path(tables_dir, "cohort_summary.csv"), row.names = FALSE)
      cohort_gt <- gt(cohort_summary_df) |>
        fmt_number(columns = c("sample_size", "events", "non_events", "required_sample_size", "required_events"), decimals = 0) |>
        fmt_percent(columns = "observed_event_rate", decimals = 1) |>
        cols_label(
          sample_size = "Sample size (N)",
          events = "Events",
          non_events = "Non-events",
          observed_event_rate = "Observed event rate",
          required_sample_size = "Required N (pmvalsampsize)",
          required_events = "Required events",
          sample_size_adequacy = "Precision adequacy"
        ) |>
        opt_row_striping()
      gt::gtsave(cohort_gt, file.path(tables_dir, "cohort_summary.html"))
      
      if (!is.null(ss_obj)) {
        sampsize_criteria_df <- as.data.frame(ss_obj$results_table)
        sampsize_criteria_df$Criterion <- rownames(ss_obj$results_table)
        sampsize_criteria_df$Samp_size <- as.integer(ceiling(sampsize_criteria_df$Samp_size))
        sampsize_criteria_df$Required_Events <- as.integer(ceiling(sampsize_criteria_df$Samp_size * ss_obj$prevalence))
        write.csv(sampsize_criteria_df, file.path(tables_dir, "sample_size_criteria_breakdown.csv"), row.names = FALSE)
      }
      
      # Predictor distribution summary table (if predictor columns are present)
      pred_tbl <- tryCatch(pred_table_obj(), error = function(e) NULL)
      if (!is.null(pred_tbl)) {
        write.csv(
          gtsummary::as_tibble(pred_tbl, col_labels = TRUE),
          file.path(tables_dir, "predictor_summary.csv"),
          row.names = FALSE
        )
        gt::gtsave(
          gtsummary::as_gt(pred_tbl),
          file.path(tables_dir, "predictor_summary.html")
        )
      }
      
      disc_df <- data.frame(
        category = "Discrimination",
        measure = "AUROC (c-statistic)",
        estimate = res_obj$auroc,
        lower_95 = res_obj$auroc_ci[1],
        upper_95 = res_obj$auroc_ci[3]
      )
      write.csv(disc_df, file.path(tables_dir, "discrimination_results.csv"), row.names = FALSE)
      
      cal_df <- data.frame(
        category = "Calibration",
        measure = c("Calibration intercept", "Calibration slope", "O/E ratio"),
        estimate = c(res_obj$citl_est, res_obj$slope_est, res_obj$oe_ratio),
        lower_95 = c(res_obj$citl_ci[1], res_obj$slope_ci[1], res_obj$oe_ci[1]),
        upper_95 = c(res_obj$citl_ci[2], res_obj$slope_ci[2], res_obj$oe_ci[2])
      )
      write.csv(cal_df, file.path(tables_dir, "calibration_results.csv"), row.names = FALSE)
      
      dca_val <- dca_full_df()
      write.csv(dca_val, file.path(tables_dir, "decision_curve_results.csv"), row.names = FALSE)
      
      # Select representative decision thresholds within evaluated range
      fmt_pct_app <- function(p) {
        pct <- p * 100
        ifelse(abs(pct - round(pct)) < 1e-6, sprintf("%.0f%%", pct), sprintf("%.1f%%", pct))
      }
      
      req_thresholds_bundle <- suppressWarnings({
        tbl_thresh_input <- if (!is.null(input$tbl_thresholds)) input$tbl_thresholds else "10"
        raw <- unlist(strsplit(tbl_thresh_input, "[,;\\s]+"))
        raw <- raw[nzchar(raw)]
        vals <- as.numeric(raw)
        vals <- ifelse(vals > 1, vals / 100, vals)
        vals[!is.na(vals) & vals > 0 & vals < 1]
      })
      candidate_thresholds <- if (length(req_thresholds_bundle) > 0) req_thresholds_bundle else c(0.05, 0.10, 0.20)
      target_ts <- candidate_thresholds[
        candidate_thresholds >= min(dca_val$threshold) &
        candidate_thresholds <= max(dca_val$threshold)
      ]
      if (length(target_ts) == 0) {
        target_ts <- as.numeric(quantile(dca_val$threshold, probs = c(0.25, 0.50, 0.75)))
      }
      matched_idx <- unique(sapply(target_ts, function(t) which.min(abs(dca_val$threshold - t))))
      dca_summary_sub <- dca_val[matched_idx, ] |> arrange(threshold)

      dca_summary_rows <- data.frame(
        category = "Clinical utility",
        measure = paste0("Net benefit (threshold = ", fmt_pct_app(dca_summary_sub$threshold), ")"),
        estimate = dca_summary_sub$model,
        lower_95 = rep(NA_real_, nrow(dca_summary_sub)),
        upper_95 = rep(NA_real_, nrow(dca_summary_sub))
      )
      perf_core_df <- bind_rows(disc_df, cal_df, dca_summary_rows)
      write.csv(perf_core_df, file.path(tables_dir, "performance_results.csv"), row.names = FALSE)
      perf_core_gt <- gt(perf_core_df, groupname_col = "category") |>
        sub_missing(missing_text = "-") |>
        fmt_number(columns = c("estimate", "lower_95", "upper_95"), decimals = if (!is.null(input$digits)) input$digits else 3) |>
        cols_label(
          measure = "Measure",
          estimate = "Estimate",
          lower_95 = "95% CI lower",
          upper_95 = "95% CI upper"
        ) |>
        opt_row_striping()
      gt::gtsave(perf_core_gt, file.path(tables_dir, "performance_results.html"))
      
      perf_tab <- perf_df()
      write.csv(perf_tab, file.path(tables_dir, "performance_results_extended.csv"), row.names = FALSE)
      gt::gtsave(build_gt_table(), file.path(tables_dir, "performance_results_extended.html"))
      
      # Validation summary table (AUROC + Net Benefit at selected threshold(s))
      auroc <- res_obj$auroc
      auroc_ci <- res_obj$auroc_ci
      nb_labels_bundle <- paste0("Net Benefit (at ", fmt_pct_app(dca_summary_sub$threshold), " threshold)")
      nb_ests_bundle <- vapply(dca_summary_sub$model, function(v) if (!is.na(v)) sprintf("%.3f", v) else "—", character(1))
      
      tbl_val_summary <- data.frame(
        `Validation Metric` = c("AUROC (c-statistic)", nb_labels_bundle),
        Estimate = c(sprintf("%.2f", auroc), nb_ests_bundle),
        `95% CI` = c(sprintf("[%.2f, %.2f]", auroc_ci[1], auroc_ci[3]), rep("—", length(nb_labels_bundle))),
        check.names = FALSE
      )
      write.csv(tbl_val_summary, file.path(tables_dir, "validation_summary_table.csv"), row.names = FALSE)
      
      # 3. Figures (All formats: PNG, PDF, SVG, TIFF)
      # Including:
      # - validation_panel (Figure 1 from the main paper)
      # - synthetic_distribution (Comparison plot of observed vs synthetic data)
      # - Core individual plots
      plots_to_save <- list(
        list(name = "validation_panel", plot = plot_validation_panel_reactive(), w = 9.8, h = 5.75),
        list(name = "synthetic_distribution", plot = plot_synthetic_distribution_reactive(), w = 8, h = 5),
        list(name = "risk_distribution", plot = plot_risk_hist_reactive(), w = 8, h = 5),
        list(name = "risk_distribution_violin", plot = plot_risk_violin_reactive(), w = 8, h = 5),
        list(name = "classification_plot", plot = plot_class_reactive(), w = 8, h = 5),
        list(name = "calibration", plot = plot_cal_reactive(), w = 7, h = 7),
        list(name = "decision_curve", plot = plot_dca_reactive(), w = 8, h = 5)
      )
      
      all_formats <- c("png", "pdf", "svg", "tiff")
      for (fmt_item in all_formats) {
        ext <- paste0(".", fmt_item)
        for (p_item in plots_to_save) {
          save_plot_custom(
            file.path(figures_dir, paste0(p_item$name, ext)),
            plot = p_item$plot,
            width = p_item$w,
            height = p_item$h,
            format = fmt_item
          )
        }
      }
      
      # 4. Reproduction Script
      script_lines <- c(
        "# ==============================================================================",
        "# Clinical Prediction Model Validation - Reproduction Script",
        "# Repository: https://gitlab.kuleuven.be/sdpm/CPM_validation_workflow",
        "# ==============================================================================",
        "suppressPackageStartupMessages({",
        "  library(pROC)",
        "  library(CalibrationCurves)",
        "  library(dcurves)",
        "  library(ggplot2)",
        "  library(dplyr)",
        "  library(rms)",
        "  library(gridExtra)",
        "})",
        "",
        "# 1. Load data",
        "df <- read.csv('data/validation_predictions_used.csv')",
        "cat('Cohort sample size:', nrow(df), '\\n')",
        "cat('Observed events:', sum(df$outcome == 1), sprintf('(%.1f%%)\\n', mean(df$outcome) * 100))",
        "",
        "# 2. Discrimination (AUROC with logit-based 95% CI)",
        "roc_obj <- pROC::roc(df$outcome, df$predicted_prob, quiet = TRUE)",
        "auroc <- as.numeric(pROC::auc(roc_obj))",
        "se_logit <- sqrt(pROC::var(roc_obj)) / (auroc * (1 - auroc))",
        "auroc_ci <- plogis(qlogis(auroc) + c(-1.96, 1.96) * se_logit)",
        "cat('AUROC [95% CI]:', round(auroc, 4),",
        "    sprintf('[%.4f, %.4f]\\n', auroc_ci[1], auroc_ci[2]))",
        "",
        "# 3. Numerical Calibration (Calibration intercept, Slope, O/E Ratio)",
        "lp <- qlogis(pmin(pmax(df$predicted_prob, 1e-4), 1 - 1e-4))",
        "cal_fit <- glm(outcome ~ lp, data = df, family = binomial())",
        "citl_fit <- glm(outcome ~ 1, offset = lp, data = df, family = binomial())",
        "cat('Calibration intercept:', round(coef(citl_fit)[1], 4), '\\n')",
        "cat('Calibration Slope:', round(coef(cal_fit)[2], 4), '\\n')",
        "oe_ratio <- mean(df$outcome) / mean(df$predicted_prob)",
        "cat('O/E Ratio:', round(oe_ratio, 4), '\\n')",
        "",
        "# 4. Performance Results",
        "# Contains 23 metrics across Discrimination, Calibration, Overall Performance,",
        "# Clinical Utility, and Classification (Van Calster et al., 2025)",
        "perf <- read.csv('tables/performance_results_extended.csv')",
        "print(perf[, c('category', 'measure', 'estimate', 'ci_95')])",
        "",
        "# 5. Decision Curve Analysis",
        "dca_res <- dcurves::dca(outcome ~ predicted_prob, data = df, thresholds = seq(0.01, 0.99, by = 0.01), smooth = TRUE)",
        "cat('Decision curve analysis completed across thresholds.\\n')",
        "",
        "# 6. Figures are saved in figures/ folder across PNG, PDF, SVG, and TIFF (300 DPI)",
        "cat('All publication-ready figures available in figures/ folder.\\n')",
        "cat('Validation reproduction script executed successfully.\\n')"
      )
      writeLines(script_lines, file.path(tmpdir, "reproduce_validation.R"))
      
      # Zip directory
      old_wd <- setwd(tmpdir)
      on.exit({
        setwd(old_wd)
        unlink(tmpdir, recursive = TRUE)
      })
      files_to_zip <- list.files(".", recursive = TRUE)
      utils::zip(zipfile, files = files_to_zip)
    }
  )
  
  # ============================================================================
  # Plot Code Copy & Export Modal Functionality
  # ============================================================================
  generate_plot_code <- function(plot_id) {
    y_col <- if (!is.null(input$col_outcome) && nzchar(input$col_outcome)) input$col_outcome else "outcome"
    p_col <- if (!is.null(input$col_prob) && nzchar(input$col_prob)) input$col_prob else "predicted_prob"
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    sec <- if (!is.null(input$col_secondary)) input$col_secondary else DEFAULT_SECONDARY
    fs <- current_font_size()
    smoother <- if (!is.null(input$cal_smoother)) input$cal_smoother else "loess"
    scale_99 <- if (!is.null(input$cal_scale_99)) input$cal_scale_99 else TRUE
    
    fs_txt <- round(fs * 0.28, 1)
    fs_annot <- round(fs * 0.26, 1)
    fs_py <- round(fs * 0.85, 1)
    
    title <- ""
    r_code <- ""
    py_code <- ""
    
    if (plot_id == "eda_sampsize") {
      title <- "Sample Size Adequacy Calculation (pmvalsampsize)"
      sel_prev <- if (!is.null(input$sampsize_input_prev) && !is.na(input$sampsize_input_prev)) input$sampsize_input_prev else "mean(y)"
      sel_cstat <- if (!is.null(input$sampsize_input_cstat) && !is.na(input$sampsize_input_cstat)) input$sampsize_input_cstat else 0.82
      r_code <- paste0(
'library(pmvalsampsize)
library(pROC)

# 1. Load data
# df <- read.csv("your_data.csv")
y <- df[["', y_col, '"]]
p <- df[["', p_col, '"]]

# 2. Parameters (user-specified or observed)
prev <- ', sel_prev, '
cstat <- ', sel_cstat, '
mu_lp <- qlogis(prev)
sd_lp <- max(0.1, sqrt(2) * qnorm(cstat))

# 3. Calculate sample size across 3 criteria (Riley et al., 2021)
# Criteria: O/E CI width <= 0.20, C-slope CI width <= 0.20, C-statistic CI width <= 0.10
ss <- pmvalsampsize(
  type = "b",
  prevalence = prev,
  cstatistic = cstat,
  lpnormal = c(mu_lp, sd_lp),
  simobs = 10000,
  graph = FALSE,
  trace = FALSE
)

# Round required sample size and events to integers
req_sample_size <- as.integer(ceiling(ss$sample_size))
req_events <- as.integer(ceiling(ss$events))

print(ss)
cat(sprintf("Minimum Required Sample Size: %d (%d events)\n", req_sample_size, req_events))
'
      )
      py_code <- paste0(
'import numpy as np
import pandas as pd
from scipy import stats

# 1. Load data
# df = pd.read_csv("your_data.csv")
y = df["', y_col, '"].values
p = np.clip(df["', p_col, '"].values, 1e-4, 1.0 - 1e-4)

# 2. User-specified or observed parameters
prev = ', sel_prev, '
target_cstat = ', sel_cstat, '

# Criterion 1: O/E ratio (target CI width <= 0.20)
se_oe, w_oe = 0.0, 0.0
while w_oe < 0.20:
    se_oe += 0.0001
    w_oe = np.exp(1.96 * se_oe) - np.exp(-1.96 * se_oe)
n1 = int(np.ceil((1.0 - prev) / (prev * (se_oe ** 2))))

# Criterion 3: C-statistic (target CI width <= 0.10)
target_se_c = 0.10 / (2.0 * 1.96)
q1 = target_cstat / (2.0 - target_cstat)
q2 = (2.0 * (target_cstat ** 2)) / (1.0 + target_cstat)
var_factor = ((q1 - target_cstat ** 2) / prev) + ((q2 - target_cstat ** 2) / (1.0 - prev))
n3 = int(np.ceil(var_factor / (target_se_c ** 2)))

# Criterion 2: Calibration slope (target CI width <= 0.20)
target_se_slope = 0.20 / (2.0 * 1.96)
mu_lp = np.log(prev / (1.0 - prev))
sd_lp = float(np.sqrt(2) * stats.norm.ppf(target_cstat))
sim_lp = np.random.normal(mu_lp, sd_lp, size=10000)
sim_p = 1.0 / (1.0 + np.exp(-sim_lp))
var_lp_info = float(np.mean(sim_p * (1.0 - sim_p) * ((sim_lp - np.mean(sim_lp)) ** 2)))
n2 = int(np.ceil(1.0 / (var_lp_info * (target_se_slope ** 2))))

req_n = int(max(n1, n2, n3))
req_events = int(np.ceil(req_n * prev))
print(f"Required N: {req_n:,} ({req_events:,} events)")
'
      )
    } else 
    if (plot_id == "eda_outcome") {
      title <- "Observed Outcome Distribution"
      r_code <- paste0(
'library(ggplot2)
library(dplyr)
library(scales)

# 1. Load data
# df <- read.csv("your_data.csv")

# 2. Calculate category counts and percentages
df_out <- data.frame(outcome = factor(df[["', y_col, '"]], levels = c(0, 1), labels = c("No event (0)", "Event (1)"))) %>%
  count(outcome) %>%
  mutate(pct = n / sum(n))

# 3. Create bar chart
p <- ggplot(df_out, aes(x = outcome, y = n, fill = outcome)) +
  geom_col(width = 0.45, alpha = 0.85, show.legend = FALSE) +
  geom_text(aes(label = sprintf("%s\\n(%.1f%%)", format(n, big.mark = ","), pct * 100)),
            vjust = -0.3, size = ', fs_txt, ', fontface = "bold") +
  scale_fill_manual(values = c("', pri, '", "', sec, '")) +
  scale_y_continuous(labels = scales::label_comma(), expand = expansion(mult = c(0, 0.2))) +
  labs(x = NULL, y = "Participant count") +
  theme_classic(base_size = ', fs, ')

print(p)
'      )
      py_code <- paste0(
'import matplotlib.pyplot as plt
import pandas as pd

# 1. Load data
# df = pd.read_csv("your_data.csv")

# 2. Calculate category counts
counts = df["', y_col, '"].value_counts().sort_index()
total = len(df)
labels = ["No event (0)", "Event (1)"]
colors = ["', pri, '", "', sec, '"]
y_vals = [counts.get(0, 0), counts.get(1, 0)]

# 3. Create bar chart
fig, ax = plt.subplots(figsize=(6, 4))
bars = ax.bar(labels, y_vals, color=colors, width=0.45, alpha=0.85)

for bar in bars:
    yval = bar.get_height()
    pct = yval / total * 100
    ax.text(
        bar.get_x() + bar.get_width() / 2,
        yval + (total * 0.02),
        f"{yval:,}\\n({pct:.1f}%)",
        ha="center", va="bottom", fontsize=', fs_py, ', fontweight="bold"
    )

ax.set_ylabel("Participant count", fontsize=', fs, ')
ax.set_ylim(0, max(y_vals) * 1.25)
ax.spines["top"].set_visible(False)
ax.spines["right"].set_visible(False)
plt.tight_layout()
plt.show()
'      )
    } else if (plot_id == "eda_risk") {
      title <- "Estimated Risk Distribution"
      r_code <- paste0(
'library(ggplot2)
library(scales)

# 1. Load data
# df <- read.csv("your_data.csv")
p_vec <- df[["', p_col, '"]]
p_mean <- mean(p_vec, na.rm = TRUE)
p_q99 <- as.numeric(quantile(p_vec, 0.99, na.rm = TRUE))

# 2. Create histogram with mean and 99th percentile markers
p <- ggplot(data.frame(prob = p_vec), aes(x = prob)) +
  geom_histogram(bins = 35, fill = "', pri, '", alpha = 0.65, colour = "white") +
  geom_vline(xintercept = p_mean, linetype = "dotted", color = "#1E293B", linewidth = 1.0) +
  geom_vline(xintercept = p_q99, linetype = "dashed", color = "#DC2626", linewidth = 1.0) +
  annotate("text", x = p_mean, y = Inf, label = paste0(" Mean: ", round(p_mean, 3)),
           vjust = 2.2, hjust = -0.05, color = "#1E293B", fontface = "bold", size = ', fs_annot, ') +
  annotate("text", x = p_q99, y = Inf, label = paste0(" 99th pct: ", round(p_q99, 3)),
           vjust = 3.8, hjust = -0.05, color = "#DC2626", fontface = "bold", size = ', fs_annot, ') +
  scale_x_continuous(labels = scales::label_percent()) +
  scale_y_continuous(labels = scales::label_comma(), expand = expansion(mult = c(0, 0.15))) +
  labs(x = "Estimated risk", y = "Count") +
  theme_classic(base_size = ', fs, ')

print(p)
'      )
      py_code <- paste0(
'import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

# 1. Load data
# df = pd.read_csv("your_data.csv")
p_vec = df["', p_col, '"].dropna()
p_mean = p_vec.mean()
p_q99 = np.percentile(p_vec, 99)

# 2. Create histogram with reference markers
fig, ax = plt.subplots(figsize=(7, 4))
n, bins, patches = ax.hist(p_vec, bins=35, color="', pri, '", alpha=0.65, edgecolor="white")

ax.axvline(p_mean, color="#1E293B", linestyle=":", linewidth=1.5, label=f"Mean: {p_mean:.3f}")
ax.axvline(p_q99, color="#DC2626", linestyle="--", linewidth=1.5, label=f"99th pct: {p_q99:.3f}")

max_y = max(n)
ax.text(p_mean, max_y * 0.88, f"  Mean: {p_mean:.3f}", color="#1E293B", fontweight="bold", fontsize=', fs_py, ')
ax.text(p_q99, max_y * 0.76, f"  99th pct: {p_q99:.3f}", color="#DC2626", fontweight="bold", fontsize=', fs_py, ')

ax.set_xlabel("Estimated risk", fontsize=', fs, ')
ax.set_ylabel("Count", fontsize=', fs, ')
ax.xaxis.set_major_formatter(plt.FuncFormatter(lambda y, _: f"{y*100:.0f}%"))
ax.spines["top"].set_visible(False)
ax.spines["right"].set_visible(False)
plt.tight_layout()
plt.show()
'      )
    } else if (plot_id == "eda_predictors") {
      title <- "Distribution of Clinical Predictors"
      r_code <- paste0(
'library(gtsummary)
library(dplyr)

# 1. Load data
# df <- read.csv("your_data.csv")
y_col <- "', y_col, '"
p_col <- "', p_col, '"
pred_cols <- setdiff(names(df), c(y_col, p_col))

# 2. Select outcome and predictor columns
sub_df <- df[, c(y_col, pred_cols), drop = FALSE]

# Format binary outcome if applicable
if (all(na.omit(sub_df[[y_col]]) %in% c(0, 1))) {
  sub_df[[y_col]] <- factor(sub_df[[y_col]], levels = c(0, 1), labels = c("Non-event (0)", "Event (1)"))
}

# 3. Create gtsummary baseline predictor distribution table
tbl_pred <- sub_df %>%
  tbl_summary(
    by = all_of(y_col),
    statistic = list(
      all_continuous() ~ "{median} ({p25}, {p75}) [{min}, {max}]",
      all_categorical() ~ "{n} ({p}%)"
    ),
    missing = "no"
  ) %>%
  add_overall(last = FALSE) %>%
  bold_labels()

# 4. Print table
tbl_pred
'      )
      py_code <- paste0(
'import pandas as pd
import numpy as np

# 1. Load data
# df = pd.read_csv("your_data.csv")
y_col = "', y_col, '"
p_col = "', p_col, '"
predictors = [c for c in df.columns if c not in [y_col, p_col]]

# 2. Compute descriptive statistics for predictors by outcome
records = []
for p in predictors:
    series = df[p].dropna()
    is_cont = pd.api.types.is_numeric_dtype(df[p]) and series.nunique() >= 10
    if is_cont:
        med, q1, q3 = series.median(), series.quantile(0.25), series.quantile(0.75)
        stat_overall = f"{med:.1f} ({q1:.1f}, {q3:.1f}) [{series.min():.1f}, {series.max():.1f}]"
        rec = {"Characteristic": p, "Overall": stat_overall}
        for outcome_val, grp in df.groupby(y_col):
            s_grp = grp[p].dropna()
            m_g, q1_g, q3_g = s_grp.median(), s_grp.quantile(0.25), s_grp.quantile(0.75)
            rec[f"Outcome {outcome_val}"] = f"{m_g:.1f} ({q1_g:.1f}, {q3_g:.1f}) [{s_grp.min():.1f}, {s_grp.max():.1f}]"
        records.append(rec)
    else:
        records.append({"Characteristic": p, "Overall": ""})
        for lvl in sorted(series.unique()):
            cnt_all = (series == lvl).sum()
            pct_all = 100 * cnt_all / len(series)
            rec = {"Characteristic": f"  {lvl}", "Overall": f"{cnt_all} ({pct_all:.0f}%)"}
            for outcome_val, grp in df.groupby(y_col):
                cnt_g = (grp[p] == lvl).sum()
                pct_g = 100 * cnt_g / len(grp[p].dropna()) if len(grp[p].dropna()) > 0 else 0
                rec[f"Outcome {outcome_val}"] = f"{cnt_g} ({pct_g:.0f}%)"
            records.append(rec)

summary_table = pd.DataFrame(records)
print(summary_table.to_string(index=False))
'      )
    } else if (plot_id == "risk_hist") {
      title <- "Histograms"
      r_code <- paste0(
'library(ggplot2)
library(dplyr)
library(scales)

# 1. Prepare proportion histogram bins
# df <- read.csv("your_data.csv")
binwidth_risk <- 0.05
breaks_risk <- seq(0, 1 + binwidth_risk, by = binwidth_risk)
hist_data <- df %>%
  mutate(
    outcome_group = factor(df[["', y_col, '"]], levels = c(0, 1), labels = c("No event", "Event")),
    risk_bin = cut(
      df[["', p_col, '"]],
      breaks = breaks_risk,
      labels = FALSE,
      include.lowest = TRUE,
      right = FALSE
    ),
    bin_midpoint = (risk_bin - 0.5) * binwidth_risk
  ) %>%
  count(outcome_group, bin_midpoint, name = "count") %>%
  group_by(outcome_group) %>%
  mutate(
    prop = count / sum(count),
    plot_prop = if_else(outcome_group == "Event", -prop, prop)
  ) %>%
  ungroup()

max_prop_risk <- max(hist_data$prop, na.rm = TRUE)
y_lim_risk <- max(0.2, ceiling(max_prop_risk * 10) / 10)
y_breaks_risk <- if (y_lim_risk <= 0.4) c(-0.2, 0, 0.2) else if (y_lim_risk <= 0.6) c(-0.4, 0, 0.4) else c(-0.6, 0, 0.6)

# 2. Create mirrored proportion plot
p <- ggplot() +
  geom_col(
    data = hist_data %>% filter(outcome_group == "No event"),
    aes(bin_midpoint, plot_prop),
    width = binwidth_risk,
    fill = alpha("', pri, '", 0.30),
    color = "', pri, '",
    linewidth = 0.4
  ) +
  geom_col(
    data = hist_data %>% filter(outcome_group == "Event"),
    aes(bin_midpoint, plot_prop),
    width = binwidth_risk,
    fill = alpha("', sec, '", 0.45),
    color = "#C88A00",
    linewidth = 0.4
  ) +
  geom_hline(yintercept = 0, linetype = "dashed", colour = "grey55", linewidth = 0.4) +
  annotate("text", x = 0.50, y = y_lim_risk * 0.68, label = "NO EVENT", color = "', pri, '", size = ', round(fs / 3.6, 1), ', fontface = "bold") +
  annotate("text", x = 0.50, y = -y_lim_risk * 0.68, label = "EVENT", color = "#996500", size = ', round(fs / 3.6, 1), ', fontface = "bold") +
  scale_x_continuous(limits = c(0, 1), labels = scales::label_percent()) +
  scale_y_continuous(
    limits = c(-y_lim_risk, y_lim_risk),
    breaks = y_breaks_risk,
    labels = function(x) sprintf("%.2f", abs(x)),
    expand = expansion(mult = 0.02)
  ) +
  labs(x = "Estimated risk", y = "Proportion") +
  theme_classic(base_size = ', fs, ') +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.45),
    axis.line = element_blank()
  )

print(p)
'      )
      py_code <- paste0(
'import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

# 1. Prepare proportion histogram bins
# df = pd.read_csv("your_data.csv")
bins = np.arange(0, 1.05, 0.05)
p_nonevents = df[df["', y_col, '"] == 0]["', p_col, '"]
p_events = df[df["', y_col, '"] == 1]["', p_col, '"]

counts_non, _ = np.histogram(p_nonevents, bins=bins)
counts_ev, _ = np.histogram(p_events, bins=bins)
props_non = counts_non / len(p_nonevents) if len(p_nonevents) > 0 else counts_non.astype(float)
props_ev = counts_ev / len(p_events) if len(p_events) > 0 else counts_ev.astype(float)
bin_midpoints = 0.5 * (bins[:-1] + bins[1:])

max_prop_risk = max(props_non.max(), props_ev.max()) if len(df) > 0 else 0.2
y_lim_risk = max(0.2, float(np.ceil(max_prop_risk * 10.0) / 10.0))
y_breaks_risk = [-0.2, 0.0, 0.2] if y_lim_risk <= 0.4 else ([-0.4, 0.0, 0.4] if y_lim_risk <= 0.6 else [-0.6, 0.0, 0.6])

# 2. Create mirrored proportion plot
fig, ax = plt.subplots(figsize=(8, 5))
ax.bar(bin_midpoints, props_non, width=0.05, color="', pri, '", alpha=0.30, edgecolor="', pri, '", linewidth=0.6)
ax.bar(bin_midpoints, -props_ev, width=0.05, color="', sec, '", alpha=0.45, edgecolor="#C88A00", linewidth=0.6)
ax.axhline(0, color="#8c8c8c", linestyle="--", linewidth=0.8)
ax.text(0.50, y_lim_risk * 0.68, "NO EVENT", color="', pri, '", fontsize=', fs_py, ', fontweight="bold", ha="center", va="center")
ax.text(0.50, -y_lim_risk * 0.68, "EVENT", color="#996500", fontsize=', fs_py, ', fontweight="bold", ha="center", va="center")

ax.set_xlim(0, 1)
ax.set_ylim(-y_lim_risk * 1.02, y_lim_risk * 1.02)
ax.set_yticks(y_breaks_risk)
ax.set_xlabel("Estimated risk", fontsize=', fs, ')
ax.set_ylabel("Proportion", fontsize=', fs, ')
ax.xaxis.set_major_formatter(plt.FuncFormatter(lambda y, _: f"{y*100:.0f}%"))
ax.yaxis.set_major_formatter(plt.FuncFormatter(lambda y, _: f"{abs(y):.2f}"))
for spine in ax.spines.values():
    spine.set_visible(True)
plt.tight_layout()
plt.show()
'      )
    } else if (plot_id == "risk_violin") {
      title <- "Violin Distribution Plot"
      r_code <- paste0(
'library(ggplot2)
library(dplyr)
library(scales)

# 1. Prepare data
# df <- read.csv("your_data.csv")
v_data <- df %>%
  mutate(outcome_group = factor(df[["', y_col, '"]], levels = c(0, 1), labels = c("No event", "Event")))

# 2. Create violin plot
p <- ggplot(v_data, aes(outcome_group, df[["', p_col, '"]], fill = outcome_group)) +
  geom_violin(trim = FALSE, alpha = 0.65, colour = "grey25") +
  scale_y_continuous(limits = c(0, 1), labels = scales::label_percent()) +
  labs(
    x = "Observed outcome",
    y = "Estimated risk",
    fill = "Observed outcome"
  ) +
  theme_classic(base_size = ', fs, ') +
  scale_fill_manual(values = c("', pri, '", "', sec, '")) +
  theme(legend.position = "none")

print(p)
'      )
      py_code <- paste0(
'import matplotlib.pyplot as plt
import pandas as pd
import seaborn as sns

# 1. Prepare data
# df = pd.read_csv("your_data.csv")
df["outcome_group"] = df["', y_col, '"].map({0: "No event", 1: "Event"})

# 2. Create violin plot
fig, ax = plt.subplots(figsize=(8, 5))
sns.violinplot(
    data=df,
    x="outcome_group",
    y="', p_col, '",
    palette=["', pri, '", "', sec, '"],
    alpha=0.65,
    cut=0,
    inner="quartile",
    ax=ax
)

ax.set_xlabel("Observed outcome", fontsize=', fs, ')
ax.set_ylabel("Estimated risk", fontsize=', fs, ')
ax.set_ylim(-0.02, 1.02)
ax.yaxis.set_major_formatter(plt.FuncFormatter(lambda y, _: f"{y*100:.0f}%"))
ax.spines["top"].set_visible(False)
ax.spines["right"].set_visible(False)
plt.tight_layout()
plt.show()
'      )
    } else if (plot_id == "classification") {
      title <- "Sensitivity & Specificity Across Thresholds"
      r_code <- paste0(
'library(ggplot2)
library(dplyr)
library(tidyr)
library(scales)

# 1. Compute sensitivity & specificity across thresholds
# df <- read.csv("your_data.csv")
thresholds <- seq(0.01, 0.99, by = 0.01)
y <- df[["', y_col, '"]]
p <- df[["', p_col, '"]]
n_events <- sum(y == 1)
n_non_events <- sum(y == 0)

perf <- lapply(thresholds, function(th) {
  pred_pos <- p >= th
  sens <- if (n_events > 0) sum(pred_pos & y == 1) / n_events else NA_real_
  spec <- if (n_non_events > 0) sum(!pred_pos & y == 0) / n_non_events else NA_real_
  data.frame(threshold = th, Sensitivity = sens, Specificity = spec)
})
perf_df <- bind_rows(perf) %>%
  pivot_longer(cols = c(Sensitivity, Specificity), names_to = "Metric", values_to = "Value")

# 2. Generate plot
p_plot <- ggplot(perf_df, aes(x = threshold, y = Value, colour = Metric, linetype = Metric)) +
  geom_line(linewidth = 1.1) +
  scale_x_continuous(limits = c(0, 1), labels = scales::label_percent()) +
  scale_y_continuous(limits = c(0, 1), labels = scales::label_percent()) +
  labs(
    x = "Decision threshold probability",
    y = "Metric value",
    colour = "Metric",
    linetype = "Metric"
  ) +
  theme_classic(base_size = ', fs, ') +
  scale_color_manual(values = c("', pri, '", "', sec, '")) +
  theme(legend.position = "top")

print(p_plot)
'      )
      py_code <- paste0(
'import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

# 1. Compute sensitivity & specificity across thresholds
# df = pd.read_csv("your_data.csv")
thresholds = np.linspace(0.01, 0.99, 99)
y = df["', y_col, '"].to_numpy()
p = df["', p_col, '"].to_numpy()
n_events = (y == 1).sum()
n_non_events = (y == 0).sum()

sens = [((p >= th) & (y == 1)).sum() / n_events for th in thresholds]
spec = [((p < th) & (y == 0)).sum() / n_non_events for th in thresholds]

# 2. Generate plot
fig, ax = plt.subplots(figsize=(8, 5))
ax.plot(thresholds, sens, label="Sensitivity", color="', pri, '", linewidth=2, linestyle="-")
ax.plot(thresholds, spec, label="Specificity", color="', sec, '", linewidth=2, linestyle="--")

ax.set_xlabel("Decision threshold probability", fontsize=', fs, ')
ax.set_ylabel("Metric value", fontsize=', fs, ')
ax.set_xlim(0, 1)
ax.set_ylim(0, 1)
ax.xaxis.set_major_formatter(plt.FuncFormatter(lambda y, _: f"{y*100:.0f}%"))
ax.yaxis.set_major_formatter(plt.FuncFormatter(lambda y, _: f"{y*100:.0f}%"))
ax.legend(title="Metric", loc="center right", frameon=False)
ax.spines["top"].set_visible(False)
ax.spines["right"].set_visible(False)
plt.tight_layout()
plt.show()
'      )
    } else if (plot_id == "calibration") {
      title <- "Flexible Calibration Curve"
      smooth_lbl <- if (smoother == "loess") "Flexible calibration (LOESS)" else "Flexible calibration (RCS)"
      r_scale_chunk <- if (scale_99) {
        '# 2. Scale coordinates to 99th percentile of risk
q99 <- as.numeric(quantile(p_vec, 0.99, na.rm = TRUE))
max_val <- min(1, max(0.05, ceiling(q99 * 100) / 100))'
      } else {
        '# 2. Full 0-1 coordinate limits
max_val <- 1'
      }
      r_code <- paste0(
'library(CalibrationCurves)
library(ggplot2)
library(scales)

# 1. Load data
# df <- read.csv("your_data.csv")
p_vec <- df[["', p_col, '"]]
y_vec <- df[["', y_col, '"]]

', r_scale_chunk, '

# 3. Fit flexible calibration curve (CalibrationCurves)
cal_obj <- CalibrationCurves::valProbggplot(
  p = p_vec,
  y = y_vec,
  smooth = "', smoother, '",
  nr.knots = 4,
  riskdist = FALSE,
  logistic.cal = FALSE,
  dostats = FALSE,
  xlab = "Estimated risk",
  ylab = "Observed proportion"
)

raw_df <- cal_obj$CalibrationCurves[[1]]
curve_data <- data.frame(
  x = raw_df$x,
  xbeta = if ("xbeta" %in% names(raw_df)) raw_df$xbeta else raw_df$y,
  lower = if ("lower" %in% names(raw_df)) raw_df$lower else raw_df$ymin,
  upper = if ("upper" %in% names(raw_df)) raw_df$upper else raw_df$ymax
)
ideal_data <- data.frame(x = c(0, max_val), y = c(0, max_val))
smooth_label <- "', smooth_lbl, '"

# 4. Generate clean manuscript-style calibration plot
p_cal <- ggplot(curve_data, aes(x = x)) +
  geom_ribbon(aes(ymin = pmax(0, lower), ymax = pmin(1, upper), fill = "95% CI"), alpha = 0.22) +
  geom_line(data = ideal_data, aes(x = x, y = y, color = "Ideal"), linetype = "solid", linewidth = 0.65) +
  geom_line(aes(y = xbeta, color = smooth_label), linewidth = 0.75) +
  scale_color_manual(
    name = NULL,
    values = c("Ideal" = "red", "', smooth_lbl, '" = "', pri, '"),
    breaks = c("Ideal", "', smooth_lbl, '")
  ) +
  scale_fill_manual(
    name = NULL,
    values = c("95% CI" = "', pri, '")
  ) +
  guides(
    color = guide_legend(order = 1, override.aes = list(linewidth = 0.65)),
    fill = guide_legend(order = 2, override.aes = list(alpha = 0.3))
  ) +
  coord_cartesian(xlim = c(0, max_val), ylim = c(0, max_val), expand = FALSE) +
  scale_x_continuous(
    breaks = seq(0, 1, by = if (max_val <= 0.4) 0.1 else 0.2),
    labels = scales::label_number(accuracy = 0.01)
  ) +
  scale_y_continuous(
    breaks = seq(0, 1, by = if (max_val <= 0.4) 0.1 else 0.2),
    labels = scales::label_number(accuracy = 0.01)
  ) +
  labs(
    x = "Estimated risk",
    y = "Observed proportion"
  ) +
  theme_classic(base_size = ', fs, ') +
  theme(
    axis.title = element_text(size = ', fs, '),
    axis.text = element_text(size = round(', fs, ' * 0.88)),
    legend.position = c(0.04, 0.96),
    legend.justification = c(0, 1),
    legend.text = element_text(size = round(', fs, ' * 0.8)),
    legend.background = element_rect(fill = alpha("white", 0.8), color = NA),
    legend.margin = margin(t = 2, r = 3, b = 2, l = 3),
    legend.key.size = unit(0.35, "cm"),
    legend.spacing.y = unit(0.04, "cm"),
    aspect.ratio = 1
  )

print(p_cal)
'      )
      py_scale_chunk <- if (scale_99) {
        '# 2. Scale coordinates to 99th percentile of risk
max_val = min(1.0, max(0.05, float(np.ceil(np.percentile(p, 99) * 100) / 100)))'
      } else {
        '# 2. Full 0-1 coordinate limits
max_val = 1.0'
      }
      py_code <- paste0(
'import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from statsmodels.nonparametric.smoothers_lowess import lowess

# 1. Load data
# df = pd.read_csv("your_data.csv")
p = df["', p_col, '"].to_numpy()
y = df["', y_col, '"].to_numpy()

', py_scale_chunk, '

# 3. Fit smooth curve (LOESS)
order = np.argsort(p)
p_sort = p[order]
y_sort = y[order]
smoothed = lowess(y_sort, p_sort, frac=0.67, it=0)
p_eval = smoothed[:, 0]
y_eval = smoothed[:, 1]
res = y_sort - y_eval
sigma = np.std(res)
ci_band = 1.96 * sigma / np.sqrt(len(p)) * 2

# 4. Generate clean manuscript-style calibration plot
fig, ax = plt.subplots(figsize=(6, 6))
ax.plot([0, max_val], [0, max_val], color="red", linestyle="-", linewidth=1.2, label="Ideal")
ax.fill_between(p_eval, np.clip(y_eval - ci_band, 0, 1), np.clip(y_eval + ci_band, 0, 1), color="', pri, '", alpha=0.22, label="95% CI")
ax.plot(p_eval, y_eval, color="', pri, '", linewidth=1.5, label="', smooth_lbl, '")

ax.set_xlim(0, max_val)
ax.set_ylim(0, max_val)
step = 0.1 if max_val <= 0.4 else 0.2
ticks = np.arange(0, max_val + 1e-5, step)
ax.set_xticks(ticks)
ax.set_yticks(ticks)
ax.xaxis.set_major_formatter(plt.FuncFormatter(lambda v, _: f"{v:.2f}"))
ax.yaxis.set_major_formatter(plt.FuncFormatter(lambda v, _: f"{v:.2f}"))
ax.set_xlabel("Estimated risk", fontsize=', fs, ')
ax.set_ylabel("Observed proportion", fontsize=', fs, ')
ax.legend(loc="upper left", frameon=True, facecolor="white", edgecolor="none", framealpha=0.8, fontsize=', fs_py, ')
ax.spines["top"].set_visible(False)
ax.spines["right"].set_visible(False)
ax.set_box_aspect(1)
plt.tight_layout()
plt.show()
'      )
    } else if (plot_id == "dca") {
      title <- "Decision Curve Analysis"
      r_code <- paste0(
'library(dcurves)
library(ggplot2)

# 1. Compute Decision Curve Analysis
# df <- read.csv("your_data.csv")
dca_res <- dca(
  as.formula(paste("', y_col, ' ~ ', p_col, '")),
  data = df,
  thresholds = seq(0.01, 0.99, by = 0.01)
)

# 2. Generate plot
p_dca <- plot(dca_res, smooth = TRUE) +
  labs(x = "Threshold probability", y = "Net benefit") +
  theme_classic(base_size = ', fs, ') +
  scale_color_manual(values = c("#F8766D", "#00BA38", "', pri, '")) +
  theme(
    legend.position = c(0.96, 0.96),
    legend.justification = c(1, 1),
    legend.title = element_blank(),
    legend.background = element_rect(fill = alpha("white", 0.85), color = NA)
  )

print(p_dca)
'      )
      py_code <- paste0(
'import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from statsmodels.nonparametric.smoothers_lowess import lowess

# 1. Decision Curve Analysis calculation
# df = pd.read_csv("your_data.csv")
y = df["', y_col, '"].to_numpy()
p = df["', p_col, '"].to_numpy()
n = len(y)
prev = y.mean()

thresholds = np.linspace(0.01, 0.99, 99)
nb_model = []
nb_all = []
nb_none = [0.0] * len(thresholds)

for th in thresholds:
    w = th / (1 - th)
    tp = ((p >= th) & (y == 1)).sum()
    fp = ((p >= th) & (y == 0)).sum()
    nb_model.append((tp - fp * w) / n)
    nb_all.append(prev - (1 - prev) * w)

nb_model_smooth = lowess(nb_model, thresholds, frac=0.2, it=0, return_sorted=False)

# 2. Generate plot
fig, ax = plt.subplots(figsize=(8, 5))
ax.plot(thresholds, nb_all, label="Treat All", color="#F8766D", linewidth=1.5)
ax.plot(thresholds, nb_none, label="Treat None", color="#00BA38", linewidth=1.5)
ax.plot(thresholds, nb_model_smooth, label="Model", color="', pri, '", linewidth=2)

ax.set_xlim(0, max(thresholds))
ax.set_ylim(-0.05, max(max(nb_model), prev) * 1.1)
ax.set_xlabel("Threshold probability", fontsize=', fs, ')
ax.set_ylabel("Net benefit", fontsize=', fs, ')
ax.xaxis.set_major_formatter(plt.FuncFormatter(lambda y, _: f"{y*100:.0f}%"))
ax.legend(loc="upper right", frameon=False, fontsize=', fs_py, ')
ax.spines["top"].set_visible(False)
ax.spines["right"].set_visible(False)
plt.tight_layout()
plt.show()
'      )
    }
    
    list(title = title, r_code = r_code, py_code = py_code)
  }
  
  show_plot_code_modal <- function(plot_id) {
    info <- generate_plot_code(plot_id)
    r_id <- paste0("code_r_", plot_id)
    py_id <- paste0("code_py_", plot_id)
    
    # Attempt direct clipboard copy for instant paste readiness
    session$sendCustomMessage("copy_code_direct", info$r_code)
    
    showModal(
      modalDialog(
        title = div(
          class = "d-flex justify-content-between align-items-center w-100",
          div(
            tags$span(class = "fw-bold", icon("code", class = "text-primary me-2"), paste0("Code to Generate: ", info$title)),
            tags$div(class = "text-muted small fw-normal mt-1", "Reproducible code. Originally generated in R and translated using generative AI under supervision to Python; improvements to the Python and R code are welcomed.")
          )
        ),
        size = "xl",
        easyClose = TRUE,
        footer = modalButton("Close"),
        tabsetPanel(
          id = paste0("tabset_code_", plot_id),
          tabPanel(
            title = tagList(icon("r-project", class = "text-primary me-1"), "R (ggplot2)"),
            div(
              class = "mt-3",
              div(
                class = "d-flex justify-content-between align-items-center mb-2",
                tags$span(class = "text-muted small", "Executable reproduction script in R"),
                tags$button(
                  class = "btn btn-sm btn-outline-secondary",
                  type = "button",
                  onclick = sprintf("copyCodeToClipboard('%s', this);", r_id),
                  icon("copy", class = "me-1"), "Copy R Code"
                )
              ),
              tags$pre(
                class = "code-modal-pre",
                tags$code(id = r_id, info$r_code)
              )
            )
          ),
          tabPanel(
            title = tagList(icon("python", class = "text-warning me-1"), "Python (matplotlib)"),
            div(
              class = "mt-3",
              div(
                class = "alert alert-light border py-1 px-2 small text-muted mb-2",
                icon("robot", class = "me-1"),
                " This code was generated in R and translated using generative AI under supervision to Python. We welcome improvements into the Python and R code."
              ),
              div(
                class = "d-flex justify-content-between align-items-center mb-2",
                tags$span(class = "text-muted small", "Executable reproduction script in Python"),
                tags$button(
                  class = "btn btn-sm btn-outline-secondary",
                  type = "button",
                  onclick = sprintf("copyCodeToClipboard('%s', this);", py_id),
                  icon("copy", class = "me-1"), "Copy Python Code"
                )
              ),
              tags$pre(
                class = "code-modal-pre",
                tags$code(id = py_id, info$py_code)
              )
            )
          )
        )
      )
    )
  }
  
  observeEvent(input$btn_code_eda_sampsize, { show_plot_code_modal("eda_sampsize") })
  observeEvent(input$btn_code_eda_outcome, { show_plot_code_modal("eda_outcome") })
  observeEvent(input$btn_code_eda_risk, { show_plot_code_modal("eda_risk") })
  observeEvent(input$btn_code_eda_pred, { show_plot_code_modal("eda_predictors") })
  observeEvent(input$btn_code_hist, { show_plot_code_modal("risk_hist") })
  observeEvent(input$btn_code_violin, { show_plot_code_modal("risk_violin") })
  observeEvent(input$btn_code_class, { show_plot_code_modal("classification") })
  observeEvent(input$btn_code_cal, { show_plot_code_modal("calibration") })
  observeEvent(input$btn_code_dca, { show_plot_code_modal("dca") })
}

# ==============================================================================
# Launch Application
# ==============================================================================
shinyApp(ui = ui, server = server)
