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
})

# Optional synthpop for synthetic data generation
has_synthpop <- requireNamespace("synthpop", quietly = TRUE)

# Increase file upload size limit to 50MB
options(shiny.maxRequestSize = 50 * 1024^2)

# Plot colors aligned with template (template_validation_workflow.qmd)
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
    "CPM Validation Suite"
  ),
  
  # Sidebar (displayed on all analysis tabs, hidden on Getting Started)
  sidebar = sidebar(
    id = "app_sidebar",
    width = 330,
    open = "always",
    
    div(
      class = "mb-3",
      tags$h6(class = "fw-bold text-dark mb-1", icon("database", class = "text-muted me-1"), " Step 1: Select Data"),
      tags$p(class = "text-muted small mb-2", "Upload a CSV with outcomes and risks, or test with sample data:"),
      fileInput(
        "file_upload",
        label = NULL,
        accept = c(".csv", ".tsv", ".txt", ".rds"),
        buttonLabel = "Browse...",
        placeholder = "Upload CSV / RDS"
      ),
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
          value = "10, 20, 30"
        ),
        helpText("Decision thresholds for the summary table."),
        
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
        icon("robot"),
        " This app was generated using generative AI."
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
      "))
    ),
    conditionalPanel(
      condition = "input.main_nav != 'tab_data'",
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
            # Left: Data source import controls
            div(
              tags$label(class = "form-label fw-semibold small mb-1", "Upload Dataset (CSV, TSV, or RDS):"),
              fileInput(
                "tab_file_upload",
                label = NULL,
                accept = c(".csv", ".tsv", ".txt", ".rds"),
                buttonLabel = "Browse...",
                placeholder = "Upload CSV / RDS"
              ),
              div(
                class = "d-flex gap-2",
                actionButton(
                  "tab_btn_load_demo",
                  "Load Example Cohort (GUSTO-I)",
                  icon = icon("table"),
                  class = "btn btn-outline-secondary btn-sm shadow-none flex-grow-1"
                )
              ),
              tags$p(class = "text-muted small mt-2 mb-0",
                     "Upload validation data with observed outcomes and model-predicted risks, or test the suite with the pre-loaded example cohort.")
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
      
      # 3. Exploratory Distribution Visualizations
      layout_column_wrap(
        width = 1/2,
        card(
          class = "shadow-none border mb-3",
          card_header(
            tags$span(class = "fw-semibold text-truncate", icon("chart-pie", class = "text-muted me-1"), " Observed Outcome Distribution")
          ),
          card_body(
            plotOutput("plot_eda_outcome", height = "280px")
          )
        ),
        card(
          class = "shadow-none border mb-3",
          card_header(
            tags$span(class = "fw-semibold text-truncate", icon("chart-bar", class = "text-muted me-1"), " Estimated Risk Distribution")
          ),
          card_body(
            plotOutput("plot_eda_risk", height = "280px")
          )
        )
      ),
      
      # 4. Interactive Dataset Preview Table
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
      
      # 5. Methodological Reference Accordion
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
              tags$li(tags$strong("Estimated Risk (0 to 1): "), "The model-predicted probability strictly between 0.0 and 1.0.")
            ),
            tags$h6(class = "fw-bold text-dark mt-3 mb-1", "Evaluation Framework (Van Calster et al., 2025)"),
            tags$p("A comprehensive evaluation of a binary clinical prediction model assesses:"),
            tags$ol(
              tags$li(tags$strong("Discrimination: "), "Ability to differentiate events from non-events, quantified by the concordance index (AUROC) and classification curves across decision thresholds."),
              tags$li(tags$strong("Calibration: "), "Agreement between predicted probabilities and observed proportions, assessed via Calibration intercept (CAL INT), Calibration slope, O/E ratio, and flexible calibration curves (restricted cubic splines or LOESS) scaled to the 99th percentile."),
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
        p(class = "text-muted small", "Download the consolidated performance results:"),
        downloadButton("dl_perf_csv", "Download CSV", class = "btn-outline-secondary btn-sm w-100 mb-2"),
        downloadButton("dl_perf_html", "Download HTML", class = "btn-outline-secondary btn-sm w-100 mb-3"),
        tags$hr(),
        tags$h6(class = "fw-bold text-dark", "Methodological Notes"),
        tags$div(
          class = "small text-muted",
          tags$p(
            tags$strong("CAL INT vs O/E:"),
            " exp(intercept) is the conditional odds ratio given the linear predictor; the O/E ratio is the unconditional event ratio."
          ),
          tags$p(
            tags$strong("Net Benefit CIs:"),
            " 95% confidence intervals are intentionally omitted for net benefit per Vickers et al. (2023) recommendations."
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
              tags$span(class = "fw-semibold text-truncate", "Mirrored Risk Histogram"),
              downloadButton("dl_plot_hist", "PNG", class = "btn-sm btn-outline-secondary plot-dl-btn"))
        ),
        card_body(
          plotOutput("plot_risk_histogram", height = "400px"),
          p(class = "text-muted small mt-2",
            "Mirrored count histogram on a shared axis: outcome 0 (non-events) bars extend upward; outcome 1 (events) bars extend downward.")
        )
      ),
      card(
        card_header(
          div(class = "d-flex justify-content-between align-items-center",
              tags$span(class = "fw-semibold text-truncate", "Violin Distribution Plot"),
              downloadButton("dl_plot_violin", "PNG", class = "btn-sm btn-outline-secondary plot-dl-btn"))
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
            downloadButton("dl_plot_class", "PNG", class = "btn-sm btn-outline-secondary plot-dl-btn"))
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
          " Flexible calibration plot produced via ", tags$code("CalibrationCurves::valProbggplot"),
          ". The diagonal grey line indicates perfect calibration. Spikes below indicate the distribution of estimated risks by outcome. Coordinates are scaled to the 99th percentile of estimated risks (square aspect ratio). Numerical metrics (CAL INT, slope, c-statistic) can be displayed directly on the plot via the 'Show Metrics' button above without regenerating the curve."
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
              downloadButton("dl_plot_dca", "PNG", class = "btn-sm btn-outline-secondary plot-dl-btn"))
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
          numericInput("syn_seed", "Random seed:", value = 12345),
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
      card_header(tags$span(class = "fw-semibold text-truncate", "Export Reproducibility Bundle")),
      card_body(
        p("Download a complete ZIP package containing analysis-ready data, performance tables (CSV and HTML), publication-ready high-resolution figures in all formats (PNG, PDF, SVG, TIFF at 300 DPI), and an R reproduction script."),
        div(
          class = "d-flex gap-2 flex-wrap mb-3",
          tags$span(class = "badge bg-secondary-subtle text-secondary border", icon("file-image"), " PNG (300 DPI)"),
          tags$span(class = "badge bg-secondary-subtle text-secondary border", icon("file-pdf"), " PDF (Vector)"),
          tags$span(class = "badge bg-secondary-subtle text-secondary border", icon("bezier-curve"), " SVG (Vector)"),
          tags$span(class = "badge bg-secondary-subtle text-secondary border", icon("image"), " TIFF (LZW lossless)")
        ),
        p(class = "text-muted small mb-3",
          "Figures included across all 4 formats: Mirrored risk histogram, violin distribution, sensitivity & specificity curves, square calibration curve (99th percentile scaled), and decision curves. (ROC curve is excluded in adherence to TRIPOD+AI & Van Calster et al., 2025 guidelines)."),
        downloadButton("dl_bundle_zip", "Download validation_reproducible.zip (All Formats)", class = "btn-success btn-lg mb-0", icon = icon("file-zipper"))
      )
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
      data_source_name("Example validation dataset (N = 2,000)")
    } else if (file.exists(full_path)) {
      df <- read.csv(full_path, stringsAsFactors = FALSE)
      if (nrow(df) > 2000) {
        set.seed(20261008)
        df <- df[sample(nrow(df), 2000), ]
      }
      loaded_data(df)
      data_source_name("Example validation dataset (subsample N = 2,000)")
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
  observeEvent(input$tab_btn_load_demo, { load_demo_data() })
  
  # Initialize with demo dataset on launch
  observe({
    if (is.null(loaded_data())) {
      load_demo_data()
    }
  })
  
  # Helper for file upload processing (caps at 2,000 rows to ensure online responsiveness)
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
      if (nrow(df) > 2000) {
        orig_n <- nrow(df)
        set.seed(20261008)
        df <- df[sample(orig_n, 2000), ]
        showNotification(
          paste0("Uploaded dataset contained ", format(orig_n, big.mark = ","), 
                 " rows. A representative subsample of 2,000 rows was loaded to optimize online performance."),
          type = "warning",
          duration = 8
        )
      }
      loaded_data(df)
      data_source_name(file_info$name)
    }
  }
  
  observeEvent(input$file_upload, { handle_file_upload(input$file_upload) })
  observeEvent(input$tab_file_upload, { handle_file_upload(input$tab_file_upload) })
  
  # Update column selectors dynamically upon new data
  observe({
    df <- loaded_data()
    req(df)
    cols <- names(df)
    
    # Auto-detect outcome
    outcome_guess <- find_col_match(cols, c("outcome", "y", "status", "event", "target", "label", "class"))
    if (is.null(outcome_guess)) outcome_guess <- cols[1]
    
    # Auto-detect predicted risk
    prob_guess <- find_col_match(cols, c("predicted_prob", "prob", "risk", "p", "prediction", "pred", "score"))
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
    if (nzchar(input$tab_col_outcome) && input$tab_col_outcome != input$col_outcome) {
      updateSelectInput(session, "col_outcome", selected = input$tab_col_outcome)
    }
  }, ignoreInit = TRUE)
  
  observeEvent(input$col_outcome, {
    if (nzchar(input$col_outcome) && input$col_outcome != input$tab_col_outcome) {
      updateSelectInput(session, "tab_col_outcome", selected = input$col_outcome)
    }
  }, ignoreInit = TRUE)
  
  observeEvent(input$tab_col_prob, {
    if (nzchar(input$tab_col_prob) && input$tab_col_prob != input$col_prob) {
      updateSelectInput(session, "col_prob", selected = input$tab_col_prob)
    }
  }, ignoreInit = TRUE)
  
  observeEvent(input$col_prob, {
    if (nzchar(input$col_prob) && input$col_prob != input$tab_col_prob) {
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
      tags$div(class = "badge bg-warning text-dark w-100 p-2", "No dataset loaded. Upload a CSV or load demo data.")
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
    raw_y <- raw_y[complete_idx]
    raw_p <- raw_p[complete_idx]
    
    # Validate outcome binary
    unique_y <- sort(unique(raw_y))
    shiny::validate(
      shiny::need(
        length(unique_y) == 2,
        paste0("Outcome column must be binary (have exactly 2 unique levels). Found: ", paste(unique_y, collapse = ", "))
      )
    )
    
    # Coerce to 0 / 1
    if (!all(unique_y %in% c(0, 1))) {
      y <- as.numeric(factor(raw_y)) - 1
    } else {
      y <- as.numeric(raw_y)
    }
    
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
      class = "small text-muted mt-2",
      if (n_excluded > 0) p(icon("triangle-exclamation"), paste0(" Excluded ", n_excluded, " missing rows.")),
      if (bounded_count > 0) p(icon("circle-info"), paste0(" Bounded ", bounded_count, " probabilities at limits [1e-4, 1-1e-4]."))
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
    
    tags$div(
      class = "alert alert-success py-1 px-2 small mb-0 mt-2",
      icon("circle-check", class = "me-1"),
      tags$strong("Columns validated: "),
      sprintf("%s complete cases (%s events, %.1f%%). ", format(n_used, big.mark = ","), format(ev_n, big.mark = ","), ev_rt * 100),
      if (n_excl > 0) sprintf("(%s excluded rows with missing/invalid values).", format(n_excl, big.mark = ",")) else "No missing values."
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
    
    p_vec <- cd$predicted_prob
    p_q99 <- as.numeric(stats::quantile(p_vec, 0.99, na.rm = TRUE))
    p_mean <- mean(p_vec, na.rm = TRUE)
    
    ggplot(data.frame(prob = p_vec), aes(x = prob)) +
      geom_histogram(bins = 35, fill = pri, alpha = 0.65, colour = "white") +
      geom_vline(xintercept = p_mean, linetype = "dotted", color = "#1E293B", linewidth = 1.0) +
      geom_vline(xintercept = p_q99, linetype = "dashed", color = "#DC2626", linewidth = 1.0) +
      annotate("text", x = p_mean, y = Inf, label = paste0(" Mean: ", round(p_mean, 3)),
               vjust = 2.2, hjust = -0.05, color = "#1E293B", fontface = "bold", size = round(fs * 0.26, 1)) +
      annotate("text", x = p_q99, y = Inf, label = paste0(" 99th pct: ", round(p_q99, 3)),
               vjust = 3.8, hjust = -0.05, color = "#DC2626", fontface = "bold", size = round(fs * 0.26, 1)) +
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
    
    # 1. Discrimination (AUROC + DeLong CI)
    roc_obj <- pROC::roc(y, p, quiet = TRUE)
    auroc <- as.numeric(pROC::auc(roc_obj))
    auroc_ci <- as.numeric(pROC::ci.auc(roc_obj, method = "delong"))
    
    # 2. Calibration
    # Intercept (CITL)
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
  
  # Reactive dataframe of consolidated performance results
  perf_df <- reactive({
    res <- results()
    dca_res <- res$dca_results
    d <- if (!is.null(input$digits)) input$digits else 3
    
    # Parse requested thresholds from text input
    req_thresholds <- suppressWarnings({
      tbl_thresh_input <- if (!is.null(input$tbl_thresholds)) input$tbl_thresholds else "10, 20, 30"
      raw <- unlist(strsplit(tbl_thresh_input, "[,;\\s]+"))
      raw <- raw[nzchar(raw)]
      as.numeric(raw) / 100
    })
    req_thresholds <- req_thresholds[!is.na(req_thresholds) & req_thresholds > 0 & req_thresholds < 1]
    if (length(req_thresholds) == 0) req_thresholds <- c(0.10, 0.20, 0.30)
    
    # Extract net benefit at selected thresholds
    dca_tbl <- as_tibble(dca_res) |>
      filter(variable == "predicted_prob")
    
    nb_rows <- lapply(req_thresholds, function(th) {
      idx <- which.min(abs(dca_tbl$threshold - th))
      val <- if (length(idx) > 0) dca_tbl$net_benefit[idx] else NA_real_
      data.frame(
        category = "Clinical utility",
        measure = paste0("Net benefit (threshold = ", sprintf("%.0f%%", th * 100), ")"),
        estimate = val,
        lower_95 = NA_real_,
        upper_95 = NA_real_
      )
    })
    clinical_df <- do.call(rbind, nb_rows)
    
    disc_df <- data.frame(
      category = "Discrimination",
      measure = "AUROC (c-statistic)",
      estimate = res$auroc,
      lower_95 = res$auroc_ci[1],
      upper_95 = res$auroc_ci[3]
    )
    
    cal_df <- data.frame(
      category = "Calibration",
      measure = c("Calibration intercept (CAL INT)", "Calibration slope", "O/E ratio"),
      estimate = c(res$citl_est, res$slope_est, res$oe_ratio),
      lower_95 = c(res$citl_ci[1], res$slope_ci[1], res$oe_ci[1]),
      upper_95 = c(res$citl_ci[2], res$slope_ci[2], res$oe_ci[2])
    )
    
    bind_rows(disc_df, cal_df, clinical_df)
  })
  
  # Build GT table
  build_gt_table <- reactive({
    df <- perf_df()
    d <- input$digits
    
    gt(df, groupname_col = "category") |>
      sub_missing(missing_text = "—") |>
      opt_row_striping() |>
      fmt_number(columns = c(estimate, lower_95, upper_95), decimals = d) |>
      cols_label(
        measure = "Measure",
        estimate = "Estimate",
        lower_95 = "Lower 95% CI",
        upper_95 = "Upper 95% CI"
      ) |>
      tab_options(
        table.font.size = px(13),
        table.border.top.width = px(2),
        table.border.top.color = if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY,
        table.border.bottom.width = px(2),
        table.border.bottom.color = if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY,
        row_group.font.weight = "600",
        row_group.background.color = "#F8FAFC"
      ) |>
      tab_source_note(
        source_note = "Note: 95% confidence intervals for net benefit are omitted following methodological recommendations (Vickers et al., 2023)."
      )
  })
  
  output$perf_table_gt <- render_gt({
    build_gt_table()
  })
  
  # Table downloads
  output$dl_perf_csv <- downloadHandler(
    filename = function() "performance_results.csv",
    content = function(file) {
      write.csv(perf_df(), file, row.names = FALSE)
    }
  )
  
  output$dl_perf_html <- downloadHandler(
    filename = function() "performance_results.html",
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
  
  # Plot: Mirrored Risk Count Histogram
  plot_risk_hist_reactive <- reactive({
    data <- clean_data()
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    sec <- if (!is.null(input$col_secondary)) input$col_secondary else DEFAULT_SECONDARY
    fs <- current_font_size()
    
    hist_data <- data |>
      mutate(
        outcome_group = factor(outcome, levels = c(0, 1), labels = c("No event", "Event")),
        risk_bin = cut(
          predicted_prob,
          breaks = seq(0, 1, by = 0.05),
          labels = FALSE,
          include.lowest = TRUE,
          right = FALSE
        ),
        bin_midpoint = (risk_bin - 0.5) * 0.05
      ) |>
      count(outcome_group, bin_midpoint, name = "count") |>
      mutate(count = if_else(outcome_group == "Event", -count, count))
    
    max_pos <- max(hist_data$count, 1)
    max_neg <- abs(min(hist_data$count, -1))
    
    ggplot(hist_data, aes(bin_midpoint, count, fill = outcome_group, colour = outcome_group)) +
      geom_col(width = 0.05, alpha = 0.35, linewidth = 0.8) +
      geom_hline(yintercept = 0, colour = "grey25") +
      scale_x_continuous(limits = c(0, 1), labels = scales::label_percent()) +
      scale_y_continuous(
        limits = c(-max_neg * 1.05, max_pos * 1.05),
        labels = function(x) abs(x),
        expand = expansion(mult = 0.02)
      ) +
      labs(
        x = "Estimated risk",
        y = "Count (No event above, Event below)",
        fill = "Observed outcome",
        colour = "Observed outcome"
      ) +
      theme_classic(base_size = fs) +
      scale_color_manual(values = c(pri, sec)) +
      scale_fill_manual(values = c(pri, sec)) +
      theme(legend.position = "top")
  })
  
  output$plot_risk_histogram <- renderPlot({
    plot_risk_hist_reactive()
  })
  
  output$dl_plot_hist <- downloadHandler(
    filename = function() paste0("risk_distribution_histogram.", current_plot_format()),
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
  
  # Plot: ROC Curve
  plot_roc_reactive <- reactive({
    res <- results()
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    d <- if (!is.null(input$digits)) input$digits else 3
    fs <- current_font_size()
    
    roc_obj <- res$roc_obj
    roc_df <- data.frame(
      fpr = 1 - roc_obj$specificities,
      tpr = roc_obj$sensitivities
    )
    
    ggplot(roc_df, aes(x = fpr, y = tpr)) +
      geom_area(fill = pri, alpha = 0.15) +
      geom_line(colour = pri, linewidth = 1.2) +
      geom_abline(slope = 1, intercept = 0, linetype = "dashed", colour = "grey50") +
      scale_x_continuous(limits = c(0, 1), labels = scales::label_percent()) +
      scale_y_continuous(limits = c(0, 1), labels = scales::label_percent()) +
      labs(
        x = "False positive rate (1 - Specificity)",
        y = "True positive rate (Sensitivity)"
      ) +
      annotate(
        "label",
        x = 0.65, y = 0.25,
        label = paste0("AUROC = ", round(res$auroc, d), "\n95% CI: [", round(res$auroc_ci[1], d), ", ", round(res$auroc_ci[3], d), "]"),
        fill = "white", color = "black", size = round(fs * 0.3, 1)
      ) +
      theme_classic(base_size = fs)
  })
  
  output$plot_roc_curve <- renderPlot({
    plot_roc_reactive()
  })
  
  output$dl_plot_roc <- downloadHandler(
    filename = function() paste0("roc_curve.", current_plot_format()),
    content = function(file) {
      save_plot_custom(file, plot = plot_roc_reactive(), width = 8, height = 5, format = current_plot_format())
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
  
  # Plot: Flexible Calibration Plot (CalibrationCurves) - does NOT regenerate on metrics toggle
  plot_cal_reactive <- reactive({
    data <- clean_data()
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    smoother <- if (!is.null(input$cal_smoother)) input$cal_smoother else "loess"
    scale_99 <- if (!is.null(input$cal_scale_99)) input$cal_scale_99 else TRUE
    fs <- current_font_size()
    
    p_vec <- data$predicted_prob
    y_vec <- data$outcome
    
    if (scale_99) {
      q99 <- as.numeric(stats::quantile(p_vec, 0.99, na.rm = TRUE))
      max_val <- min(1, max(0.05, ceiling(q99 * 100) / 100))
      
      cal_res <- CalibrationCurves::valProbggplot(
        p = p_vec,
        y = y_vec,
        smooth = smoother,
        col.smooth = pri,
        CL.smooth = "fill",
        logistic.cal = FALSE,
        xlim = c(-0.02 * max_val, max_val),
        ylim = c(-0.15 * max_val, max_val),
        line.bins = -0.05 * max_val,
        dist.label = 0.01 * max_val,
        dist.label2 = 0.04 * max_val,
        length.seg = 0.85 * max_val,
        dostats = FALSE,
        xlab = "Estimated risk",
        ylab = "Observed proportion"
      )
    } else {
      cal_res <- CalibrationCurves::valProbggplot(
        p = p_vec,
        y = y_vec,
        smooth = smoother,
        col.smooth = pri,
        CL.smooth = "fill",
        logistic.cal = FALSE,
        dostats = FALSE,
        xlab = "Estimated risk",
        ylab = "Observed proportion"
      )
    }
    
    p_cal <- cal_res$ggPlot
    
    # Rename 'CL flexible' legend entry to '95% confidence interval'
    for (i in seq_along(p_cal$scales$scales)) {
      s <- p_cal$scales$scales[[i]]
      if ("colour" %in% s$aesthetics && !is.null(s$breaks)) {
        p_cal$scales$scales[[i]]$labels <- ifelse(
          s$breaks == "CL flexible",
          "95% confidence interval",
          s$breaks
        )
      }
    }
    
    p_cal + 
      theme(
        text = element_text(family = "sans", size = fs),
        axis.text = element_text(size = round(fs * 0.88)),
        axis.title = element_text(size = fs),
        legend.text = element_text(size = round(fs * 0.85)),
        legend.title = element_text(size = fs),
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
    filename = function() paste0("calibration_plot.", current_plot_format()),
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
      scale_color_manual(values = c("#F8766D", "#00BA38", pri))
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
  
  observeEvent(input$btn_gen_synthetic, {
    if (!has_synthpop) {
      showNotification("Package 'synthpop' is not installed in the R library.", type = "error")
      return()
    }
    
    data <- clean_data()
    n_reps <- input$syn_replicates
    seed_val <- input$syn_seed
    
    withProgress(message = "Synthesizing validation dataset...", value = 0.2, {
      set.seed(seed_val)
      
      # Target metrics
      cal_fit <- glm(outcome ~ logit_prediction, data = data, family = binomial())
      roc_orig <- pROC::roc(data$outcome, data$predicted_prob, quiet = TRUE)
      target_perf <- c(
        auroc = as.numeric(pROC::auc(roc_orig)),
        citl = unname(coef(glm(outcome ~ 1, offset = logit_prediction, data = data, family = binomial()))[1]),
        slope = unname(coef(cal_fit)[2]),
        event_rate = mean(data$outcome)
      )
      
      incProgress(0.3, detail = "Fitting synthpop logreg & normrank models...")
      syn_obj <- synthpop::syn(
        data |> transmute(outcome = factor(outcome, levels = c(0, 1)), predicted_prob),
        method = c("logreg", "normrank"),
        visit.sequence = c(2, 1),
        m = n_reps,
        k = nrow(data),
        proper = TRUE,
        print.flag = FALSE,
        seed = seed_val
      )
      
      incProgress(0.3, detail = "Optimizing candidate dataset matching...")
      observed_preds <- data$predicted_prob
      
      # Clean candidate and evaluate distance
      candidates <- lapply(seq_len(n_reps), function(i) {
        cand <- syn_obj$syn[[i]] |>
          transmute(
            outcome = as.numeric(as.character(outcome)),
            predicted_prob = pmin(pmax(as.numeric(predicted_prob), EPS_PROB), 1 - EPS_PROB)
          ) |>
          mutate(logit_prediction = qlogis(predicted_prob))
        
        # Jitter duplicates
        matched <- cand$predicted_prob %in% observed_preds
        if (any(matched)) {
          cand$logit_prediction[matched] <- cand$logit_prediction[matched] + rnorm(sum(matched), sd = 0.01)
          cand$predicted_prob[matched] <- plogis(cand$logit_prediction[matched])
        }
        
        c_fit <- glm(outcome ~ logit_prediction, data = cand, family = binomial())
        c_roc <- pROC::roc(cand$outcome, cand$predicted_prob, quiet = TRUE)
        perf <- c(
          auroc = as.numeric(pROC::auc(c_roc)),
          citl = unname(coef(glm(outcome ~ 1, offset = logit_prediction, data = cand, family = binomial()))[1]),
          slope = unname(coef(c_fit)[2]),
          event_rate = mean(cand$outcome)
        )
        dist <- sum(((perf - target_perf) / c(0.02, 0.10, 0.10, 0.02))^2)
        list(data = cand, perf = perf, dist = dist)
      })
      
      best_idx <- which.min(vapply(candidates, function(c) c$dist, numeric(1)))
      best_candidate <- candidates[[best_idx]]
      
      comp_df <- data.frame(
        Measure = c("AUROC (c-statistic)", "Calibration intercept (CAL INT)", "Calibration slope", "Event rate"),
        Target_Observed = unname(target_perf),
        Synthetic = unname(best_candidate$perf)
      )
      
      synthetic_res(list(
        df = best_candidate$data,
        comparison = comp_df
      ))
      
      incProgress(0.2, detail = "Done!")
    })
  })
  
  output$synthetic_results_ui <- renderUI({
    sr <- synthetic_res()
    if (is.null(sr)) {
      tags$div(class = "text-muted small mt-3", "Click 'Generate Synthetic Data' above to create a privacy-preserving synthetic version of this validation dataset.")
    } else {
      tagList(
        tags$h6(class = "fw-bold text-success mt-4", icon("check-double"), " Synthetic Dataset Ready"),
        p(class = "small text-muted", "The candidate closest in discrimination, calibration, and outcome proportion was selected:"),
        render_gt({
          gt(sr$comparison) |>
            fmt_number(columns = c(Target_Observed, Synthetic), decimals = input$digits) |>
            cols_label(
              Target_Observed = "Observed Data",
              Synthetic = "Synthetic Data"
            ) |>
            opt_row_striping()
        }),
        downloadButton("dl_synthetic_csv", "Download synthetic_validation_data.csv", class = "btn-outline-success btn-sm mt-3")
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
    filename = function() paste0("validation_reproducible_", Sys.Date(), ".zip"),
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
      
      # 2. Tables
      perf_tab <- perf_df()
      write.csv(perf_tab, file.path(tables_dir, "performance_results.csv"), row.names = FALSE)
      gt::gtsave(build_gt_table(), file.path(tables_dir, "performance_results.html"))
      write.csv(dca_full_df(), file.path(tables_dir, "decision_curve_results.csv"), row.names = FALSE)
      
      # 3. Figures (All formats: PNG, PDF, SVG, TIFF; ROC curve omitted per guidelines)
      plots_to_save <- list(
        list(name = "risk_distribution_histogram", plot = plot_risk_hist_reactive(), w = 8, h = 5),
        list(name = "risk_distribution_violin", plot = plot_risk_violin_reactive(), w = 8, h = 5),
        list(name = "classification_plot", plot = plot_class_reactive(), w = 8, h = 5),
        list(name = "calibration_plot", plot = plot_cal_reactive(), w = 7, h = 7),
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
        "# ==============================================================================",
        "suppressPackageStartupMessages({",
        "  library(pROC)",
        "  library(CalibrationCurves)",
        "  library(dcurves)",
        "  library(ggplot2)",
        "  library(dplyr)",
        "})",
        "",
        "df <- read.csv('data/validation_predictions_used.csv')",
        "cat('Cohort sample size:', nrow(df), '\\n')",
        "cat('Observed events:', sum(df$outcome == 1), sprintf('(%.1f%%)\\n', mean(df$outcome) * 100))",
        "roc_obj <- roc(df$outcome, df$predicted_prob, quiet = TRUE)",
        "cat('AUROC:', round(as.numeric(auc(roc_obj)), 4), '\\n')",
        "cat('Reproducibility validation executed successfully.\\n')"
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
}

# ==============================================================================
# Launch Application
# ==============================================================================
shinyApp(ui = ui, server = server)
