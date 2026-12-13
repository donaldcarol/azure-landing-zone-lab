resource "azurerm_service_plan" "demo" {
  name                = "asp-alz-demo-lab"
  resource_group_name = azurerm_resource_group.platform.name
  location            = azurerm_resource_group.platform.location
  os_type             = "Linux"
  sku_name            = "F1"

  tags = azurerm_resource_group.platform.tags
}

resource "azurerm_linux_web_app" "demo" {
  name                = "app-alz-demo-dc01"
  resource_group_name = azurerm_resource_group.platform.name
  location            = azurerm_resource_group.platform.location
  service_plan_id     = azurerm_service_plan.demo.id

  https_only                                     = true
  ftp_publish_basic_authentication_enabled       = false
  webdeploy_publish_basic_authentication_enabled = false

  site_config {
    # The Free F1 tier does not support Always On.
    always_on               = false
    ftps_state              = "Disabled"
    minimum_tls_version     = "1.2"
    scm_minimum_tls_version = "1.2"
    app_command_line        = "gunicorn --bind 0.0.0.0:8000 --workers 1 --timeout 600 app:app"

    application_stack {
      python_version = "3.14"
    }
  }

  app_settings = {
    APPLICATIONINSIGHTS_CONNECTION_STRING = azurerm_application_insights.demo.connection_string
    OTEL_SERVICE_NAME                     = "alz-monitoring-demo"
    SCM_DO_BUILD_DURING_DEPLOYMENT        = "true"
  }

  tags = azurerm_resource_group.platform.tags
}

output "web_app_url" {
  description = "Public HTTPS endpoint for the monitoring demo application."
  value       = "https://${azurerm_linux_web_app.demo.default_hostname}"
}
