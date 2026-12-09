output "region" {
  value       = local.region_name
  description = "Region of the resources"
}

output "bucket_name" {
  value       = oci_objectstorage_bucket.audit.name
  description = "Name of the audit bucket"
}

output "bucket_namespace" {
  value       = data.oci_objectstorage_namespace.this.namespace
  description = "Object Storage namespace of the tenancy"
}

output "stream_ocid" {
  value       = oci_streaming_stream.notifications.id
  description = "OCID of the notification stream"
}

output "service_connector_ocid" {
  value       = oci_sch_service_connector.audit.id
  description = "OCID of the connector. Audit files are stored under `audit/<this OCID>/`"
}
