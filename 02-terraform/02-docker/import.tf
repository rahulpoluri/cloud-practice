import {
  to = docker_container.legacy
  id = "54c0799816c015c23a17b3c6cab49d48d4637091a46907ebfb3231efafe0549c"
}

resource "docker_container" "legacy" {
  name  = "legacy"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = 9300
  }

  lifecycle {
    ignore_changes = [image, env, ports]
  }
}

