variable "alert_email_address" {
  description = "Email address for lab alert notifications."
  type        = string
  sensitive   = true
}


variable "vm_admin_ssh_public_key" {
  description = "Public SSH key for the monitoring lab VM administrator."
  type        = string
}

