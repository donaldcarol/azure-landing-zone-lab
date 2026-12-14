resource "azurerm_monitor_scheduled_query_rules_alert_v2" "app_http_500" {
  name                = "alert-alz-app-http-500"
  resource_group_name = azurerm_resource_group.platform.name
  location            = azurerm_log_analytics_workspace.platform.location

  display_name = "Monitoring demo returned HTTP 500"
  description  = "Detects at least one HTTP 500 request to the monitoring demo Web App during the last 10 minutes."

  scopes                  = [azurerm_log_analytics_workspace.platform.id]
  evaluation_frequency    = "PT5M"
  window_duration         = "PT10M"
  severity                = 2
  enabled                 = true
  auto_mitigation_enabled = true

  criteria {
    query = <<-KQL
      AppRequests
      | where _ResourceId =~ "${azurerm_application_insights.demo.id}"
      | where AppRoleName == "alz-monitoring-demo"
      | where tostring(parse_url(Url).Host) =~ "${azurerm_linux_web_app.demo.default_hostname}"
      | where ResultCode == "500"
      | project TimeGenerated, Name, ResultCode, OperationId
    KQL

    time_aggregation_method = "Count"
    operator                = "GreaterThan"
    threshold               = 0

    failing_periods {
      minimum_failing_periods_to_trigger_alert = 1
      number_of_evaluation_periods             = 1
    }
  }

  action {
    action_groups = [azurerm_monitor_action_group.platform.id]
  }

  tags = azurerm_resource_group.platform.tags
}
