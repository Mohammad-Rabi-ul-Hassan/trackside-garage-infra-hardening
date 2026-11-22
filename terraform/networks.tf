resource "docker_network" "garage_telemetry_vlan" {
  name     = "f1-garage-telemetry-vlan"
  driver   = "bridge"
  internal = true

  ipam_config {
    subnet = "172.30.10.0/24"
  }

  labels {
    label = "f1.zone"
    value = "garage-telemetry"
  }
  labels {
    label = "f1.circuit"
    value = var.circuit_id
  }
}

resource "docker_network" "engineering_vlan" {
  name     = "f1-engineering-vlan"
  driver   = "bridge"
  internal = true

  ipam_config {
    subnet = "172.30.20.0/24"
  }

  labels {
    label = "f1.zone"
    value = "engineering-laptops"
  }
}

resource "docker_network" "guest_media_vlan" {
  name     = "f1-guest-media-vlan"
  driver   = "bridge"
  internal = false # Public paddock Wi-Fi egress allowed, zero route to garage/factory

  ipam_config {
    subnet = "172.30.30.0/24"
  }

  labels {
    label = "f1.zone"
    value = "guest-media-isolated"
  }
}

resource "docker_network" "factory_dmz_vlan" {
  name     = "f1-factory-dmz-vlan"
  driver   = "bridge"
  internal = true

  ipam_config {
    subnet = "172.30.40.0/24"
  }

  labels {
    label = "f1.zone"
    value = "factory-cloud-dmz"
  }
}