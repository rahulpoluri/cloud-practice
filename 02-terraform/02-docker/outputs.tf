output "url" {
  description = "where the app is reachable"
  value       = "http://localhost:${var.external_port}"
}

output "network_driver" {
  value = data.docker_network.bridge.driver
}