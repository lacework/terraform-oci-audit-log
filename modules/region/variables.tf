# Required

variable "tenancy_id" {
  type        = string
  description = "OCID of the tenancy whose audit log is collected"
}

variable "compartment_id" {
  type        = string
  description = "OCID of the audit compartment, the `compartment_ocid` output of the root module"
}

variable "resource_name" {
  type        = string
  description = "Shared resource name, the `resource_name` output of the root module"
}

# Optional

variable "object_retention_days" {
  type        = number
  default     = 7
  description = "Days after which audit files are deleted from the bucket"
}

variable "stream_retention_hours" {
  type        = number
  default     = 120
  description = "Retention of the notification stream, 24 to 168 hours"

  validation {
    condition     = var.stream_retention_hours >= 24 && var.stream_retention_hours <= 168
    error_message = "OCI Streaming accepts 24 to 168 hours."
  }
}

variable "wait_time" {
  type        = string
  default     = "120s"
  description = "Time to wait after the region's policy is created, before the lifecycle rule that needs it. The policy is created in the home region; in tests it took about 70 s to reach another region"
}

variable "freeform_tags" {
  type        = map(string)
  default     = {}
  description = "Freeform tags for the resources"
}
