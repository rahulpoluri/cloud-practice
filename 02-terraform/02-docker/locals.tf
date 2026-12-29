locals {
  container_name = "web-${var.external_port}"
  environment    = var.external_port == 9090 ? "prod" : "test"
}
