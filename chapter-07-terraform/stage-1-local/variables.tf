variable "app_source_dir" {
  description = "Folder with the Dockerfile to build, relative to this folder."
  type        = string
  default     = "../../chapter-06-docker"
}

variable "image_tag" {
  description = "Version label for the image."
  type        = string
  default     = "ch07-local"
}

variable "host_port" {
  description = "Port on your laptop that forwards to the API."
  type        = number
  default     = 5000

  validation {
    condition     = var.host_port >= 1024 && var.host_port <= 65535
    error_message = "Use a port between 1024 and 65535."
  }
}
