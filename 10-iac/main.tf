# Red virtual segura en Azure con Terraform: la misma topología del módulo
# 09-red-virtual (vnet-segura.sh) y de main.bicep, declarada como código.
# VNet con subredes segmentadas, grupos de seguridad de red (NSG) con mínimo
# privilegio, Azure Bastion para el acceso administrativo sin exponer RDP ni
# SSH a internet y, de forma opcional, una puerta de enlace VPN de punto a
# sitio (P2S) con autenticación por certificado.
#
# Uso (desde esta carpeta):
#   terraform init
#   terraform plan
#   terraform apply
#   terraform destroy   # destruye la red completa con un solo comando
#
# O con el envoltorio: ./deploy.sh deploy --engine terraform [--with-vpn]
# Destrucción: ./deploy.sh destroy --engine terraform --yes
#
# Topología por defecto (todo parametrizable en variables.tf):
#   VNet 10.10.0.0/16
#     snet-app            10.10.1.0/24  Aplicaciones (NSG: 443 desde internet,
#                                        22/3389 solo desde Bastion)
#     snet-datos          10.10.2.0/24  Datos (NSG: 1433 solo desde snet-app,
#                                        sin salida directa a internet)
#     AzureBastionSubnet  10.10.3.0/26  Azure Bastion (SKU Standard)
#     GatewaySubnet       10.10.4.0/24  Puerta de enlace VPN P2S (opcional)
#   Pool de clientes VPN: 172.16.0.0/24 (IKEv2 + OpenVPN, certificado)
#
# La VPN P2S necesita el certificado público raíz en base64
# (var.vpn_root_cert_data). Se genera en local con openssl, como en el
# módulo 09; la clave privada nunca sale de la máquina local ni se guarda
# en el repositorio. Sin certificado, despliega sin VPN.
#
# Costo: Bastion Standard y la puerta de enlace VpnGw1 cobran por hora
# mientras existen. Cuando la red ya no se necesite, terraform destroy
# elimina los recursos con un solo comando. La alerta de presupuesto del
# módulo 07-finops-costos cubre este gasto.

terraform {
  required_version = ">= 1.5"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}

resource "azurerm_resource_group" "rg" {
  name     = var.resource_group
  location = var.location
}

# NSG de aplicaciones: 443 desde internet, 22/3389 solo desde Bastion.
resource "azurerm_network_security_group" "nsg_app" {
  name                = "nsg-app"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  security_rule {
    name                       = "Allow-HTTPS-Internet"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Allow-SSH-RDP-Bastion"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_ranges    = ["22", "3389"]
    source_address_prefix      = var.bastion_subnet_prefix
    destination_address_prefix = "*"
  }
}

# NSG de datos: 1433 solo desde la subred de aplicaciones, sin salida a internet.
resource "azurerm_network_security_group" "nsg_datos" {
  name                = "nsg-datos"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  security_rule {
    name                       = "Allow-SQL-App"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "1433"
    source_address_prefix      = var.app_subnet_prefix
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Deny-Internet-Outbound"
    priority                   = 100
    direction                  = "Outbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "Internet"
  }
}

# NSG de Bastion: las reglas que exige la plataforma, más salida de
# administración solo hacia las subredes de aplicaciones y datos.
resource "azurerm_network_security_group" "nsg_bastion" {
  name                = "nsg-bastion"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  security_rule {
    name                       = "Allow-Bastion-HTTPS"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Allow-GatewayManager"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "GatewayManager"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Allow-Bastion-DataPlane"
    priority                   = 120
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_ranges    = ["8080", "5701"]
    source_address_prefix      = "VirtualNetwork"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Allow-Bastion-AzureCloud"
    priority                   = 100
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "*"
    destination_address_prefix = "AzureCloud"
  }

  security_rule {
    name                        = "Allow-Bastion-Outbound"
    priority                    = 110
    direction                   = "Outbound"
    access                      = "Allow"
    protocol                    = "Tcp"
    source_port_range           = "*"
    destination_port_ranges     = ["22", "3389"]
    source_address_prefix       = "*"
    destination_address_prefixes = [var.app_subnet_prefix, var.data_subnet_prefix]
  }
}

resource "azurerm_virtual_network" "vnet" {
  name                = var.vnet_name
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  address_space       = [var.vnet_address_prefix]
}

resource "azurerm_subnet" "snet_app" {
  name                 = "snet-app"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = [var.app_subnet_prefix]
}

resource "azurerm_subnet" "snet_datos" {
  name                 = "snet-datos"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = [var.data_subnet_prefix]
}

resource "azurerm_subnet" "snet_bastion" {
  name                 = "AzureBastionSubnet"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = [var.bastion_subnet_prefix]
}

# La subred de la puerta de enlace no lleva NSG: Azure no lo permite en
# GatewaySubnet.
resource "azurerm_subnet" "snet_gateway" {
  name                 = "GatewaySubnet"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = [var.gateway_subnet_prefix]
}

resource "azurerm_subnet_network_security_group_association" "assoc_app" {
  subnet_id                 = azurerm_subnet.snet_app.id
  network_security_group_id = azurerm_network_security_group.nsg_app.id
}

resource "azurerm_subnet_network_security_group_association" "assoc_datos" {
  subnet_id                 = azurerm_subnet.snet_datos.id
  network_security_group_id = azurerm_network_security_group.nsg_datos.id
}

resource "azurerm_subnet_network_security_group_association" "assoc_bastion" {
  subnet_id                 = azurerm_subnet.snet_bastion.id
  network_security_group_id = azurerm_network_security_group.nsg_bastion.id
}

# IP pública del host Bastion.
resource "azurerm_public_ip" "pip_bastion" {
  name                = "pip-bastion"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

# Host Bastion (SKU Standard). Sin IP pública en las VM: la administración
# entra por el navegador a través de Bastion.
resource "azurerm_bastion_host" "bastion" {
  name                = "bastion"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  sku                 = "Standard"

  ip_configuration {
    name                 = "bastion-ipconfig"
    subnet_id            = azurerm_subnet.snet_bastion.id
    public_ip_address_id = azurerm_public_ip.pip_bastion.id
  }
}

# IP pública de la puerta de enlace VPN (solo con with_vpn).
resource "azurerm_public_ip" "pip_vpn" {
  count               = var.with_vpn ? 1 : 0
  name                = "pip-vpn"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

# Puerta de enlace VPN de punto a sitio (solo con with_vpn): VpnGw1,
# IKEv2 + OpenVPN, pool de clientes 172.16.0.0/24, autenticación por
# certificado raíz. La clave privada nunca se sube a Azure.
resource "azurerm_virtual_network_gateway" "vgw_p2s" {
  count               = var.with_vpn ? 1 : 0
  name                = "vgw-p2s"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  type                = "Vpn"
  vpn_type            = "RouteBased"
  sku                 = "VpnGw1"
  active_active       = false
  enable_bgp          = false

  ip_configuration {
    name                          = "vgw-ipconfig"
    public_ip_address_id          = azurerm_public_ip.pip_vpn[0].id
    private_ip_address_allocation = "Dynamic"
    subnet_id                     = azurerm_subnet.snet_gateway.id
  }

  vpn_client_configuration {
    address_space        = [var.vpn_client_address_pool]
    vpn_client_protocols = ["IkeV2", "OpenVPN"]

    root_certificate {
      name             = "P2S-Root"
      public_cert_data = var.vpn_root_cert_data
    }
  }
}
