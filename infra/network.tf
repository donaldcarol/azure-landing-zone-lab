resource "azurerm_virtual_network" "platform" {
  name                = "vnet-alz-platform-lab"
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name
  address_space       = ["10.80.0.0/16"]

  tags = azurerm_resource_group.platform.tags
}

resource "azurerm_subnet" "app" {
  name                 = "snet-app"
  resource_group_name  = azurerm_resource_group.platform.name
  virtual_network_name = azurerm_virtual_network.platform.name
  address_prefixes     = ["10.80.1.0/24"]

  default_outbound_access_enabled = false
}

resource "azurerm_subnet" "data" {
  name                 = "snet-data"
  resource_group_name  = azurerm_resource_group.platform.name
  virtual_network_name = azurerm_virtual_network.platform.name
  address_prefixes     = ["10.80.2.0/24"]

  default_outbound_access_enabled = false
}
