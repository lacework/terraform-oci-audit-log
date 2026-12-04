# Adds a region to an existing setup without the original Terraform state:
# only the shared resource name and the audit compartment are needed, and both
# are in the Lacework FortiCNAPP integration (RESOURCE_NAME and COMPARTMENT_ID).

provider "oci" {
  alias  = "home"
  region = var.home_region
}

provider "oci" {
  alias  = "new_region"
  region = var.region
}

module "lacework_oci_audit_log_region" {
  source = "../../modules/region"

  providers = {
    oci      = oci.new_region
    oci.home = oci.home
  }

  tenancy_id     = var.tenancy_ocid
  compartment_id = var.compartment_id
  resource_name  = var.resource_name
}

variable "tenancy_ocid" {
  type = string
}

variable "home_region" {
  type        = string
  description = "Home region of the tenancy"
}

variable "region" {
  type        = string
  description = "Region to add"
}

variable "compartment_id" {
  type        = string
  description = "COMPARTMENT_ID of the integration: the audit compartment"
  default     = "ocid1.compartment.oc1..exampleuniqueid"
}

variable "resource_name" {
  type        = string
  description = "RESOURCE_NAME of the integration: the shared resource name"
  default     = "lacework-oci-audit-abc123"
}
