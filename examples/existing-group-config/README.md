# Existing Group Example

Grants the integration's permissions to a group that already exists, instead of creating a user, group and
API signing key, and creates the audit compartment under an existing compartment instead of the tenancy root.

Every user in the group gets the permissions, so use a group that holds only the user Lacework FortiCNAPP signs
in with. Do not reuse the group of another integration if you want each integration to keep only its own
permissions.

Without a created user the module has no key, so it does not create the Lacework FortiCNAPP integration. Create
it with the `lacework_integration_oci_al_os` resource, as shown in the [module README](../../README.md#integration).

```hcl
module "lacework_oci_audit_log" {
  source                = "lacework/audit-log/oci"
  tenancy_id            = var.tenancy_ocid
  create_user           = false
  existing_group_id     = "ocid1.group.oc1..example"
  parent_compartment_id = "ocid1.compartment.oc1..example"
}

module "lacework_oci_audit_log_region" {
  source         = "lacework/audit-log/oci//modules/region"
  providers      = { oci = oci, oci.home = oci }
  tenancy_id     = var.tenancy_ocid
  compartment_id = module.lacework_oci_audit_log.compartment_ocid
  resource_name  = module.lacework_oci_audit_log.resource_name
}

variable "tenancy_ocid" {
  type = string
}
```
