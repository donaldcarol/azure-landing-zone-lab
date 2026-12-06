resource "azurerm_application_insights" "demo" {
  name                = "appi-alz-demo-lab"
  resource_group_name = azurerm_resource_group.platform.name
  location            = azurerm_resource_group.platform.location
  application_type    = "web"

  workspace_id      = azurerm_log_analytics_workspace.platform.id
  retention_in_days = 30

  tags = azurerm_resource_group.platform.tags
}

