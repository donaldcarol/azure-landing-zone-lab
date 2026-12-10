resource "azurerm_virtual_machine_extension" "azure_monitor" {
  name                       = "AzureMonitorLinuxAgent"
  virtual_machine_id         = azurerm_linux_virtual_machine.monitoring.id
  publisher                  = "Microsoft.Azure.Monitor"
  type                       = "AzureMonitorLinuxAgent"
  type_handler_version       = "1.0"
  auto_upgrade_minor_version = true
  automatic_upgrade_enabled  = true

  tags = azurerm_resource_group.platform.tags
}

resource "azurerm_monitor_data_collection_rule" "linux_syslog" {
  name                = "dcr-alz-linux-syslog"
  resource_group_name = azurerm_resource_group.platform.name
  location            = azurerm_resource_group.platform.location
  kind                = "Linux"

  destinations {
    log_analytics {
      name                  = "platform-workspace"
      workspace_resource_id = azurerm_log_analytics_workspace.platform.id
    }
  }

  data_sources {
    syslog {
      name           = "user-syslog"
      facility_names = ["user"]
      streams        = ["Microsoft-Syslog"]

      log_levels = [
        "Warning",
        "Error",
        "Critical",
        "Alert",
        "Emergency"
      ]
    }

    performance_counter {
      name                          = "linux-performance"
      streams                       = ["Microsoft-Perf"]
      sampling_frequency_in_seconds = 60

      counter_specifiers = [
        "Processor(*)\\% Processor Time",
        "Memory(*)\\% Used Memory",
        "Logical Disk(*)\\% Free Space"
      ]
    }
  }

  data_flow {
    streams = [
      "Microsoft-Syslog",
      "Microsoft-Perf"
    ]

    destinations = ["platform-workspace"]
  }

  tags = azurerm_resource_group.platform.tags
}

resource "azurerm_monitor_data_collection_rule_association" "linux_syslog" {
  name                    = "dcra-alz-linux-syslog"
  target_resource_id      = azurerm_linux_virtual_machine.monitoring.id
  data_collection_rule_id = azurerm_monitor_data_collection_rule.linux_syslog.id

  depends_on = [
    azurerm_virtual_machine_extension.azure_monitor
  ]
}
