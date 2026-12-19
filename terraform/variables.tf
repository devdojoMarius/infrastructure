variable "deploy_host" {
  description = "DNS name used for SSH and the public Caddy site"
  type        = string
}

variable "ssh_user" {
  description = "SSH account with access to Docker on the deployment host"
  type        = string
}

variable "registry_host" {
  description = "Container registry hostname without a URL scheme or trailing slash"
  type        = string
}

variable "registry_user" {
  type      = string
  sensitive = true
}

variable "registry_pass" {
  type      = string
  sensitive = true
}

variable "postgres_pass" {
  type      = string
  sensitive = true
}

variable "rabbit_pass" {
  type      = string
  sensitive = true
}

variable "compiler_token_java" {
  type      = string
  sensitive = true
}

variable "compiler_token_python" {
  type      = string
  sensitive = true
}

variable "compiler_token_javascript" {
  type      = string
  sensitive = true
}

variable "service_version" {
  type    = string
  default = "2.5.3"
}

variable "frontend_version" {
  type    = string
  default = "2.2.2"
}

variable "compiler_count" {
  type    = number
  default = 3
}

variable "postgres_user" {
  type      = string
  sensitive = false
}

variable "rabbit_user" {
  type      = string
  sensitive = false
}

variable "redis_pass" {
  type        = string
  description = "Password for Redis"
  sensitive   = true
}
