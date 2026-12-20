output "vnet_id" {
  description = "Identificador de la red virtual creada."
  value       = azurerm_virtual_network.vnet.id
}

output "vnet_address_prefix" {
  description = "Prefijo de direcciones de la VNet."
  value       = var.vnet_address_prefix
}

output "bastion_id" {
  description = "Identificador del host Bastion."
  value       = azurerm_bastion_host.bastion.id
}

output "bastion_dns_name" {
  description = "Nombre DNS del host Bastion."
  value       = azurerm_bastion_host.bastion.dns_name
}

output "vpn_gateway_id" {
  description = "Identificador de la puerta de enlace VPN, o cadena vacía si no se creó."
  value       = var.with_vpn ? azurerm_virtual_network_gateway.vgw_p2s[0].id : ""
}
