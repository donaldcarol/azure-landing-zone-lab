resource "azurerm_storage_account" "workload" {
  name                     = "stalzworkloaddc01"
  resource_group_name      = azurerm_resource_group.platform.name
  location                 = azurerm_resource_group.platform.location
  account_kind             = "StorageV2"
  account_tier             = "Standard"
  account_replication_type = "LRS"
  access_tier              = "Hot"

  https_traffic_only_enabled      = true
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false
  default_to_oauth_authentication = true

  tags = azurerm_resource_group.platform.tags
}

resource "azurerm_monitor_diagnostic_setting" "workload_blob" {
  name                           = "diag-alz-workload-blob"
  target_resource_id             = "${azurerm_storage_account.workload.id}/blobServices/default"
  log_analytics_workspace_id     = azurerm_log_analytics_workspace.platform.id
  log_analytics_destination_type = "Dedicated"

  enabled_log {
    category = "StorageRead"
  }

  enabled_log {
    category = "StorageWrite"
  }

  enabled_log {
    category = "StorageDelete"
  }
}

resource "azurerm_storage_container" "monitoring_demo" {
  name                  = "monitoring-demo"
  storage_account_id    = azurerm_storage_account.workload.id
  container_access_type = "private"
}