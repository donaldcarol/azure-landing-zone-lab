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

resource "azurerm_resource_group_policy_assignment" "required_tags" {
  for_each = toset(["owner", "environment"])

  name                 = "require-${each.value}-tag-lab"
  display_name         = "Lab resources must have the ${each.value} tag"
  resource_group_id    = azurerm_resource_group.platform.id
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/871b6d14-10aa-478d-b590-94f262ecfa99"

  enforce = true

  parameters = jsonencode({
    tagName = {
      value = each.value
    }
  })

  non_compliance_message {
    content = "Add the required '${each.value}' tag to this resource."
  }
}
