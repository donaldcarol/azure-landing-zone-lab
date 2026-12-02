resource "azurerm_log_analytics_workspace" "platform" {
  name                = "law-alz-platform-lab"
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name

  sku               = "PerGB2018"
  retention_in_days = 30
  daily_quota_gb    = 0.1

  tags = azurerm_resource_group.platform.tags
}