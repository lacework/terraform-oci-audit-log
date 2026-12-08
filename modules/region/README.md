# Audit-log resources of one region

Creates, in the region of the oci provider passed to it, the resources that copy the tenancy's audit log into a
bucket and announce every new file on a stream:

| Resource | Settings |
| --- | --- |
| Bucket | private, object events on, objects deleted after `object_retention_days` (7) |
| Connector | source `<tenancy>/_Audit_Include_Subcompartment`, target the bucket with prefix `audit`, batch 1 MB / 60 s |
| Stream | 1 partition, `stream_retention_hours` (120) retention |
| Events rule | `com.oraclecloud.objectstorage.createobject` on the bucket, sent to the stream |

Apply it once per region, after the root module, with the root module's `compartment_ocid` and `resource_name`
outputs. See the [root README](../../README.md) and the [examples](../../examples).

On destroy, the module empties the bucket with the OCI CLI before deleting it, because OCI refuses to delete a
bucket that holds objects. See [Destroying](../../README.md#destroying) in the root README.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.4 |
| <a name="requirement_oci"></a> [oci](#requirement\_oci) | >= 5.2.0 |
| <a name="requirement_time"></a> [time](#requirement\_time) | ~> 0.9 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_oci"></a> [oci](#provider\_oci) | >= 5.2.0 |
| <a name="provider_oci.home"></a> [oci.home](#provider\_oci.home) | >= 5.2.0 |
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |
| <a name="provider_time"></a> [time](#provider\_time) | ~> 0.9 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [oci_events_rule.object_created](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/events_rule) | resource |
| [oci_identity_policy.objectstorage](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_policy) | resource |
| [oci_objectstorage_bucket.audit](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/objectstorage_bucket) | resource |
| [oci_objectstorage_object_lifecycle_policy.audit](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/objectstorage_object_lifecycle_policy) | resource |
| [oci_sch_service_connector.audit](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/sch_service_connector) | resource |
| [oci_streaming_stream.notifications](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/streaming_stream) | resource |
| [terraform_data.empty_bucket](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [time_sleep.policy_propagation](https://registry.terraform.io/providers/hashicorp/time/latest/docs/resources/sleep) | resource |
| [oci_identity_regions.all](https://registry.terraform.io/providers/oracle/oci/latest/docs/data-sources/identity_regions) | data source |
| [oci_objectstorage_namespace.this](https://registry.terraform.io/providers/oracle/oci/latest/docs/data-sources/objectstorage_namespace) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_compartment_id"></a> [compartment\_id](#input\_compartment\_id) | OCID of the audit compartment, the `compartment_ocid` output of the root module | `string` | n/a | yes |
| <a name="input_freeform_tags"></a> [freeform\_tags](#input\_freeform\_tags) | Freeform tags for the resources | `map(string)` | `{}` | no |
| <a name="input_object_retention_days"></a> [object\_retention\_days](#input\_object\_retention\_days) | Days after which audit files are deleted from the bucket | `number` | `7` | no |
| <a name="input_resource_name"></a> [resource\_name](#input\_resource\_name) | Shared resource name, the `resource_name` output of the root module | `string` | n/a | yes |
| <a name="input_stream_retention_hours"></a> [stream\_retention\_hours](#input\_stream\_retention\_hours) | Retention of the notification stream, 24 to 168 hours | `number` | `120` | no |
| <a name="input_tenancy_id"></a> [tenancy\_id](#input\_tenancy\_id) | OCID of the tenancy whose audit log is collected | `string` | n/a | yes |
| <a name="input_wait_time"></a> [wait\_time](#input\_wait\_time) | Time to wait after the region's policy is created, before the lifecycle rule that needs it. The policy is created in the home region; in tests it took about 70 s to reach another region | `string` | `"120s"` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_bucket_name"></a> [bucket\_name](#output\_bucket\_name) | Name of the audit bucket |
| <a name="output_bucket_namespace"></a> [bucket\_namespace](#output\_bucket\_namespace) | Object Storage namespace of the tenancy |
| <a name="output_region"></a> [region](#output\_region) | Region of the resources |
| <a name="output_service_connector_ocid"></a> [service\_connector\_ocid](#output\_service\_connector\_ocid) | OCID of the connector. Audit files are stored under `audit/<this OCID>/` |
| <a name="output_stream_ocid"></a> [stream\_ocid](#output\_stream\_ocid) | OCID of the notification stream |
<!-- END_TF_DOCS -->
