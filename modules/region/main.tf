# Audit-log resources of one region. The region is the one of the oci provider
# passed to this module; the oci.home provider must point at the tenancy's home
# region, where the region's policy is created. Every resource carries the same
# name in every region: Lacework FortiCNAPP finds a region's stream by that name.
#
# The module only needs the root module's compartment and resource name, so a
# region can be added later without the root module's Terraform state.

locals {
  # Fixed: in tests, larger batches lowered the connector's throughput.
  batch_rollover_size_mbs = 1
  batch_rollover_time_ms  = 60000
  object_prefix           = "audit"

  # The region comes from the bucket's OCID, so it always matches the provider.
  # The OCID's fourth part is the region key in older regions
  # (ocid1.bucket.oc1.phx.<id>) and the region name in newer ones
  # (ocid1.bucket.oc1.us-sanjose-1.<id>).
  region_part = lower(split(".", oci_objectstorage_bucket.audit.bucket_id)[3])
  region_name = one([
    for r in data.oci_identity_regions.all.regions : r.name
    if lower(r.name) == local.region_part || lower(r.key) == local.region_part
  ])
}

# All OCI regions, to turn the bucket's region key into the region name.
data "oci_identity_regions" "all" {}

# No compartment_id: with the tenancy OCID the lookup needs `inspect tenancies`,
# and without it the provider returns null instead of an error. The caller's own
# tenancy is the one the module applies to.
data "oci_objectstorage_namespace" "this" {}

# Private bucket the connector writes the audit files to. Object events are on,
# so every new file emits an "object created" event.
resource "oci_objectstorage_bucket" "audit" {
  compartment_id        = var.compartment_id
  namespace             = data.oci_objectstorage_namespace.this.namespace
  name                  = var.resource_name
  access_type           = "NoPublicAccess"
  object_events_enabled = true
  freeform_tags         = var.freeform_tags
}

# Lets this region's Object Storage delete files in the bucket, which the
# lifecycle rule needs. One policy per region, created in the home region
# because OCI only accepts IAM changes there.
resource "oci_identity_policy" "objectstorage" {
  provider       = oci.home
  compartment_id = var.compartment_id
  name           = "${var.resource_name}-${local.region_name}"
  description    = "Lets Object Storage in ${local.region_name} delete old audit files of bucket ${var.resource_name}"
  statements = [
    "Allow service objectstorage-${local.region_name} to manage object-family in compartment id ${var.compartment_id} where target.bucket.name='${var.resource_name}'",
  ]
  freeform_tags = var.freeform_tags
}

# A new policy takes a while to reach other regions; creating the lifecycle
# rule earlier fails with InsufficientServicePermissions.
resource "time_sleep" "policy_propagation" {
  create_duration = var.wait_time

  depends_on = [oci_identity_policy.objectstorage]
}

# Deletes audit files after object_retention_days. Lacework FortiCNAPP reads
# each file within minutes; the retention only covers outages.
resource "oci_objectstorage_object_lifecycle_policy" "audit" {
  namespace = data.oci_objectstorage_namespace.this.namespace
  bucket    = oci_objectstorage_bucket.audit.name

  depends_on = [time_sleep.policy_propagation]

  rules {
    name        = "delete-after-${var.object_retention_days}-days"
    action      = "DELETE"
    time_amount = var.object_retention_days
    time_unit   = "DAYS"
    is_enabled  = true
  }
}

# One-partition stream that carries only the "new file" notifications, about
# 1 KB each. Lacework FortiCNAPP finds it by name and reads it.
resource "oci_streaming_stream" "notifications" {
  compartment_id     = var.compartment_id
  name               = var.resource_name
  partitions         = 1
  retention_in_hours = var.stream_retention_hours
  freeform_tags      = var.freeform_tags
}

# Sends the bucket's "object created" events to the stream.
resource "oci_events_rule" "object_created" {
  compartment_id = var.compartment_id
  display_name   = var.resource_name
  description    = "Sends new audit files of bucket ${var.resource_name} to the notification stream"
  is_enabled     = true
  freeform_tags  = var.freeform_tags

  condition = jsonencode({
    eventType = ["com.oraclecloud.objectstorage.createobject"]
    data = {
      additionalDetails = {
        bucketName = [oci_objectstorage_bucket.audit.name]
      }
    }
  })

  actions {
    actions {
      action_type = "OSS"
      is_enabled  = true
      stream_id   = oci_streaming_stream.notifications.id
    }
  }
}

# Empties the bucket when the module is destroyed. OCI refuses to delete a
# bucket that holds objects, and the connector keeps it full. The connector
# depends on this resource, so on destroy the order is connector, this, bucket.
# It needs the OCI CLI, configured for the tenancy (`OCI_CLI_PROFILE` picks a
# profile). Without it, deleting the bucket fails and the printed command
# empties it by hand; `terraform destroy` then finishes on the next run.
resource "terraform_data" "empty_bucket" {
  input = {
    region    = local.region_name
    namespace = data.oci_objectstorage_namespace.this.namespace
    bucket    = oci_objectstorage_bucket.audit.name
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      recipe="oci os object bulk-delete --force --region ${self.output.region} --namespace-name ${self.output.namespace} --bucket-name ${self.output.bucket}"
      if ! command -v oci >/dev/null 2>&1; then
        echo "OCI CLI not found, so bucket ${self.output.bucket} was not emptied. If deleting it fails, run: $recipe" >&2
        exit 0
      fi
      $recipe || echo "Emptying bucket ${self.output.bucket} failed. If deleting it fails, run: $recipe" >&2
      exit 0
    EOT
  }

  depends_on = [oci_objectstorage_bucket.audit]
}

# Copies the audit log of the whole tenancy (every compartment, this region)
# into the bucket as gzip files.
resource "oci_sch_service_connector" "audit" {
  compartment_id = var.compartment_id
  display_name   = var.resource_name
  description    = "Copies the tenancy audit log to bucket ${var.resource_name}"
  freeform_tags  = var.freeform_tags

  source {
    kind = "logging"

    log_sources {
      compartment_id = var.tenancy_id
      log_group_id   = "_Audit_Include_Subcompartment"
    }
  }

  target {
    kind                       = "objectStorage"
    namespace                  = data.oci_objectstorage_namespace.this.namespace
    bucket                     = oci_objectstorage_bucket.audit.name
    object_name_prefix         = local.object_prefix
    batch_rollover_size_in_mbs = local.batch_rollover_size_mbs
    batch_rollover_time_in_ms  = local.batch_rollover_time_ms
  }

  # The rule must exist before the first file lands, or its notification is
  # lost. empty_bucket must be destroyed after the connector, so it depends on it.
  depends_on = [oci_events_rule.object_created, terraform_data.empty_bucket]
}
