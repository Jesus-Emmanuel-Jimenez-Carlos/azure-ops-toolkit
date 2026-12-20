// Red virtual segura en Azure con Bicep: la misma topología del módulo
// 09-red-virtual (vnet-segura.sh) declarada como código, no creada con
// comandos sueltos. VNet con subredes segmentadas, grupos de seguridad de
// red (NSG) con mínimo privilegio, Azure Bastion para el acceso
// administrativo sin exponer RDP ni SSH a internet y, de forma opcional,
// una puerta de enlace VPN de punto a sitio (P2S) con autenticación por
// certificado.
//
// Despliegue (desde esta carpeta):
//   az deployment group create --resource-group rg-red-segura \
//     --template-file main.bicep
//   az deployment group create --resource-group rg-red-segura \
//     --template-file main.bicep --parameters withVpn=true \
//     vpnRootCertData='<contenido base64 del certificado público>'
//
// O con el envoltorio: ./deploy.sh deploy [--with-vpn]
// Destrucción: ./deploy.sh destroy --yes  (elimina el grupo de recursos)
//
// Topología por defecto (todo parametrizable):
//   VNet 10.10.0.0/16
//     snet-app            10.10.1.0/24  Aplicaciones (NSG: 443 desde internet,
//                                        22/3389 solo desde Bastion)
//     snet-datos          10.10.2.0/24  Datos (NSG: 1433 solo desde snet-app,
//                                        sin salida directa a internet)
//     AzureBastionSubnet  10.10.3.0/26  Azure Bastion (SKU Standard)
//     GatewaySubnet       10.10.4.0/24  Puerta de enlace VPN P2S (opcional)
//   Pool de clientes VPN: 172.16.0.0/24 (IKEv2 + OpenVPN, certificado)
//
// La VPN P2S necesita el certificado público raíz en base64
// (vpnRootCertData). Se genera en local con openssl, como en el módulo 09;
// la clave privada nunca sale de la máquina local ni se guarda en el
// repositorio. Sin certificado, despliega sin VPN.
//
// Costo: Bastion Standard y la puerta de enlace VpnGw1 cobran por hora
// mientras existen. Cuando la red ya no se necesite, ./deploy.sh destroy
// elimina el grupo de recursos completo con un solo comando. La alerta de
// presupuesto del módulo 07-finops-costos cubre este gasto.

targetScope = 'resourceGroup'

@description('Ubicación de los recursos. Por defecto, la del grupo de recursos.')
param location string = resourceGroup().location

@description('Nombre de la red virtual.')
param vnetName string = 'vnet-corporativa'

@description('Prefijo de direcciones de la VNet.')
param vnetAddressPrefix string = '10.10.0.0/16'

@description('Prefijo de la subred de aplicaciones.')
param appSubnetPrefix string = '10.10.1.0/24'

@description('Prefijo de la subred de datos.')
param dataSubnetPrefix string = '10.10.2.0/24'

@description('Prefijo de la subred de Azure Bastion. Debe ser /26 o mayor.')
param bastionSubnetPrefix string = '10.10.3.0/26'

@description('Prefijo de la subred de la puerta de enlace VPN.')
param gatewaySubnetPrefix string = '10.10.4.0/24'

@description('Crea la puerta de enlace VPN de punto a sitio. Requiere vpnRootCertData.')
param withVpn bool = false

@description('Pool de direcciones de los clientes VPN.')
param vpnClientAddressPool string = '172.16.0.0/24'

@description('Contenido base64 del certificado público raíz P2S (el .cer, no la clave). Obligatorio solo con withVpn=true.')
param vpnRootCertData string = ''

// NSG de aplicaciones: 443 desde internet, 22/3389 solo desde Bastion.
resource nsgApp 'Microsoft.Network/networkSecurityGroups@2023-09-01' = {
  name: 'nsg-app'
  location: location
  properties: {
    securityRules: [
      {
        name: 'Allow-HTTPS-Internet'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
        }
      }
      {
        name: 'Allow-SSH-RDP-Bastion'
        properties: {
          priority: 110
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRanges: [
            '22'
            '3389'
          ]
          sourceAddressPrefix: bastionSubnetPrefix
          destinationAddressPrefix: '*'
        }
      }
    ]
  }
}

// NSG de datos: 1433 solo desde la subred de aplicaciones, sin salida a internet.
resource nsgDatos 'Microsoft.Network/networkSecurityGroups@2023-09-01' = {
  name: 'nsg-datos'
  location: location
  properties: {
    securityRules: [
      {
        name: 'Allow-SQL-App'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '1433'
          sourceAddressPrefix: appSubnetPrefix
          destinationAddressPrefix: '*'
        }
      }
      {
        name: 'Deny-Internet-Outbound'
        properties: {
          priority: 100
          direction: 'Outbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: 'Internet'
        }
      }
    ]
  }
}

// NSG de Bastion: las reglas que exige la plataforma, más salida de
// administración solo hacia las subredes de aplicaciones y datos.
resource nsgBastion 'Microsoft.Network/networkSecurityGroups@2023-09-01' = {
  name: 'nsg-bastion'
  location: location
  properties: {
    securityRules: [
      {
        name: 'Allow-Bastion-HTTPS'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
        }
      }
      {
        name: 'Allow-GatewayManager'
        properties: {
          priority: 110
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: 'GatewayManager'
          destinationAddressPrefix: '*'
        }
      }
      {
        name: 'Allow-Bastion-DataPlane'
        properties: {
          priority: 120
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRanges: [
            '8080'
            '5701'
          ]
          sourceAddressPrefix: 'VirtualNetwork'
          destinationAddressPrefix: '*'
        }
      }
      {
        name: 'Allow-Bastion-AzureCloud'
        properties: {
          priority: 100
          direction: 'Outbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: 'AzureCloud'
        }
      }
      {
        name: 'Allow-Bastion-Outbound'
        properties: {
          priority: 110
          direction: 'Outbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRanges: [
            '22'
            '3389'
          ]
          sourceAddressPrefix: '*'
          destinationAddressPrefixes: [
            appSubnetPrefix
            dataSubnetPrefix
          ]
        }
      }
    ]
  }
}

// Red virtual con sus cuatro subredes. La subred de la puerta de enlace no
// lleva NSG: Azure no lo permite en GatewaySubnet.
resource vnet 'Microsoft.Network/virtualNetworks@2023-09-01' = {
  name: vnetName
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [
        vnetAddressPrefix
      ]
    }
    subnets: [
      {
        name: 'snet-app'
        properties: {
          addressPrefix: appSubnetPrefix
          networkSecurityGroup: {
            id: nsgApp.id
          }
        }
      }
      {
        name: 'snet-datos'
        properties: {
          addressPrefix: dataSubnetPrefix
          networkSecurityGroup: {
            id: nsgDatos.id
          }
        }
      }
      {
        name: 'AzureBastionSubnet'
        properties: {
          addressPrefix: bastionSubnetPrefix
          networkSecurityGroup: {
            id: nsgBastion.id
          }
        }
      }
      {
        name: 'GatewaySubnet'
        properties: {
          addressPrefix: gatewaySubnetPrefix
        }
      }
    ]
  }
}

// IP pública del host Bastion.
resource pipBastion 'Microsoft.Network/publicIPAddresses@2023-09-01' = {
  name: 'pip-bastion'
  location: location
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

// Host Bastion (SKU Standard). Sin IP pública en las VM: la administración
// entra por el navegador a través de Bastion.
resource bastion 'Microsoft.Network/bastionHosts@2023-09-01' = {
  name: 'bastion'
  location: location
  sku: {
    name: 'Standard'
  }
  properties: {
    ipConfigurations: [
      {
        name: 'bastion-ipconfig'
        properties: {
          subnet: {
            id: '${vnet.id}/subnets/AzureBastionSubnet'
          }
          publicIPAddress: {
            id: pipBastion.id
          }
        }
      }
    ]
  }
}

// IP pública de la puerta de enlace VPN (solo con withVpn).
resource pipVpn 'Microsoft.Network/publicIPAddresses@2023-09-01' = if (withVpn) {
  name: 'pip-vpn'
  location: location
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

// Puerta de enlace VPN de punto a sitio (solo con withVpn): VpnGw1,
// IKEv2 + OpenVPN, pool de clientes 172.16.0.0/24, autenticación por
// certificado raíz. La clave privada nunca se sube a Azure.
resource vpnGateway 'Microsoft.Network/virtualNetworkGateways@2023-09-01' = if (withVpn) {
  name: 'vgw-p2s'
  location: location
  properties: {
    gatewayType: 'Vpn'
    vpnType: 'RouteBased'
    sku: {
      name: 'VpnGw1'
      tier: 'VpnGw1'
    }
    ipConfigurations: [
      {
        name: 'vgw-ipconfig'
        properties: {
          subnet: {
            id: '${vnet.id}/subnets/GatewaySubnet'
          }
          publicIPAddress: {
            id: pipVpn.id
          }
        }
      }
    ]
    vpnClientConfiguration: {
      vpnClientAddressPool: {
        addressPrefixes: [
          vpnClientAddressPool
        ]
      }
      vpnClientProtocols: [
        'IkeV2'
        'OpenVPN'
      ]
      vpnClientRootCertificates: [
        {
          name: 'P2S-Root'
          properties: {
            publicCertData: vpnRootCertData
          }
        }
      ]
    }
  }
}

output vnetId string = vnet.id
output vnetAddressPrefix string = vnetAddressPrefix
output bastionId string = bastion.id
output bastionDnsName string = bastion.properties.dnsName
output vpnGatewayId string = withVpn ? vpnGateway.id : ''
