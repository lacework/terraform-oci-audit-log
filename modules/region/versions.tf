terraform {
  required_version = ">= 1.3"

  required_providers {
    oci = {
      source                = "oracle/oci"
      version               = ">= 5.2.0"
      configuration_aliases = [oci.home]
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.9"
    }
  }
}
