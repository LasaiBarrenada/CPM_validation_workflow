# ==============================================================================
# Deploy CPM Validation Suite Shiny Application to Posit Connect Cloud
# ==============================================================================

if (!requireNamespace("rsconnect", quietly = TRUE)) {
  install.packages("rsconnect")
}

accts <- rsconnect::accounts(server = "connect.posit.cloud")
if (is.null(accts) || nrow(accts) == 0) {
  message("No Posit Connect Cloud account registered locally. Generating authentication link...")
  authClient <- rsconnect:::cloudAuthClient()
  deviceAuth <- authClient$createDeviceAuth()
  authUrl <- rsconnect:::addUtmParameters(deviceAuth$verification_uri_complete)
  message(sprintf(
    "Open <%s> to authenticate and confirm the code: %s",
    authUrl, deviceAuth$user_code
  ))
  tokenResponse <- rsconnect:::waitForDeviceAuth(authClient, deviceAuth)
  accessToken <- tokenResponse$access_token
  refreshToken <- tokenResponse$refresh_token
  service <- rsconnect:::parseHttpUrl(rsconnect:::connectCloudUrls()$api)
  authInfo <- list(
    server = "connect.posit.cloud",
    accessToken = accessToken,
    refreshToken = refreshToken
  )
  resp <- tryCatch(
    rsconnect:::GET(
      service,
      authInfo,
      "/accounts?has_user_role=true&include_total=true&limit=100&offset=0"
    ),
    error = function(e) {
      message("Error fetching Posit Connect Cloud accounts: ", conditionMessage(e))
      if (!is.null(e$errorType)) message("Error type: ", e$errorType)
      stop(e)
    }
  )
  accounts_list <- resp$data
  if (length(accounts_list) == 0) {
    stop("No Posit Connect Cloud accounts found for the authenticated user. Please ensure you are signed in to https://connect.posit.cloud as 'lasaibarrenada' in your browser.")
  }
  acct <- accounts_list[[1]]
  for (a in accounts_list) {
    if (identical(a$name, "lasaibarrenada")) {
      acct <- a
      break
    }
  }
  rsconnect:::registerAccount(
    serverName = "connect.posit.cloud",
    accountName = acct$name,
    accountId = acct$id,
    accessToken = accessToken,
    refreshToken = refreshToken
  )
  message("Registered Posit Connect Cloud account: ", acct$name, " (", acct$id, ")")
}

message("Deploying CPM Validation Suite to Posit Connect Cloud...")

rsconnect::deployApp(
  appDir = ".",
  appPrimaryDoc = "app.R",
  appFiles = c(
    "app.R",
    "process_data/validation_sample_2000.csv"
  ),
  appId = "01a182fe-6635-c467-46c2-299f5e4d3230",
  appName = "cpm_validation",
  appTitle = "CPM Validation Suite",
  appMode = "shiny",
  account = "lasaibarrenada",
  server = "connect.posit.cloud",
  quarto = FALSE,
  forceUpdate = TRUE,
  launch.browser = TRUE
)


