terraform {
  required_version = ">= 1.4"

  required_providers {
    lacework = {
      source  = "lacework/lacework"
      version = "~> 2.0"
    }
    oci = {
      source  = "oracle/oci"
      version = ">= 5.2.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.0"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.9"
    }
  }
}
