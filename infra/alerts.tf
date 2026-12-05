resource "azurerm_monitor_scheduled_query_rules_alert_v2" "policy_deny" {
  name                = "alert-alz-policy-deny"
  resource_group_name = azurerm_resource_group.platform.name
  location            = azurerm_log_analytics_workspace.platform.location

  display_name = "Azure Policy denied a lab deployment"
  description  = "Detects Azure Policy deny events in the lab resource group."

  scopes               = [azurerm_log_analytics_workspace.platform.id]
  evaluation_frequency = "PT5M"
  window_duration      = "PT15M"
  severity             = 2

  enabled                 = true
  auto_mitigation_enabled = true

  criteria {
    query = <<-KQL
      AzureActivity
      | where ResourceGroup =~ "${azurerm_resource_group.platform.name}"
      | where CategoryValue =~ "Policy"
      | where OperationNameValue =~ "Microsoft.Authorization/policies/deny/action"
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