resource "azurerm_consumption_budget_resource_group" "platform" {
  name              = "budget-alz-platform-lab"
  resource_group_id = azurerm_resource_group.platform.id

  amount     = 50
  time_grain = "Monthly"

  time_period {
    start_date = "2026-12-01T00:00:00Z"
    end_date   = "2027-12-01T00:00:00Z"
  }

  notification {
    enabled        = true
    threshold      = 80
    operator       = "GreaterThanOrEqualTo"
    threshold_type = "Actual"
    contact_emails = [var.alert_email_address]
  }

  notification {
    enabled        = true
    threshold      = 100
    operator       = "GreaterThanOrEqualTo"
    threshold_type = "Actual"
    contact_emails = [var.alert_email_address]
  }
}
