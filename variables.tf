# Required

variable "tenancy_id" {
  type        = string
  description = "OCID of the tenancy whose audit log is collected"
}

# Optional

variable "user_email" {
  type        = string
  default     = ""
  description = "Email of the created user. Required when `create_user` is true"
}

variable "create_user" {
  type        = bool
  default     = true
  description = "Create a dedicated group, user and API signing key, the same way the OCI configuration integration does. Set to false to grant the permissions to `existing_group_id` instead; every user of that group then gets them"
}

variable "existing_group_id" {
  type        = string
  default     = ""
  description = "OCID of the existing group that gets the read permissions. Required when `create_user` is false"
}

variable "create_integration" {
  type        = bool
  default     = true
  description = "Create the Lacework FortiCNAPP integration. It is only created when `create_user` is true, because it signs in with the created user's key. Set to false to create the integration yourself from the outputs"
}

variable "integration_name" {
  type        = string
  default     = "TF OCI Audit Log"
  description = "Name of the Lacework FortiCNAPP integration"
}

variable "home_region_stream_ocid" {
  type        = string
  default     = ""
  description = "The `stream_ocid` output of the `modules/region` block of the tenancy's home region. Required when the integration is created: creating it checks that this stream exists, so the integration has to wait for it"
}

variable "parent_compartment_id" {
  type        = string
  default     = ""
  description = "OCID of the compartment under which the dedicated audit compartment is created. Defaults to the tenancy root"
}

variable "create_tenancy_policy" {
  type        = bool
  default     = true
  description = "Create the root-compartment policy that grants `inspect tenancies`. Set to false when applying without rights on the tenancy root; the group then needs that statement from elsewhere to list regions"
}

variable "resource_prefix" {
  type        = string
  default     = "lacework-oci-audit"
  description = "Prefix of the shared resource name. A 6-character suffix is appended"
}

variable "wait_time" {
  type        = string
  default     = "90s"
  description = "Time to wait after the compartment and policies are created, before regional resources are created in them"
}

variable "freeform_tags" {
  type        = map(string)
  default     = {}
  description = "Freeform tags for the compartment and IAM resources"
}
