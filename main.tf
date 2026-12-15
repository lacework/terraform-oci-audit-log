# Global part of the OCI audit-log setup: a dedicated compartment, a dedicated
# user and group, policies that reach nothing outside that compartment, and
# the Lacework FortiCNAPP integration. The oci provider passed to this module must point at the
# tenancy's home region, because IAM changes are only accepted there. The
# per-region resources are in modules/region.

locals {
  resource_name    = "${var.resource_prefix}-${random_id.suffix.hex}"
  compartment_ocid = oci_identity_compartment.audit.id
  group_ocid       = var.create_user ? module.lacework_oci_credentials.group_ocid : var.existing_group_id
  version_file     = "${abspath(path.module)}/VERSION"
  module_name      = "terraform-oci-audit-log"
  module_version   = fileexists(local.version_file) ? file(local.version_file) : ""

  # The integration signs in with the created user's key, so without a created
  # user there is nothing to create it with.
  create_integration = var.create_integration && var.create_user

  # Region-independent. Each region's Object Storage permission (for the
  # lifecycle rule) is created by modules/region, so this module never needs
  # the list of regions.
  service_statements = [
    # Connector Hub writes the audit files into the bucket.
    "Allow any-user to manage objects in compartment id ${local.compartment_ocid} where all {request.principal.type='serviceconnector', target.bucket.name='${local.resource_name}', request.principal.compartment.id='${local.compartment_ocid}'}",
    # Events pushes the "object created" notifications onto the stream.
    "Allow service cloudEvents to use stream-push in compartment id ${local.compartment_ocid}",
  ]

  reader_statements = [
    "Allow group id ${local.group_ocid} to inspect streams in compartment id ${local.compartment_ocid}",
    "Allow group id ${local.group_ocid} to use stream-pull in compartment id ${local.compartment_ocid}",
    "Allow group id ${local.group_ocid} to read buckets in compartment id ${local.compartment_ocid} where target.bucket.name='${local.resource_name}'",
    "Allow group id ${local.group_ocid} to read objects in compartment id ${local.compartment_ocid} where target.bucket.name='${local.resource_name}'",
    "Allow group id ${local.group_ocid} to read serviceconnectors in compartment id ${local.compartment_ocid}",
    # Connector Hub metrics (bytes and messages read and written, errors, freshness).
    "Allow group id ${local.group_ocid} to read metrics in compartment id ${local.compartment_ocid} where target.metrics.namespace='oci_service_connector_hub'",
  ]
}

# Suffix of the shared resource name, so the module can be applied more than
# once in a tenancy without name clashes.
resource "random_id" "suffix" {
  byte_length = 3
}

# Compartment that holds nothing but the audit-log resources of every region.
# Compartments are global, so one covers all regions. Every policy below is
# scoped to it.
resource "oci_identity_compartment" "audit" {
  compartment_id = length(var.parent_compartment_id) > 0 ? var.parent_compartment_id : var.tenancy_id
  name           = local.resource_name
  description    = "Resources of the Lacework FortiCNAPP OCI audit-log integration"
  enable_delete  = true
  freeform_tags  = var.freeform_tags
}

# User, group and API signing key that Lacework FortiCNAPP signs in with. OCI
# has no roles: as for the OCI configuration integration, the user's group
# carries the permissions. Skipped when create_user is false.
module "lacework_oci_credentials" {
  source        = "lacework/iam-user/oci"
  version       = "~> 0.3"
  create        = var.create_user
  tenancy_id    = var.tenancy_id
  email         = var.user_email
  user_name     = local.resource_name
  group_name    = local.resource_name
  freeform_tags = var.freeform_tags
}

# Lets Connector Hub and Events run the regional resources. Policies are
# global, so this covers every region.
resource "oci_identity_policy" "services" {
  compartment_id = local.compartment_ocid
  name           = "${local.resource_name}-services"
  description    = "Lets Connector Hub and Events run the Lacework FortiCNAPP audit-log resources"
  statements     = local.service_statements
  freeform_tags  = var.freeform_tags
}

# Read access of the integration's group to the streams, the audit bucket, the
# connectors and their metrics, all inside the audit compartment.
resource "oci_identity_policy" "reader" {
  compartment_id = local.compartment_ocid
  name           = "${local.resource_name}-reader"
  description    = "Read access of Lacework FortiCNAPP to the audit-log bucket, stream and connector"
  statements     = local.reader_statements
  freeform_tags  = var.freeform_tags
}

# Checks between inputs. A variable validation cannot read another variable
# before Terraform 1.9, so they live here; a failed check stops the plan.
resource "terraform_data" "input_checks" {
  lifecycle {
    precondition {
      condition     = var.create_user || length(var.existing_group_id) > 0
      error_message = "Set existing_group_id when create_user is false."
    }
    precondition {
      condition     = !var.create_user || length(var.user_email) > 0
      error_message = "Set user_email when create_user is true."
    }
  }
}

# The one grant outside the compartment: `inspect tenancies` only exists at the
# root. It covers reading the tenancy and its region subscriptions, nothing else.
resource "oci_identity_policy" "tenancy" {
  count          = var.create_tenancy_policy ? 1 : 0
  compartment_id = var.tenancy_id
  name           = "${local.resource_name}-tenancy"
  description    = "Lets Lacework FortiCNAPP list the regions the tenancy is subscribed to"
  statements     = ["Allow group id ${local.group_ocid} to inspect tenancies in tenancy"]
  freeform_tags  = var.freeform_tags
}

# A new compartment and new policies take a while to reach every region. The
# compartment_ocid output waits for this, so modules/region does too.
resource "time_sleep" "wait_time" {
  create_duration = var.wait_time

  depends_on = [
    oci_identity_compartment.audit,
    oci_identity_policy.services,
  ]
}

# Name of the tenancy, which the integration stores next to its OCID.
data "oci_identity_tenancy" "this" {
  count      = local.create_integration ? 1 : 0
  tenancy_id = var.tenancy_id
}

# Home region of the tenancy, by name.
data "oci_identity_region_subscriptions" "home" {
  count      = local.create_integration ? 1 : 0
  tenancy_id = var.tenancy_id

  filter {
    name   = "is_home_region"
    values = [true]
  }
}

# The Lacework FortiCNAPP integration. Creating it makes Lacework FortiCNAPP
# sign in with the new key and look up the home region's stream by name, so it
# waits for the IAM resources to settle and for that stream to exist.
resource "lacework_integration_oci_al_os" "this" {
  count          = local.create_integration ? 1 : 0
  name           = var.integration_name
  tenant_id      = var.tenancy_id
  tenant_name    = data.oci_identity_tenancy.this[0].name
  home_region    = data.oci_identity_region_subscriptions.home[0].region_subscriptions[0].region_name
  user_ocid      = module.lacework_oci_credentials.user_ocid
  compartment_id = local.compartment_ocid
  resource_name  = local.resource_name

  credentials {
    fingerprint = module.lacework_oci_credentials.user_public_key_fingerprint
    private_key = module.lacework_oci_credentials.user_private_key_pem
  }

  lifecycle {
    # Reading the variable here is also what makes the integration wait for the stream.
    precondition {
      condition     = length(var.home_region_stream_ocid) > 0
      error_message = "Set home_region_stream_ocid to the stream_ocid output of the home region's modules/region block, or set create_integration to false."
    }
  }

  depends_on = [
    time_sleep.wait_time,
    oci_identity_policy.reader,
    oci_identity_policy.tenancy,
  ]
}

# Reports the module name and version to Lacework.
data "lacework_metric_module" "lwmetrics" {
  name    = local.module_name
  version = local.module_version
}
