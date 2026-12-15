<a href="https://lacework.com"><img src="https://techally-content.s3-us-west-1.amazonaws.com/public-content/lacework_logo_full.png" width="600"></a>

# terraform-oci-audit-log

[![GitHub release](https://img.shields.io/github/release/lacework/terraform-oci-audit-log.svg)](https://github.com/lacework/terraform-oci-audit-log/releases/)

A Terraform Module for configuring the OCI audit-log integration with Lacework FortiCNAPP for an OCI tenancy.

In every region, Connector Hub writes the audit log as small gzip files into a bucket. Each new file sends a
notification to a stream in the same region. FortiCNAPP reads the streams and downloads the files.

## Layout

| Path | Applied | Creates |
| --- | --- | --- |
| `.` (root module) | once, with a provider for the home region | the shared resource name, a dedicated compartment, a dedicated group, user and API signing key, the policies that cover every region, and the Lacework FortiCNAPP integration |
| `modules/region` | once per region, with a provider for that region (`oci`) and one for the home region (`oci.home`) | bucket, lifecycle rule, stream, events rule, connector, and the policy that lets the region's Object Storage run the lifecycle rule |

All resources are named `lacework-oci-audit-<6-character suffix>`, the same in every region. Lacework FortiCNAPP finds
each region's stream by that name, so the integration does not change when a region is added.

## Resources per region

| Resource | Settings |
| --- | --- |
| Bucket | private, object events on, objects deleted after 7 days |
| Connector | source `<tenancy>/_Audit_Include_Subcompartment`, target the bucket with prefix `audit`, batch 1 MB / 60 s |
| Stream | 1 partition, 120 hours retention |
| Events rule | `com.oraclecloud.objectstorage.createobject` on the bucket, sent to the stream |

## Usage

See [examples](examples): [default-config](examples/default-config) (home region only),
[existing-group-config](examples/existing-group-config), [multi-region](examples/multi-region) and
[add-region-config](examples/add-region-config). With two regions:

```hcl
module "lacework_oci_audit_log" {
  source    = "lacework/audit-log/oci"
  providers = { oci = oci.home }

  tenancy_id = var.tenancy_ocid
  user_email = "security@example.com"

  # us-ashburn-1 is the home region in this example.
  home_region_stream_ocid = module.us_ashburn_1.stream_ocid
}

module "us_ashburn_1" {
  source    = "lacework/audit-log/oci//modules/region"
  providers = { oci = oci.us_ashburn_1, oci.home = oci.home }

  tenancy_id     = var.tenancy_ocid
  compartment_id = module.lacework_oci_audit_log.compartment_ocid
  resource_name  = module.lacework_oci_audit_log.resource_name
}

module "us_phoenix_1" {
  source    = "lacework/audit-log/oci//modules/region"
  providers = { oci = oci.us_phoenix_1, oci.home = oci.home }

  tenancy_id     = var.tenancy_ocid
  compartment_id = module.lacework_oci_audit_log.compartment_ocid
  resource_name  = module.lacework_oci_audit_log.resource_name
}
```

### Adding a region

1. Add a provider alias for the region and a `modules/region` block that uses it.
2. Run `terraform apply`.

Terraform cannot create provider configurations from a list, which is why each region needs its own block.

The region block needs nothing from the root module's state except two values the integration also stores,
`compartment_ocid` (`COMPARTMENT_ID`) and `resource_name` (`RESOURCE_NAME`). Without the original state, add the
region from a separate configuration, as in [add-region-config](examples/add-region-config). Do not re-apply the
root module without its state: that creates a second compartment, user and name.

## Integration

The root module creates the Lacework FortiCNAPP integration (`lacework_integration_oci_al_os`), named
`integration_name`. One integration covers every region, and a tenancy can only have one.

Creating the integration makes Lacework FortiCNAPP sign in with the new key and look for the home region's stream,
so that stream must exist first. Pass the `stream_ocid` output of the home region's `modules/region` block as
`home_region_stream_ocid`; Terraform then creates the integration after the stream.

The module does not create the integration when:

- `create_integration` is false.
- `create_user` is false. The module then has no key for the integration to sign in with.

In both cases, create it yourself from the values below:

```hcl
resource "lacework_integration_oci_al_os" "audit_log" {
  name           = "OCI Audit Log"
  tenant_id      = module.lacework_oci_audit_log.tenancy_ocid
  tenant_name    = "my-tenancy"
  home_region    = "us-ashburn-1"
  user_ocid      = "ocid1.user.oc1..example"
  compartment_id = module.lacework_oci_audit_log.compartment_ocid
  resource_name  = module.lacework_oci_audit_log.resource_name

  credentials {
    fingerprint = "00:01:02:03:04:05:06:07:08:09:0a:0b:0c:0d:0e:0f"
    private_key = file("oci_api_key.pem")
  }

  # The home region's stream must exist first.
  depends_on = [module.us_ashburn_1]
}
```

| Integration field | Output |
| --- | --- |
| `TENANT_ID` | `tenancy_ocid` |
| `COMPARTMENT_ID` | `compartment_ocid` |
| `RESOURCE_NAME` | `resource_name` |
| `USER_OCID` | `user_ocid` |
| Fingerprint | `fingerprint` |
| Private key | `private_key` (sensitive, `terraform output -raw private_key`) |

## Permissions

### Isolation

- The module creates its own compartment, `lacework-oci-audit-<suffix>`, at the tenancy root or under
  `parent_compartment_id`. It holds only the bucket, stream, events rule and connector of each region.
- The module creates its own user and group. They are not shared with the OCI configuration integration, so
  neither integration gains the other's permissions.
- Every statement is scoped to that compartment, except `inspect tenancies`, which OCI only offers at the root.

### Granted to Lacework FortiCNAPP

| Statement | Scope | Used for |
| --- | --- | --- |
| `inspect tenancies` | tenancy | list the regions the tenancy is subscribed to |
| `inspect streams` | the audit compartment | find each region's notification stream by name |
| `use stream-pull` | the audit compartment | read the notifications |
| `read buckets` | the audit bucket | read the bucket's details |
| `read objects` | the audit bucket | list and download the audit files |
| `read serviceconnectors` | the audit compartment | check that the connector is active |
| `read metrics` | the audit compartment, namespace `oci_service_connector_hub` only | read the connector's volume, error and freshness metrics |

OCI has no roles: Lacework FortiCNAPP signs in as the user with an API signing key, and the statements are granted to the
user's group. The user, group and key are created through
[lacework/iam-user/oci](https://registry.terraform.io/modules/lacework/iam-user/oci). `create_user = false` grants
the statements to `existing_group_id` instead, which gives them to every user of that group.

### Granted to OCI services

| Statement | Used for |
| --- | --- |
| Connector Hub: `manage objects` in the audit bucket | write the audit files |
| Events: `use stream-push` in the audit compartment | send the "object created" notifications to the stream |
| Object Storage of each region: `manage object-family` in the audit bucket | delete files after the retention period; one policy per region, created by `modules/region` |

### Needed to apply the module

| Right | Needed for |
| --- | --- |
| manage compartments under the parent compartment | the audit compartment |
| manage policies in the audit compartment | the service and reader policies |
| manage policies in the tenancy | the `inspect tenancies` policy (skip with `create_tenancy_policy = false`) |
| manage users and groups | the user, group and API key (skip with `create_user = false`) |
| `read audit-events in tenancy` | creating a connector whose source is the tenancy audit log |
| `inspect tenancies` in the tenancy | reading the tenancy's name and home region for the integration (not needed when the integration is not created) |
| manage buckets, objects, streams, events rules and service connectors in the audit compartment | the regional resources |

## Destroying

`terraform destroy` removes everything, including the compartment. OCI refuses to delete a bucket that holds
objects, and the bucket always holds the last `object_retention_days` of audit files, so `modules/region` empties
it with the OCI CLI before deleting it. Run the destroy where the CLI is installed and configured for the
tenancy, such as Cloud Shell; `OCI_CLI_PROFILE` picks the profile.

Without the CLI, the destroy stops at the bucket with `409-BucketNotEmpty` after deleting the connector,
stream and events rule. Empty the bucket with the command printed next to the error and run `terraform destroy`
again:

```sh
oci os object bulk-delete --force --region <region> --namespace-name <namespace> --bucket-name <resource_name>
```

## Troubleshooting

A new compartment or policy can take a while to reach other regions, and creating a regional resource too early
fails with an authorization error, for example `InsufficientServicePermissions` on the lifecycle rule.
The integration is created after the same wait, for the new user, key and policies. The root
module waits `wait_time` (90 s by default) after creating the compartment and policies, and `modules/region`
waits its own `wait_time` (120 s by default) after creating the region's policy. If `terraform apply` still
fails, run it again, or raise `wait_time`.

Creating the integration fails with a `403` when the OCI audit-log integration is not enabled for the Lacework
FortiCNAPP account, or when the API key has no permission to create integrations.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.4 |
| <a name="requirement_lacework"></a> [lacework](#requirement\_lacework) | ~> 2.9 |
| <a name="requirement_oci"></a> [oci](#requirement\_oci) | >= 5.2.0 |
| <a name="requirement_random"></a> [random](#requirement\_random) | >= 3.0 |
| <a name="requirement_time"></a> [time](#requirement\_time) | ~> 0.9 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_lacework"></a> [lacework](#provider\_lacework) | ~> 2.9 |
| <a name="provider_oci"></a> [oci](#provider\_oci) | >= 5.2.0 |
| <a name="provider_random"></a> [random](#provider\_random) | >= 3.0 |
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |
| <a name="provider_time"></a> [time](#provider\_time) | ~> 0.9 |

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_lacework_oci_credentials"></a> [lacework\_oci\_credentials](#module\_lacework\_oci\_credentials) | lacework/iam-user/oci | ~> 0.3 |

## Resources

| Name | Type |
|------|------|
| [lacework_integration_oci_al_os.this](https://registry.terraform.io/providers/lacework/lacework/latest/docs/resources/integration_oci_al_os) | resource |
| [oci_identity_compartment.audit](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_compartment) | resource |
| [oci_identity_policy.reader](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_policy) | resource |
| [oci_identity_policy.services](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_policy) | resource |
| [oci_identity_policy.tenancy](https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/identity_policy) | resource |
| [random_id.suffix](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/id) | resource |
| [terraform_data.input_checks](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [time_sleep.wait_time](https://registry.terraform.io/providers/hashicorp/time/latest/docs/resources/sleep) | resource |
| [lacework_metric_module.lwmetrics](https://registry.terraform.io/providers/lacework/lacework/latest/docs/data-sources/metric_module) | data source |
| [oci_identity_region_subscriptions.home](https://registry.terraform.io/providers/oracle/oci/latest/docs/data-sources/identity_region_subscriptions) | data source |
| [oci_identity_tenancy.this](https://registry.terraform.io/providers/oracle/oci/latest/docs/data-sources/identity_tenancy) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_create_integration"></a> [create\_integration](#input\_create\_integration) | Create the Lacework FortiCNAPP integration. It is only created when `create_user` is true, because it signs in with the created user's key. Set to false to create the integration yourself from the outputs | `bool` | `true` | no |
| <a name="input_create_tenancy_policy"></a> [create\_tenancy\_policy](#input\_create\_tenancy\_policy) | Create the root-compartment policy that grants `inspect tenancies`. Set to false when applying without rights on the tenancy root; the group then needs that statement from elsewhere to list regions | `bool` | `true` | no |
| <a name="input_create_user"></a> [create\_user](#input\_create\_user) | Create a dedicated group, user and API signing key, the same way the OCI configuration integration does. Set to false to grant the permissions to `existing_group_id` instead; every user of that group then gets them | `bool` | `true` | no |
| <a name="input_existing_group_id"></a> [existing\_group\_id](#input\_existing\_group\_id) | OCID of the existing group that gets the read permissions. Required when `create_user` is false | `string` | `""` | no |
| <a name="input_freeform_tags"></a> [freeform\_tags](#input\_freeform\_tags) | Freeform tags for the compartment and IAM resources | `map(string)` | `{}` | no |
| <a name="input_home_region_stream_ocid"></a> [home\_region\_stream\_ocid](#input\_home\_region\_stream\_ocid) | The `stream_ocid` output of the `modules/region` block of the tenancy's home region. Required when the integration is created: creating it checks that this stream exists, so the integration has to wait for it | `string` | `""` | no |
| <a name="input_integration_name"></a> [integration\_name](#input\_integration\_name) | Name of the Lacework FortiCNAPP integration | `string` | `"TF OCI Audit Log"` | no |
| <a name="input_parent_compartment_id"></a> [parent\_compartment\_id](#input\_parent\_compartment\_id) | OCID of the compartment under which the dedicated audit compartment is created. Defaults to the tenancy root | `string` | `""` | no |
| <a name="input_resource_prefix"></a> [resource\_prefix](#input\_resource\_prefix) | Prefix of the shared resource name. A 6-character suffix is appended | `string` | `"lacework-oci-audit"` | no |
| <a name="input_tenancy_id"></a> [tenancy\_id](#input\_tenancy\_id) | OCID of the tenancy whose audit log is collected | `string` | n/a | yes |
| <a name="input_user_email"></a> [user\_email](#input\_user\_email) | Email of the created user. Required when `create_user` is true | `string` | `""` | no |
| <a name="input_wait_time"></a> [wait\_time](#input\_wait\_time) | Time to wait after the compartment and policies are created, before regional resources are created in them | `string` | `"90s"` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_compartment_ocid"></a> [compartment\_ocid](#output\_compartment\_ocid) | OCID of the created audit compartment |
| <a name="output_fingerprint"></a> [fingerprint](#output\_fingerprint) | Fingerprint of the created API signing key, null when `create_user` is false |
| <a name="output_group_ocid"></a> [group\_ocid](#output\_group\_ocid) | OCID of the group that holds the integration's permissions |
| <a name="output_integration_guid"></a> [integration\_guid](#output\_integration\_guid) | GUID of the created Lacework FortiCNAPP integration, null when it is not created |
| <a name="output_private_key"></a> [private\_key](#output\_private\_key) | Private key (PEM) of the created API signing key, null when `create_user` is false |
| <a name="output_resource_name"></a> [resource\_name](#output\_resource\_name) | Shared name of the bucket, stream, connector and events rule in every region |
| <a name="output_tenancy_ocid"></a> [tenancy\_ocid](#output\_tenancy\_ocid) | OCID of the tenancy |
| <a name="output_user_ocid"></a> [user\_ocid](#output\_user\_ocid) | OCID of the created user, null when `create_user` is false |
<!-- END_TF_DOCS -->
