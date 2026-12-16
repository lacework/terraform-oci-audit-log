# Default setup for a tenancy that only uses its home region: one oci provider
# serves both the global part and the region.
module "lacework_oci_audit_log" {
  source     = "../.."
  tenancy_id = var.tenancy_ocid
  user_email = var.user_email

  # The integration is created after the home region's stream.
  home_region_stream_ocid = module.lacework_oci_audit_log_region.stream_ocid
}

# The home region is also the only region, so one provider serves both.
module "lacework_oci_audit_log_region" {
  source         = "../../modules/region"
  providers      = { oci = oci, oci.home = oci }
  tenancy_id     = var.tenancy_ocid
  compartment_id = module.lacework_oci_audit_log.compartment_ocid
  resource_name  = module.lacework_oci_audit_log.resource_name
}

variable "tenancy_ocid" {
  type = string
}

variable "user_email" {
  type    = string
  default = "example@example.com"
}
