terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "3.6.2"
    }
  }
  backend "http" {}
}

provider "docker" {
  host = "ssh://${var.ssh_user}@${var.deploy_host}:22"

  registry_auth {
    address  = var.registry_host
    username = var.registry_user
    password = var.registry_pass
  }
}

# Application images
resource "docker_image" "service" {
  name = "${var.registry_host}/devdojo/service/api:${var.service_version}"
}

resource "docker_image" "frontend" {
  name = "${var.registry_host}/devdojo/frontend:${var.frontend_version}"
}

resource "docker_image" "java_compiler" {
  name = "${var.registry_host}/devdojo/service/compiler-java:${var.service_version}"
}

resource "docker_image" "javascript_compiler" {
  name = "${var.registry_host}/devdojo/service/compiler-js:${var.service_version}"
}

resource "docker_image" "python_compiler" {
  name = "${var.registry_host}/devdojo/service/compiler-py:${var.service_version}"
}

resource "docker_image" "flyway" {
  name = "flyway"

  build {
    context    = "${path.module}/flyway"
    dockerfile = "Dockerfile"
  }
}

resource "docker_image" "rabbitmq" {
  name = "my-rabbit:latest"
  build {
    context = "${path.module}/rabbitmq"
  }
}

resource "docker_image" "caddy" {
  name = "my-caddy:latest"
  build {
    context = "${path.module}/caddy"
  }
}

resource "docker_image" "redis" {
  name = "custom_redis"
  build {
    context = "${path.module}/redis"
  }
}

# Needed for Caddy
resource "docker_network" "devdojo" {
  name = "devdojo"
}

resource "docker_volume" "caddy_config" {
  name = "caddy_config"
}

resource "docker_volume" "redis_config" {
  name = "redis_config"
}

resource "docker_volume" "flyway" {
  name = "flyway"
}

resource "docker_volume" "postgres" {
  name = "postgres"
}

resource "docker_container" "caddy" {
  name  = "caddy"
  image = docker_image.caddy.image_id
  env   = ["SITE_HOST=${var.deploy_host}"]

  networks_advanced {
    name = docker_network.devdojo.name
  }

  ports {
    internal = 80
    external = 80
  }

  ports {
    internal = 443
    external = 443
  }

  ports {
    internal = 443
    external = 443
    protocol = "udp"
  }

  volumes {
    host_path      = "/opt/devdojo/caddy-data"
    container_path = "/data"
  }

  volumes {
    volume_name    = docker_volume.caddy_config.name
    container_path = "/config"
  }

  depends_on = [
    docker_container.frontend
  ]
}

# Service Setup
resource "docker_container" "service_container" {
  name  = "devdojo-service"
  image = docker_image.service.image_id

  networks_advanced {
    name = docker_network.devdojo.name
  }

  restart = "unless-stopped"

  env = [
    "SPRING_DATASOURCE_URL=jdbc:postgresql://postgres:5432/postgres",
    "SPRING_DATASOURCE_USERNAME=${var.postgres_user}",
    "SPRING_DATASOURCE_PASSWORD=${var.postgres_pass}",
    "SPRING_JPA_PROPERTIES_HIBERNATE_DEFAULT_SCHEMA=devdojo",
    "SPRING_JPA_PROPERTIES_HIBERNATE_FORMAT_SQL=true",
    "SPRING_JPA_SHOW_SQL=false",
    "SPRING_FLYWAY_SCHEMAS=devdojo",
    "SPRING_FLYWAY_ENABLED=false",

    "SPRING_DATA_REDIS_DATABASE=0",
    "SPRING_DATA_REDIS_HOST=redis",
    "SPRING_DATA_REDIS_PORT=6379",
    "SPRING_DATA_REDIS_PASSWORD=${var.redis_pass}",
    "SPRING_DATA_REDIS_TIMEOUT=60000",

    "SPRING_RABBITMQ_HOST=rabbitmq",
    "SPRING_RABBITMQ_USERNAME=${var.rabbit_user}",
    "SPRING_RABBITMQ_PASSWORD=${var.rabbit_pass}"
  ]
}

# Frontend setup
resource "docker_container" "frontend" {
  name  = "devdojo-frontend"
  image = docker_image.frontend.image_id

  networks_advanced {
    name = docker_network.devdojo.name
  }

  restart = "unless-stopped"

  depends_on = [
    docker_container.service_container
  ]
}

# Java compiler setup
resource "docker_container" "java_container" {
  count = var.compiler_count
  name  = "devdojo-java-compiler-${count.index}"
  image = docker_image.java_compiler.image_id

  networks_advanced {
    name = docker_network.devdojo.name
  }

  env = [
    "RABBIT_HOST=rabbitmq",
    "RABBIT_PORT=5672",
    "RABBIT_USERNAME=${var.rabbit_user}",
    "RABBIT_PASSWORD=${var.rabbit_pass}",
    "RABBIT_VIRTUAL_HOST=icarus",
    "COMPILER_TOKEN=${var.compiler_token_java}"
  ]

  restart = "unless-stopped"

  depends_on = [
    docker_container.rabbitmq
  ]
}

# Javascript compiler setup
resource "docker_container" "javascript_compiler" {
  count = var.compiler_count
  name  = "devdojo-javascript-compiler-${count.index}"
  image = docker_image.javascript_compiler.image_id

  networks_advanced {
    name = docker_network.devdojo.name
  }

  env = [
    "RABBIT_HOST=rabbitmq",
    "RABBIT_PORT=5672",
    "RABBIT_USERNAME=${var.rabbit_user}",
    "RABBIT_PASSWORD=${var.rabbit_pass}",
    "RABBIT_VIRTUAL_HOST=icarus",
    "COMPILER_TOKEN=${var.compiler_token_javascript}"
  ]

  restart = "unless-stopped"

  depends_on = [
    docker_container.rabbitmq
  ]
}

# Python compiler setup
resource "docker_container" "python_compiler" {
  count = var.compiler_count
  name  = "devdojo-python-compiler-${count.index}"
  image = docker_image.python_compiler.image_id

  networks_advanced {
    name = docker_network.devdojo.name
  }

  env = [
    "RABBIT_HOST=rabbitmq",
    "RABBIT_PORT=5672",
    "RABBIT_USERNAME=${var.rabbit_user}",
    "RABBIT_PASSWORD=${var.rabbit_pass}",
    "RABBIT_VIRTUAL_HOST=icarus",
    "COMPILER_TOKEN=${var.compiler_token_python}"
  ]

  restart = "unless-stopped"

  depends_on = [
    docker_container.rabbitmq
  ]
}

# Redis
resource "docker_container" "redis" {
  name  = "redis"
  image = docker_image.redis.image_id

  networks_advanced {
    name = docker_network.devdojo.name
  }

  restart = "unless-stopped"

  command = [
    "redis-server", "/etc/redis/redis.conf",
    "--appendonly", "yes"
  ]

  ports {
    internal = 6379
  }
}

resource "local_file" "redis_conf" {
  filename = "${path.module}/redis/redis.conf"
  content = templatefile("${path.module}/redis/redis.conf.temp", {
    redis_password = var.redis_pass
  })
}

# RabbitMQ
resource "docker_container" "rabbitmq" {
  name  = "rabbitmq"
  image = docker_image.rabbitmq.image_id

  networks_advanced {
    name = docker_network.devdojo.name
  }

  ports {
    internal = 5672
  }

  ports {
    internal = 15672
  }

  env = [
    "RABBITMQ_DEFAULT_USER=${var.rabbit_user}",
    "RABBITMQ_DEFAULT_PASS=${var.rabbit_pass}",
    "RABBITMQ_DEFAULT_VHOST=icarus"
  ]

  restart = "unless-stopped"
}

# Postgres
resource "docker_container" "postgres" {
  name  = "postgres"
  image = "postgres:15.17-alpine3.23"

  networks_advanced {
    name = docker_network.devdojo.name
  }

  volumes {
    host_path      = "/opt/devdojo/postgres-data"
    container_path = "/var/lib/postgresql/data"
  }

  env = [
    "POSTGRES_DB=postgres",
    "POSTGRES_USER=${var.postgres_user}",
    "POSTGRES_PASSWORD=${var.postgres_pass}"
  ]

  ports {
    internal = 5432
  }
}

resource "docker_container" "flyway" {
  name  = "flyway"
  image = docker_image.flyway.image_id

  networks_advanced {
    name = docker_network.devdojo.name
  }

  volumes {
    volume_name    = docker_volume.flyway.name
    container_path = "/flyway/sql"
  }

  command = [
    "-connectRetries=10",
    "-url=jdbc:postgresql://postgres:5432/postgres",
    "-user=${var.postgres_user}",
    "-password=${var.postgres_pass}",
    "-schemas=devdojo",
    "migrate"
  ]

  depends_on = [
    docker_container.postgres
  ]
}
