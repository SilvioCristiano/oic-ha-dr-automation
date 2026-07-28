# REST API fallback

Use OCI request signing (OCI CLI `raw-request` or an SDK signer); never store bearer tokens or API keys in this repository. Resolve the current endpoint and request body from the official Integration API for the provider version in use. `failover_trigger` is not represented as a Terraform resource argument in this project because it must be validated against the service API and DR mode.
