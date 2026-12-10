resource "azurerm_public_ip" "monitoring" {
  name                = "pip-alz-monitoring-lab"
  resource_group_name = azurerm_resource_group.platform.name
  location            = azurerm_resource_group.platform.location
  allocation_method   = "Static"
  sku                 = "Standard"

  tags = azurerm_resource_group.platform.tags
}

resource "azurerm_network_interface" "monitoring" {
  name                = "nic-alz-monitoring-lab"
  resource_group_name = azurerm_resource_group.platform.name
  location            = azurerm_resource_group.platform.location

  ip_configuration {
    name                          = "primary"
    subnet_id                     = azurerm_subnet.app.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.monitoring.id
  }

  tags = azurerm_resource_group.platform.tags
}

resource "azurerm_linux_virtual_machine" "monitoring" {
  name                = "vm-alz-monitoring-lab"
  resource_group_name = azurerm_resource_group.platform.name
  location            = azurerm_resource_group.platform.location
  size                = "Standard_B2s"
  admin_username      = "azureadmin"

  disable_password_authentication = true
  provision_vm_agent              = true

  patch_mode                                             = "AutomaticByPlatform"
  bypass_platform_safety_checks_on_user_schedule_enabled = false

  network_interface_ids = [
    azurerm_network_interface.monitoring.id
  ]

  admin_ssh_key {
    username   = "azureadmin"
    public_key = var.vm_admin_ssh_public_key
  }

  os_disk {
    name                 = "osdisk-alz-monitoring-lab"
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
    disk_size_gb         = 32
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "24.04.202612030"
  }

  identity {
    type = "SystemAssigned"
  }

  tags = azurerm_resource_group.platform.tags

  depends_on = [
    azurerm_subnet_network_security_group_association.app
  ]
}

resource "azurerm_dev_test_global_vm_shutdown_schedule" "monitoring" {
  virtual_machine_id = azurerm_linux_virtual_machine.monitoring.id
  location           = azurerm_resource_group.platform.location
  enabled            = true

  daily_recurrence_time = "2200"
  timezone              = "GTB Standard Time"

  notification_settings {
    enabled = false
  }

  tags = azurerm_resource_group.platform.tags
}


