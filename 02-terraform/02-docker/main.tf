terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 4.7"
    }
  }
}

resource "docker_image" "nginx" {
  name = "nginx:alpine"
}

resource "docker_container" "web" {
  count = 2
  name  = "${local.container_name}-${count.index}"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = var.external_port + count.index
  }
}

resource "docker_container" "site" {
  for_each = { blog = 9001, admin = 9002 }
  name     = "site-${each.key}"
  image    = docker_image.nginx.image_id

  ports {
    internal = 80
    external = each.value
  }

}

moved {
  from = docker_container.my_nginx
  to   = docker_container.web
}


