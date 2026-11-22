# Runtime secret generation (stored locally in gitignored secrets/ folder)
resource "random_password" "pitwall_runtime_token" {
  length  = 32
  special = false
}

resource "local_sensitive_file" "pitwall_token_file" {
  content         = random_password.pitwall_runtime_token.result
  filename        = "${path.root}/../secrets/pitwall_token"
  file_permission = "0644"
}

# Build hardened Alpine images from Phase 1 Dockerfiles
resource "docker_image" "telemetry_node" {
  name = "f1-hardened-telemetry-node:1.0.0"

  build {
    context    = abspath("${path.root}/../docker/telemetry-node")
    dockerfile = "Dockerfile"
  }

  triggers = {
    dockerfile_sha = filesha256("${path.root}/../docker/telemetry-node/Dockerfile")
    app_sha        = filesha256("${path.root}/../docker/telemetry-node/app.py")
  }
}

resource "docker_image" "client_node" {
  name = "f1-hardened-client-node:1.0.0"

  build {
    context    = abspath("${path.root}/../docker/client-node")
    dockerfile = "Dockerfile"
  }

  triggers = {
    dockerfile_sha = filesha256("${path.root}/../docker/client-node/Dockerfile")
  }
}

# 1. Garage Telemetry Collector (Gateway between Engineering VLAN & Factory DMZ; zero internet egress)
resource "docker_container" "garage_telemetry_collector" {
  name  = "f1-garage-telemetry"
  image = docker_image.telemetry_node.image_id

  read_only     = true
  memory        = var.telemetry_memory_mb
  memory_swap   = var.telemetry_memory_mb
  cpu_shares    = 512
  security_opts = ["no-new-privileges:true"]

  capabilities {
    drop = ["ALL"]
  }

  tmpfs = {
    "/tmp" = "rw,noexec,nosuid,size=16m"
  }

  env = [
    "BIND_HOST=0.0.0.0",
    "BIND_PORT=8080",
    "NODE_ROLE=garage-telemetry-collector",
    "PITWALL_TOKEN_FILE=/run/secrets/pitwall_token",
  ]

  volumes {
    host_path      = abspath(local_sensitive_file.pitwall_token_file.filename)
    container_path = "/run/secrets/pitwall_token"
    read_only      = true
  }

  networks_advanced {
    name         = docker_network.garage_telemetry_vlan.name
    ipv4_address = "172.30.10.10"
  }
  networks_advanced {
    name         = docker_network.engineering_vlan.name
    ipv4_address = "172.30.20.20"
  }
  networks_advanced {
    name         = docker_network.factory_dmz_vlan.name
    ipv4_address = "172.30.40.20"
  }

  restart = "unless-stopped"
}

# 2. Factory Cloud Ingest Node (Reachable ONLY via Factory DMZ uplink; isolated from laptops & guests)
resource "docker_container" "factory_cloud_ingest" {
  name  = "f1-factory-ingest"
  image = docker_image.telemetry_node.image_id

  read_only     = true
  memory        = var.telemetry_memory_mb
  memory_swap   = var.telemetry_memory_mb
  cpu_shares    = 512
  security_opts = ["no-new-privileges:true"]

  capabilities {
    drop = ["ALL"]
  }

  tmpfs = {
    "/tmp" = "rw,noexec,nosuid,size=16m"
  }

  env = [
    "BIND_HOST=0.0.0.0",
    "BIND_PORT=8080",
    "NODE_ROLE=factory-cloud-ingest",
    "PITWALL_TOKEN_FILE=/run/secrets/pitwall_token",
  ]

  volumes {
    host_path      = abspath(local_sensitive_file.pitwall_token_file.filename)
    container_path = "/run/secrets/pitwall_token"
    read_only      = true
  }

  networks_advanced {
    name         = docker_network.factory_dmz_vlan.name
    ipv4_address = "172.30.40.10"
  }

  restart = "unless-stopped"
}

# 3. Race Engineering Laptop (Can reach Garage Telemetry :8080; BLOCKED from Factory DMZ & Internet)
resource "docker_container" "engineering_laptop" {
  name  = "f1-engineering-laptop"
  image = docker_image.client_node.image_id

  read_only     = true
  memory        = var.client_memory_mb
  memory_swap   = var.client_memory_mb
  cpu_shares    = 256
  security_opts = ["no-new-privileges:true"]

  capabilities {
    drop = ["ALL"]
  }

  networks_advanced {
    name         = docker_network.engineering_vlan.name
    ipv4_address = "172.30.20.10"
  }

  restart = "unless-stopped"
}

# 4. Guest / Media Device (Strictly isolated on Guest VLAN; BLOCKED from all internal garage subnets)
resource "docker_container" "guest_media_device" {
  name  = "f1-guest-media"
  image = docker_image.client_node.image_id

  read_only     = true
  memory        = var.client_memory_mb
  memory_swap   = var.client_memory_mb
  cpu_shares    = 128
  security_opts = ["no-new-privileges:true"]

  capabilities {
    drop = ["ALL"]
  }

  networks_advanced {
    name         = docker_network.guest_media_vlan.name
    ipv4_address = "172.30.30.10"
  }

  restart = "unless-stopped"
}