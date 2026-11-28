terraform {
  backend "azurerm" {
    storage_account_name = "stalztfstatedc01"
    container_name       = "tfstate"
    key                  = "landing-zone-lab.tfstate"

    use_azuread_auth = true
  }
}