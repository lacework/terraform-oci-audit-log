variable "tenancy_ocid" {
  type = string
}

variable "user_email" {
  type    = string
  default = "example@example.com"
}

locals {
  home_region = "us-ashburn-1"
}

# Credentials come from the environment or ~/.oci/config, see the provider docs.
provider "oci" {
  alias  = "home"
  region = local.home_region
}

provider "oci" {
  alias  = "us_ashburn_1"
  region = "us-ashburn-1"
}

provider "oci" {
  alias  = "us_phoenix_1"
  region = "us-phoenix-1"
}

module "lacework_oci_audit_log" {
  source = "../../"

  providers = {
    oci = oci.home
  }

  tenancy_id = var.tenancy_ocid
  user_email = var.user_email

  # The integration is created after the home region's stream.
  home_region_stream_ocid = module.us_ashburn_1.stream_ocid
}

# One block per region. To add a region: add a provider alias for it and copy
# one of these blocks. oci.home is always the home-region provider.
module "us_ashburn_1" {
  source = "../../modules/region"

  providers = {
    oci      = oci.us_ashburn_1
    oci.home = oci.home
  }

  tenancy_id     = var.tenancy_ocid
  compartment_id = module.lacework_oci_audit_log.compartment_ocid
  resource_name  = module.lacework_oci_audit_log.resource_name
}

module "us_phoenix_1" {
  source = "../../modules/region"

  providers = {
    oci      = oci.us_phoenix_1
    oci.home = oci.home
  }

  tenancy_id     = var.tenancy_ocid
  compartment_id = module.lacework_oci_audit_log.compartment_ocid
  resource_name  = module.lacework_oci_audit_log.resource_name
}

output "resource_name" {
  value = module.lacework_oci_audit_log.resource_name
}

output "compartment_ocid" {
  value = module.lacework_oci_audit_log.compartment_ocid
}

output "user_ocid" {
  value = module.lacework_oci_audit_log.user_ocid
}

output "fingerprint" {
  value = module.lacework_oci_audit_log.fingerprint
}

output "private_key" {
  value     = module.lacework_oci_audit_log.private_key
  sensitive = true
}
