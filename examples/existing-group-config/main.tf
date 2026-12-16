# Grants the permissions to a group that already exists instead of creating a
# user, group and key, and puts the audit compartment under an existing
# compartment instead of the tenancy root. Without a created user the module
# does not create the Lacework FortiCNAPP integration; see the README for the
# resource to create it with.
module "lacework_oci_audit_log" {
  source                = "../.."
  tenancy_id            = var.tenancy_ocid
  create_user           = false
  existing_group_id     = var.existing_group_id
  parent_compartment_id = var.parent_compartment_id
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

variable "existing_group_id" {
  type        = string
  description = "OCID of the group that gets the read permissions"
  default     = "ocid1.group.oc1..exampleuniqueid"
}

variable "parent_compartment_id" {
  type        = string
  description = "OCID of the compartment under which the audit compartment is created"
  default     = "ocid1.compartment.oc1..exampleuniqueid"
}
