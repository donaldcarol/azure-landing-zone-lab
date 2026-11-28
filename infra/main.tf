resource "azurerm_resource_group" "platform" {
  name     = "rg-alz-platform-lab"
  location = "westeurope"

  tags = {
    project     = "azure-landing-zone-lab"
    environment = "lab"
    owner       = "donaldcarol"
    managed_by  = "terraform"
  }
}