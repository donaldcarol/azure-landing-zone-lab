resource "azurerm_log_analytics_workspace" "platform" {
  name                = "law-alz-platform-lab"
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name

  sku               = "PerGB2018"
  retention_in_days = 30
  daily_quota_gb    = 0.1

  tags = azurerm_resource_group.platform.tags
}

data "azurerm_subscription" "current" {}

resource "azurerm_monitor_diagnostic_setting" "activity_log" {
  name                       = "diag-alz-activity-lab"
  target_resource_id         = data.azurerm_subscription.current.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.platform.id

  enabled_log {
    category = "Administrative"
  }

  enabled_log {
    category = "Policy"
  }
}

resource "azurerm_monitor_action_group" "platform" {
  name                = "ag-alz-platform-lab"
  resource_group_name = azurerm_resource_group.platform.name
  location            = "global"
  short_name          = "alz-lab"

  email_receiver {
    name                    = "lab-owner"
    email_address           = var.alert_email_address
    use_common_alert_schema = true
  }

  tags = azurerm_resource_group.platform.tags
}