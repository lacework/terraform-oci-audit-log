output "resource_name" {
  value       = local.resource_name
  description = "Shared name of the bucket, stream, connector and events rule in every region"
}

output "tenancy_ocid" {
  value       = var.tenancy_id
  description = "OCID of the tenancy"
}

output "compartment_ocid" {
  value       = local.compartment_ocid
  description = "OCID of the created audit compartment"

  # modules/region takes this value, so its resources wait for the compartment and the service policies.
  depends_on = [time_sleep.wait_time]
}

output "group_ocid" {
  value       = local.group_ocid
  description = "OCID of the group that holds the integration's permissions"
}

output "user_ocid" {
  value       = var.create_user ? module.lacework_oci_credentials.user_ocid : null
  description = "OCID of the created user, null when `create_user` is false"
}

output "fingerprint" {
  value       = var.create_user ? module.lacework_oci_credentials.user_public_key_fingerprint : null
  description = "Fingerprint of the created API signing key, null when `create_user` is false"
}

output "private_key" {
  value       = var.create_user ? module.lacework_oci_credentials.user_private_key_pem : null
  description = "Private key (PEM) of the created API signing key, null when `create_user` is false"
  sensitive   = true
}

output "integration_guid" {
  value       = local.create_integration ? lacework_integration_oci_al_os.this[0].intg_guid : null
  description = "GUID of the created Lacework FortiCNAPP integration, null when it is not created"
}
