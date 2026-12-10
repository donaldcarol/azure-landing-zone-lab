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

resource "azurerm_monitor_scheduled_query_rules_alert_v2" "root_disk_low" {
  name                = "alert-alz-root-disk-low"
  resource_group_name = azurerm_resource_group.platform.name
  location            = azurerm_log_analytics_workspace.platform.location

  display_name = "Linux VM root filesystem free space below 20%"
  description  = "Detects low free space on the monitoring VM root filesystem."

  scopes                = [azurerm_log_analytics_workspace.platform.id]
  target_resource_types = ["Microsoft.Compute/virtualMachines"]

  evaluation_frequency    = "PT5M"
  window_duration         = "PT5M"
  severity                = 2
  enabled                 = true
  auto_mitigation_enabled = true

  criteria {
    query = <<-KQL
      Perf
      | where _ResourceId =~ "${azurerm_linux_virtual_machine.monitoring.id}"
      | where ObjectName == "Logical Disk"
      | where CounterName == "% Free Space"
      | where InstanceName == "/"
      | project TimeGenerated, CounterValue, _ResourceId
    KQL

    metric_measure_column   = "CounterValue"
    resource_id_column      = "_ResourceId"
    time_aggregation_method = "Average"
    operator                = "LessThan"
    threshold               = 20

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

resource "azurerm_monitor_scheduled_query_rules_alert_v2" "heartbeat_missing" {
  name                = "alert-alz-heartbeat-missing"
  resource_group_name = azurerm_resource_group.platform.name
  location            = azurerm_log_analytics_workspace.platform.location

  display_name = "Monitoring VM heartbeat missing"
  description  = "No agent heartbeat received during the last 10 minutes."

  scopes                  = [azurerm_log_analytics_workspace.platform.id]
  evaluation_frequency    = "PT5M"
  window_duration         = "PT10M"
  severity                = 2
  enabled                 = false
  auto_mitigation_enabled = true

  criteria {
    query = <<-KQL
      Heartbeat
      | where _ResourceId =~ "${azurerm_linux_virtual_machine.monitoring.id}"
      | project TimeGenerated
    KQL

    time_aggregation_method = "Count"
    operator                = "LessThan"
    threshold               = 1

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
