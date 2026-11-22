output "network_topology" {
  description = "Segmented Trackside-to-Factory VLAN IP map"
  value = {
    garage_telemetry_node = "172.30.10.10 (Engineering iface: 172.30.20.20)"
    factory_cloud_ingest  = "172.30.40.10"
    engineering_laptop    = "172.30.20.10"
    guest_media_device    = "172.30.30.10"
  }
}

output "runtime_secret_path" {
  description = "Local path of the ephemeral runtime secret mounted read-only into telemetry nodes"
  value       = local_sensitive_file.pitwall_token_file.filename
}