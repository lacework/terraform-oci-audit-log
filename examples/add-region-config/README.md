# Add Region Example

Adds a region to an existing OCI audit-log setup when the Terraform state of the original apply is not
available, for example because a different team or pipeline set it up.

The region module only needs two values from the original setup, and both are stored in the Lacework
FortiCNAPP integration:

| Variable | Integration field |
| --- | --- |
| `compartment_id` | `COMPARTMENT_ID` |
| `resource_name` | `RESOURCE_NAME` |

Lacework FortiCNAPP finds the new region's stream by that name, so the integration does not change. Keep this
configuration's state: it is what removes the region again with `terraform destroy`.

If you do have the original state, add a provider alias and a region block to that configuration instead, as
in [multi-region](../multi-region).

```hcl
provider "oci" {
  alias  = "home"
  region = "us-ashburn-1"
}

provider "oci" {
  alias  = "us_sanjose_1"
  region = "us-sanjose-1"
}

module "lacework_oci_audit_log_us_sanjose_1" {
  source = "lacework/audit-log/oci//modules/region"

  providers = {
    oci      = oci.us_sanjose_1
    oci.home = oci.home
  }

  tenancy_id     = var.tenancy_ocid
  compartment_id = "<COMPARTMENT_ID of the integration>"
  resource_name  = "<RESOURCE_NAME of the integration>"
}
```
