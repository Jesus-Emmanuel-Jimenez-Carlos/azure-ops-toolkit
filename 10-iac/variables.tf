# Variables del despliegue Terraform de la red virtual segura.
# Copia terraform.tfvars.example a terraform.tfvars y ajusta los valores.
# Ninguna variable lleva credenciales: la autenticación es la sesión de
# Azure CLI (az login) o las variables de entorno del proveedor azurerm.

variable "resource_group" {
  description = "Nombre del grupo de recursos donde se despliega la red."
  type        = string
  default     = "rg-red-segura"
}

variable "location" {
  description = "Ubicación de Azure para los recursos."
  type        = string
  default     = "mexicocentral"
}

variable "vnet_name" {
  description = "Nombre de la red virtual."
  type        = string
  default     = "vnet-corporativa"
}

variable "vnet_address_prefix" {
  description = "Prefijo de direcciones de la VNet."
  type        = string
  default     = "10.10.0.0/16"
}

variable "app_subnet_prefix" {
  description = "Prefijo de la subred de aplicaciones."
  type        = string
  default     = "10.10.1.0/24"
}

variable "data_subnet_prefix" {
  description = "Prefijo de la subred de datos."
  type        = string
  default     = "10.10.2.0/24"
}

variable "bastion_subnet_prefix" {
  description = "Prefijo de la subred de Azure Bastion. Debe ser /26 o mayor."
  type        = string
  default     = "10.10.3.0/26"
}

variable "gateway_subnet_prefix" {
  description = "Prefijo de la subred de la puerta de enlace VPN."
  type        = string
  default     = "10.10.4.0/24"
}

variable "with_vpn" {
  description = "Crea la puerta de enlace VPN de punto a sitio. Requiere vpn_root_cert_data."
  type        = bool
  default     = false
}

variable "vpn_client_address_pool" {
  description = "Pool de direcciones de los clientes VPN."
  type        = string
  default     = "172.16.0.0/24"
}

variable "vpn_root_cert_data" {
  description = "Contenido base64 del certificado público raíz P2S (el .cer, no la clave). Obligatorio solo con with_vpn = true. Pásalo con TF_VAR_vpn_root_cert_data o con -var, nunca lo escribas en un archivo versionado."
  type        = string
  default     = ""
  sensitive   = true
}
