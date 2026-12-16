# Default Example

Sets up audit-log collection for a tenancy that only uses its home region. The module creates a dedicated
compartment, a dedicated user, group and API signing key, the policies, the region's bucket, stream,
events rule and connector, and the Lacework FortiCNAPP integration.

You need to provide credentials to the OCI provider and the Lacework provider. If you already have the OCI and
Lacework CLI tools installed and configured, the providers use the same credentials. Otherwise, see the
[Lacework provider docs](https://registry.terraform.io/providers/lacework/lacework/latest/docs) and the
[OCI provider docs](https://docs.oracle.com/en-us/iaas/Content/API/SDKDocs/terraformproviderconfiguration.htm).

```hcl
module "lacework_oci_audit_log" {
  source     = "lacework/audit-log/oci"
  tenancy_id = var.tenancy_ocid
  user_email = "example@example.com"

  # The integration is created after the home region's stream.
  home_region_stream_ocid = module.lacework_oci_audit_log_region.stream_ocid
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

The oci provider must be configured for the tenancy's home region. For more than one region, see
[multi-region](../multi-region).
