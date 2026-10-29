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
    
    accordion(
      open = FALSE,
      accordion_panel(
        title = "Optional Settings",
        icon = icon("gear"),
        value = "settings_panel",
        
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

        /* Full-page mode for Getting Started: hide sidebar and collapse button */
        body.is-home-tab #app_sidebar,
        body.is-home-tab .collapse-toggle,
        body:has(#main_nav a.active[data-value='tab_home']) #app_sidebar,
        body:has(#main_nav a.active[data-value='tab_home']) .collapse-toggle {
          display: none !important;
          visibility: hidden !important;
          width: 0 !important;
          min-width: 0 !important;
          max-width: 0 !important;
          pointer-events: none !important;
        }

        body.is-home-tab .bslib-sidebar-layout,
        body:has(#main_nav a.active[data-value='tab_home']) .bslib-sidebar-layout {
          --_sidebar-width: 0px !important;
          grid-template-columns: 1fr !important;
        }

        body.is-home-tab .bslib-sidebar-layout > .main,
        body:has(#main_nav a.active[data-value='tab_home']) .bslib-sidebar-layout > .main {
          grid-column: 1 / -1 !important;
          width: 100% !important;
          max-width: 100% !important;
          min-width: 0 !important;
          padding: 1.25rem !important;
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
        .card-header div,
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
        function updateTabHomeView(is_home) {
          var sb = document.getElementById('app_sidebar');
          var tg = document.querySelector('.collapse-toggle');
          var layout = document.querySelector('.bslib-sidebar-layout');
          if (is_home) {
            document.body.classList.add('is-home-tab');
            if (sb) { sb.style.setProperty('display', 'none', 'important'); }
            if (tg) { tg.style.setProperty('display', 'none', 'important'); }
            if (layout) {
              layout.style.setProperty('--_sidebar-width', '0px', 'important');
              layout.style.setProperty('grid-template-columns', '1fr', 'important');
            }
          } else {
            document.body.classList.remove('is-home-tab');
            if (sb) { sb.style.removeProperty('display'); }
            if (tg) { tg.style.removeProperty('display'); }
            if (layout) {
              layout.style.removeProperty('--_sidebar-width');
              layout.style.removeProperty('grid-template-columns');
            }
          }
        }

        Shiny.addCustomMessageHandler('set_tab_home', function(is_home) {
          updateTabHomeView(is_home);
        });

        $(document).on('shown.bs.tab', 'a[data-toggle=\"tab\"], a[data-bs-toggle=\"tab\"]', function(e) {
          var targetVal = $(e.target).attr('data-value');
          updateTabHomeView(targetVal === 'tab_home');
        });

        $(document).ready(function() {
          setTimeout(function() {
            var activeTab = $('#main_nav a.active, .nav-link.active').first().attr('data-value');
            if (!activeTab || activeTab === 'tab_home') {
              updateTabHomeView(true);
            }
          }, 50);
        });
      "))
    ),
    conditionalPanel(
      condition = "input.main_nav != 'tab_home'",
      div(
        class = "kpi-ribbon-container mb-3",
        compact_kpi_card("Sample Size", "kpi_n", "users"),
        compact_kpi_card("Events / Rate", "kpi_events", "heart-pulse"),
        compact_kpi_card("AUROC [95% CI]", "kpi_auroc", "chart-area"),
        compact_kpi_card("CITL [95% CI]", "kpi_citl", "bullseye"),
        compact_kpi_card("Cal Slope [95% CI]", "kpi_slope", "ruler-combined"),
        compact_kpi_card("O/E Ratio [95% CI]", "kpi_oe", "scale-balanced")
      )
    )
  ),
  
  # ============================================================================
  # TAB 0: GETTING STARTED (Full Page Landing Guide - No Sidebar, No Topbar)
  # ============================================================================
  nav_panel(
    title = "Getting Started",
    icon = icon("compass"),
    value = "tab_home",
    div(
      class = "container py-3",
      style = "max-width: 1040px;",
      
      # Header / Banner (Clean Minimalist)
      div(
        class = "p-3 p-md-4 mb-3 rounded-3 border bg-white shadow-none",
        style = "border-color: #E2E8F0 !important;",
        div(
          class = "d-flex justify-content-between align-items-center flex-wrap gap-3",
          div(
            style = "max-width: 680px;",
            tags$span(
              class = "badge bg-light text-secondary border mb-2 px-2 py-1",
              style = "font-size: 0.75rem; font-weight: 500;",
              "Prediction Model Validation"
            ),
            tags$h2(class = "fw-bold text-dark mb-1 text-truncate", style = "letter-spacing: -0.5px; font-size: 1.65rem;",
                    "CPM Validation Suite"),
            tags$p(class = "text-muted mb-0", style = "font-size: 0.95rem; line-height: 1.5;",
                   "An interactive, reproducible workbench for the external validation of binary clinical prediction models.")
          ),
          div(
            class = "d-flex flex-column gap-2",
            actionButton(
              "btn_hero_demo",
              "Explore with Example Data",
              icon = icon("play"),
              class = "btn btn-dark btn-md fw-semibold shadow-none"
            ),
            actionButton(
              "btn_hero_upload",
              "Upload Your Dataset",
              icon = icon("upload"),
              class = "btn btn-outline-secondary btn-sm shadow-none"
            )
          )
        )
      ),

      # 1. Step-by-Step Validation Guide (FIRST THING)
      div(
        class = "card border bg-white shadow-none mb-3",
        style = "border-color: #E2E8F0 !important;",
        div(
          class = "card-body p-4",
          tags$h5(class = "fw-bold text-dark mb-3 text-truncate", icon("route", class = "text-muted me-1"), " Step-by-Step Guide"),
          
          div(
            class = "d-flex flex-column gap-3",
            
            # Step 1
            div(
              class = "d-flex gap-3 align-items-start",
              div(class = "landing-step-num", "1"),
              div(
                class = "flex-grow-1 overflow-hidden",
                tags$h6(class = "fw-bold text-dark mb-1 text-truncate", "Load Data or Example Cohort"),
                tags$p(class = "text-muted small mb-0",
                       "Click 'Explore with Example Data' to instantly evaluate a 1,000-patient external validation cohort, or switch to the Performance Table to upload your own CSV, TSV, or RDS dataset in the left sidebar.")
              )
            ),
            
            # Step 2
            div(
              class = "d-flex gap-3 align-items-start",
              div(class = "landing-step-num", "2"),
              div(
                class = "flex-grow-1 overflow-hidden",
                tags$h6(class = "fw-bold text-dark mb-1 text-truncate", "Confirm Columns & Settings"),
                tags$p(class = "text-muted small mb-0",
                       "On any analysis tab, a dedicated sidebar appears on the left. Verify the auto-detected outcome column (0/1) and predicted risk column (0-1), or select custom decision thresholds (e.g., 10%, 20%, 30%).")
              )
            ),
            
            # Step 3
            div(
              class = "d-flex gap-3 align-items-start",
              div(class = "landing-step-num", "3"),
              div(
                class = "flex-grow-1 overflow-hidden",
                tags$h6(class = "fw-bold text-dark mb-1 text-truncate", "Inspect Results Across Tabs"),
                tags$p(class = "text-muted small mb-0",
                       "Review the consolidated performance summary table containing all discrimination, calibration, and net benefit metrics. Navigate the top tabs to explore interactive plots for Risk Distribution, Discrimination, Calibration Curves, and DCA.")
              )
            ),
            
            # Step 4
            div(
              class = "d-flex gap-3 align-items-start",
              div(class = "landing-step-num", "4"),
              div(
                class = "flex-grow-1 overflow-hidden",
                tags$h6(class = "fw-bold text-dark mb-1 text-truncate", "Export Figures & Archive"),
                tags$p(class = "text-muted small mb-0",
                       "Download individual 300 DPI publication plots, CSV/HTML tables, privacy-preserving synthetic validation data (synthpop), or the complete one-click reproducibility ZIP archive.")
              )
            )
          ),
          
          tags$hr(class = "my-4", style = "border-color: #E2E8F0;"),
          
          div(
            class = "d-flex gap-3 flex-wrap justify-content-center",
            actionButton("btn_start_demo", "Load Example Data & Start", icon = icon("play"), class = "btn btn-dark shadow-none px-4 py-2"),
            actionButton("btn_start_table", "Open Performance Table", icon = icon("table-list"), class = "btn btn-outline-secondary shadow-none px-4 py-2")
          )
        )
      ),

      # 2. Required Data Format (Only 2 Columns Needed)
      div(
        class = "card border bg-white shadow-none mb-3",
        style = "border-color: #E2E8F0 !important;",
        div(
          class = "card-body p-4",
          tags$h5(class = "fw-bold text-dark mb-2 text-truncate", icon("database", class = "text-muted me-1"), " Required Data Format (2 Columns)"),
          tags$p(
            class = "text-muted mb-3",
            "The application is completely model-agnostic. You do not need to upload predictor variables or model formulas—only the validation outcomes and model-predicted risks. Your file (CSV, TSV, or RDS) needs one row per participant and two columns:"
          ),
          
          div(
            class = "row g-3 mb-3",
            div(
              class = "col-md-6",
              div(
                class = "p-3 rounded border bg-light h-100",
                style = "border-color: #E2E8F0 !important;",
                tags$h6(class = "fw-bold text-dark mb-1", icon("check-circle", class = "text-muted me-1"), " 1. Observed Binary Outcome"),
                tags$p(class = "small text-muted mb-2", "A numeric indicator of whether the clinical event occurred:"),
                tags$ul(
                  class = "small text-muted mb-0 ps-3",
                  tags$li(tags$strong("1:"), " Event occurred (case / complication / diagnosis)."),
                  tags$li(tags$strong("0:"), " Event did not occur (non-event / control)."),
                  tags$li("Accepted names: ", tags$code("outcome"), ", ", tags$code("y"), ", ", tags$code("event"), ", ", tags$code("status"), ", ", tags$code("target"))
                )
              )
            ),
            div(
              class = "col-md-6",
              div(
                class = "p-3 rounded border bg-light h-100",
                style = "border-color: #E2E8F0 !important;",
                tags$h6(class = "fw-bold text-dark mb-1", icon("percent", class = "text-muted me-1"), " 2. Estimated Risk / Probability"),
                tags$p(class = "small text-muted mb-2", "The model-predicted probability for each individual:"),
                tags$ul(
                  class = "small text-muted mb-0 ps-3",
                  tags$li("Values must be strictly between ", tags$strong("0.0 and 1.0"), " (e.g., 0.15 for 15% risk)."),
                  tags$li("Can stem from any algorithm (logistic regression, gradient boosting, risk scores)."),
                  tags$li("Accepted names: ", tags$code("predicted_prob"), ", ", tags$code("risk"), ", ", tags$code("prob"), ", ", tags$code("p"))
                )
              )
            )
          ),
          
          # Mini preview table (clean minimalist styling)
          div(
            class = "table-responsive bg-white rounded border p-2 mb-0",
            style = "border-color: #E2E8F0 !important;",
            tags$table(
              class = "table table-sm table-borderless mb-0 text-center small",
              tags$thead(
                class = "border-bottom text-muted",
                tags$tr(
                  tags$th(class = "text-start ps-3 fw-semibold", "Participant ID"),
                  tags$th(class = "fw-semibold", "Observed Outcome (0 / 1)"),
                  tags$th(class = "fw-semibold", "Estimated Probability (0 to 1)"),
                  tags$th(class = "text-end pe-3 fw-semibold", "Clinical Meaning")
                )
              ),
              tags$tbody(
                tags$tr(
                  tags$td(class = "text-start ps-3 font-monospace", "PT_001"),
                  tags$td(tags$span(class = "badge bg-light text-dark border", "1 (Event)")),
                  tags$td(class = "font-monospace fw-bold", "0.428"),
                  tags$td(class = "text-end pe-3 text-muted", "42.8% estimated risk; event occurred")
                ),
                tags$tr(
                  tags$td(class = "text-start ps-3 font-monospace", "PT_002"),
                  tags$td(tags$span(class = "badge bg-light text-muted border", "0 (No event)")),
                  tags$td(class = "font-monospace fw-bold", "0.035"),
                  tags$td(class = "text-end pe-3 text-muted", "3.5% estimated risk; event did not occur")
                ),
                tags$tr(
                  tags$td(class = "text-start ps-3 font-monospace", "PT_003"),
                  tags$td(tags$span(class = "badge bg-light text-muted border", "0 (No event)")),
                  tags$td(class = "font-monospace fw-bold", "0.112"),
                  tags$td(class = "text-end pe-3 text-muted", "11.2% estimated risk; event did not occur")
                )
              )
            )
          )
        )
      ),

      # 3. Purpose & Clinical Rationale Card
      div(
        class = "card border bg-white shadow-none mb-3",
        style = "border-color: #E2E8F0 !important;",
        div(
          class = "card-body p-4",
          tags$h5(class = "fw-bold text-dark mb-2", icon("bullseye", class = "text-muted me-1"), " Purpose of the Application"),
          tags$p(
            class = "text-secondary mb-2",
            "Clinical risk prediction algorithms—whether developed using classical multivariable logistic regression, machine learning (e.g., XGBoost, Random Forests), or neural networks—frequently perform optimistically in the cohort on which they were derived. When tested in new clinical centers or different patient populations, performance often drops substantially due to differences in patient case-mix, disease prevalence, or measurement procedures."
          ),
          tags$p(
            class = "text-secondary mb-0",
            tags$strong("The purpose of this application"), " is to provide clinicians, biostatisticians, and data scientists with a zero-code, end-to-end evaluation pipeline that executes comprehensive external validation recommended by current international methodological standards (",
            tags$em("Van Calster et al., 2025"),
            "). In seconds, it produces a single consolidated summary table, publication-ready high-resolution figures, and an open-science reproducibility archive."
          )
        )
      ),

      div(
        class = "alert alert-warning d-flex align-items-start gap-2 mb-3",
        role = "note",
        icon("robot", class = "mt-1"),
        div(
          tags$strong("AI-generated application. "),
          "This app was generated with generative AI based on the template provided and human oversight."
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
            tags$strong("CITL vs O/E:"),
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
              downloadButton("dl_plot_hist", "PNG", class = "btn-sm btn-outline-secondary"))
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
              downloadButton("dl_plot_violin", "PNG", class = "btn-sm btn-outline-secondary"))
        ),
        card_body(
          plotOutput("plot_risk_violin", height = "400px"),
          p(class = "text-muted small mt-2",
            "Violin distribution with jittered individual observations stratified by observed outcome.")
        )
      )
    )
  ),
  
  # ============================================================================
  # TAB 3: Discrimination
  # ============================================================================
  nav_panel(
    title = "Discrimination",
    icon = icon("chart-line"),
    value = "tab_discrimination",
    card(
      card_header(
        div(class = "d-flex justify-content-between align-items-center",
            tags$span(class = "fw-semibold text-truncate", "Sensitivity & Specificity Plot"),
            downloadButton("dl_plot_class", "PNG", class = "btn-sm btn-outline-secondary"))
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
        div(class = "d-flex justify-content-between align-items-center",
            tags$span(class = "fw-semibold text-truncate", "Flexible Calibration Curve"),
            downloadButton("dl_plot_cal", "PNG", class = "btn-sm btn-outline-secondary"))
      ),
      card_body(
        plotOutput("plot_calibration", height = "520px"),
        tags$div(
          class = "alert alert-light border mt-3 small",
          icon("info-circle"),
          " Flexible calibration plot produced via ", tags$code("CalibrationCurves::valProbggplot"),
          ". The diagonal grey line indicates perfect calibration. Spikes below indicate the distribution of estimated risks by outcome. Metrics (CITL, slope, c-statistic) are embedded at calibrated size to prevent clipping."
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
              downloadButton("dl_plot_dca", "PNG", class = "btn-sm btn-outline-secondary"))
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
          tags$code("synthpop"), " to replicate key performance metrics (AUROC, CITL, calibration slope, event rate) without containing real patient records."),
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
        p("Download a complete ZIP package containing analysis-ready data, performance tables (CSV and HTML), publication-ready high-resolution figures (PNG at 300 DPI), and an R reproduction script."),
        downloadButton("dl_bundle_zip", "Download validation_reproducible.zip", class = "btn-success btn-lg mb-0", icon = icon("file-zipper"))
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
  
  # Toggle full-page home view (hide sidebar and collapse toggle on Getting Started)
  observeEvent(input$main_nav, {
    session$sendCustomMessage("set_tab_home", input$main_nav == "tab_home")
  })
  
  # Load example dataset when button clicked or on first startup if available
  observeEvent(input$btn_load_demo, {
    example_path <- file.path("process_data", "intermediate_validation_results.csv")
    if (file.exists(example_path)) {
      df <- read.csv(example_path, stringsAsFactors = FALSE)
      loaded_data(df)
      data_source_name("Example validation dataset")
    } else {
      # Fallback simulation if file is missing
      set.seed(42)
      n_sim <- 500
      true_lp <- rnorm(n_sim, mean = -1.2, sd = 1.1)
      p_sim <- plogis(true_lp)
      y_sim <- rbinom(n_sim, size = 1, prob = p_sim)
      df <- data.frame(outcome = y_sim, predicted_prob = round(p_sim, 4))
      loaded_data(df)
      data_source_name("Simulated example dataset")
    }
  })
  
  # Initialize with demo dataset on launch
  observe({
    if (is.null(loaded_data())) {
      example_path <- file.path("process_data", "intermediate_validation_results.csv")
      if (file.exists(example_path)) {
        df <- read.csv(example_path, stringsAsFactors = FALSE)
        loaded_data(df)
        data_source_name("Example validation dataset")
      }
    }
  })
  
  # Landing page action buttons: load demo & navigate
  load_demo_and_jump <- function() {
    example_path <- file.path("process_data", "intermediate_validation_results.csv")
    if (file.exists(example_path)) {
      df <- read.csv(example_path, stringsAsFactors = FALSE)
      loaded_data(df)
      data_source_name("Example validation dataset")
    }
    nav_select("main_nav", "tab_table")
  }
  
  observeEvent(input$btn_hero_demo, { load_demo_and_jump() })
  observeEvent(input$btn_hero_upload, { nav_select("main_nav", "tab_table") })
  observeEvent(input$btn_start_demo, { load_demo_and_jump() })
  observeEvent(input$btn_start_table, { nav_select("main_nav", "tab_table") })
  
  # Handle user file upload
  observeEvent(input$file_upload, {
    file_info <- input$file_upload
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
  })
  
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
      measure = c("Calibration-in-the-large", "Calibration slope", "O/E ratio"),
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
  
  # Plot: Mirrored Risk Count Histogram
  plot_risk_hist_reactive <- reactive({
    data <- clean_data()
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    sec <- if (!is.null(input$col_secondary)) input$col_secondary else DEFAULT_SECONDARY
    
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
      theme_classic(base_size = 13) +
      scale_color_manual(values = c(pri, sec)) +
      scale_fill_manual(values = c(pri, sec)) +
      theme(legend.position = "top")
  })
  
  output$plot_risk_histogram <- renderPlot({
    plot_risk_hist_reactive()
  })
  
  output$dl_plot_hist <- downloadHandler(
    filename = function() "risk_distribution_histogram.png",
    content = function(file) {
      ggsave(file, plot = plot_risk_hist_reactive(), width = 8, height = 5, dpi = 300)
    }
  )
  
  # Plot: Violin Plot with Individual Data
  plot_risk_violin_reactive <- reactive({
    data <- clean_data()
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    sec <- if (!is.null(input$col_secondary)) input$col_secondary else DEFAULT_SECONDARY
    
    v_data <- data |>
      mutate(outcome_group = factor(outcome, levels = c(0, 1), labels = c("No event", "Event")))
    
    ggplot(v_data, aes(outcome_group, predicted_prob, fill = outcome_group)) +
      geom_violin(trim = FALSE, alpha = 0.45, colour = "grey35") +
      geom_jitter(width = 0.12, height = 0, alpha = 0.35, size = 1.0, colour = "black") +
      scale_y_continuous(limits = c(0, 1), labels = scales::label_percent()) +
      labs(
        x = "Observed outcome",
        y = "Estimated risk",
        fill = "Observed outcome"
      ) +
      theme_classic(base_size = 13) +
      scale_fill_manual(values = c(pri, sec)) +
      theme(legend.position = "none")
  })
  
  output$plot_risk_violin <- renderPlot({
    plot_risk_violin_reactive()
  })
  
  output$dl_plot_violin <- downloadHandler(
    filename = function() "risk_distribution_violin.png",
    content = function(file) {
      ggsave(file, plot = plot_risk_violin_reactive(), width = 8, height = 5, dpi = 300)
    }
  )
  
  # Plot: Classification Plot (Sensitivity & Specificity across thresholds)
  plot_class_reactive <- reactive({
    data <- clean_data()
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    sec <- if (!is.null(input$col_secondary)) input$col_secondary else DEFAULT_SECONDARY
    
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
      theme_classic(base_size = 13) +
      scale_color_manual(values = c(pri, sec)) +
      theme(legend.position = "top")
  })
  
  output$plot_classification <- renderPlot({
    plot_class_reactive()
  })
  
  output$dl_plot_class <- downloadHandler(
    filename = function() "classification_plot.png",
    content = function(file) {
      ggsave(file, plot = plot_class_reactive(), width = 8, height = 5, dpi = 300)
    }
  )
  
  # Plot: ROC Curve
  plot_roc_reactive <- reactive({
    res <- results()
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    d <- if (!is.null(input$digits)) input$digits else 3
    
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
        fill = "white", color = "black", size = 4
      ) +
      theme_classic(base_size = 13)
  })
  
  output$plot_roc_curve <- renderPlot({
    plot_roc_reactive()
  })
  
  output$dl_plot_roc <- downloadHandler(
    filename = function() "roc_curve.png",
    content = function(file) {
      ggsave(file, plot = plot_roc_reactive(), width = 8, height = 5, dpi = 300)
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
  
  # Plot: Flexible Calibration Plot (CalibrationCurves)
  plot_cal_reactive <- reactive({
    data <- clean_data()
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    smoother <- if (!is.null(input$cal_smoother)) input$cal_smoother else "loess"
    
    # valProbggplot call with dostats=TRUE and size=2.3 as in manuscript
    cal_res <- CalibrationCurves::valProbggplot(
      p = data$predicted_prob,
      y = data$outcome,
      smooth = smoother,
      col.smooth = pri,
      CL.smooth = "fill",
      logistic.cal = FALSE,
      dostats = TRUE,
      size = 2.3,
      xlab = "Estimated risk",
      ylab = "Observed proportion"
    )
    cal_res$ggPlot + theme(text = element_text(family = "sans"))
  })
  
  output$plot_calibration <- renderPlot({
    plot_cal_reactive()
  })
  
  output$dl_plot_cal <- downloadHandler(
    filename = function() "calibration_plot.png",
    content = function(file) {
      ggsave(file, plot = plot_cal_reactive(), width = 8, height = 5.5, dpi = 300)
    }
  )
  
  # Plot: Decision Curve Analysis
  plot_dca_reactive <- reactive({
    res <- results()
    pri <- if (!is.null(input$col_primary)) input$col_primary else DEFAULT_PRIMARY
    
    p <- plot(res$dca_results, smooth = TRUE) +
      labs(x = "Threshold probability", y = "Net benefit") +
      theme_classic(base_size = 13) +
      scale_color_manual(values = c("#F8766D", "#00BA38", pri))
    p
  })
  
  output$plot_dca <- renderPlot({
    plot_dca_reactive()
  })
  
  output$dl_plot_dca <- downloadHandler(
    filename = function() "decision_curve.png",
    content = function(file) {
      ggsave(file, plot = plot_dca_reactive(), width = 8, height = 5, dpi = 300)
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
        Measure = c("AUROC (c-statistic)", "Calibration intercept (CITL)", "Calibration slope", "Event rate"),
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
      
      # 3. Figures
      ggsave(file.path(figures_dir, "risk_distribution_histogram.png"), plot = plot_risk_hist_reactive(), width = 8, height = 5, dpi = 300)
      ggsave(file.path(figures_dir, "risk_distribution_violin.png"), plot = plot_risk_violin_reactive(), width = 8, height = 5, dpi = 300)
      ggsave(file.path(figures_dir, "classification_plot.png"), plot = plot_class_reactive(), width = 8, height = 5, dpi = 300)
      ggsave(file.path(figures_dir, "roc_curve.png"), plot = plot_roc_reactive(), width = 8, height = 5, dpi = 300)
      ggsave(file.path(figures_dir, "calibration_plot.png"), plot = plot_cal_reactive(), width = 8, height = 5.5, dpi = 300)
      ggsave(file.path(figures_dir, "decision_curve.png"), plot = plot_dca_reactive(), width = 8, height = 5, dpi = 300)
      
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
