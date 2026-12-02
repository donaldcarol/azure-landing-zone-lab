resource "azurerm_resource_group_policy_assignment" "allowed_locations" {
  name                 = "allowed-locations-lab"
  display_name         = "Lab resources must use West Europe"
  resource_group_id    = azurerm_resource_group.platform.id
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/e56962a6-4747-49cd-b67b-bf8b01975c4c"

  enforce = true

  parameters = jsonencode({
    listOfAllowedLocations = {
      value = ["westeurope"]
    }
    effect = {
      value = "Deny"
    }
  })

  non_compliance_message {
    content = "Deploy lab resources in West Europe."
  }
}