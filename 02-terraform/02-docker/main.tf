terraform {
  required_providers {
    docker = {
        source = "kreuzwerker/docker"
        version = "~> 4.7"
    }
  }
}

resource "docker_image" "nginx" {
    name = "nginx:alpine"
}

resource "docker_container" "web" {
    name = "nginx2"
    image = docker_image.nginx.image_id
    ports {
      internal = 80
      external = 8080
    }
}

moved {
  from = docker_container.my_nginx
  to = docker_container.web
}