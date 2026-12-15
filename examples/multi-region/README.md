# Multi-Region Example

Sets up audit-log collection in two regions. The root module is applied once with a provider for the
tenancy's home region; `modules/region` is applied once per region, each with a provider for that region.

The root module also creates the Lacework FortiCNAPP integration. It takes the `stream_ocid` output of the home
region's block as `home_region_stream_ocid`, so the integration is created after that stream.

All regions share one resource name, so Lacework FortiCNAPP finds a new region's stream without any change to
the integration.

Each `modules/region` block takes two providers: `oci`, the region's own, and `oci.home`, the home region's,
where the region's Object Storage policy is created.

To add a region:

1. Add a provider alias for it and a `modules/region` block that uses the alias.
2. Run `terraform apply`.

Without this configuration's Terraform state, see [add-region-config](../add-region-config).

Terraform cannot create provider configurations from a list, which is why step 2 is needed.
