terraform { required_version = ">= 1.6" required_providers { oci = { source = "oracle/oci", version = "~> 8.18" } } }

provider "oci" { region = var.primary_region }
provider "oci" { alias = "secondary" region = var.secondary_region }
