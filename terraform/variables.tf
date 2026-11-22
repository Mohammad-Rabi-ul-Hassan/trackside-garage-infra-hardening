variable "circuit_id" {
  description = "Race weekend circuit identifier tagged onto deployed garage resources"
  type        = string
  default     = "silverstone-gp"
}

variable "telemetry_memory_mb" {
  description = "Hard RAM limit (MB) for telemetry and factory containers"
  type        = number
  default     = 128
}

variable "client_memory_mb" {
  description = "Hard RAM limit (MB) for engineering and guest probe containers"
  type        = number
  default     = 64
}