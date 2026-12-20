# 10 — Infraestructura como código: la red segura, desplegada y destruida con un comando

La red virtual segura del módulo 09, declarada como código en Bicep y en
Terraform. El mismo despliegue, los mismos nombres, prefijos y reglas de
NSG, sin crear recursos a mano ni con comandos sueltos: un solo comando
despliega la red completa y un solo comando la destruye.

## Problema que resuelve

Crear una red a mano, recurso por recurso, deja cada despliegue distinto
del anterior: una subred con otro prefijo, una regla con otra prioridad, un
Bastion con otro SKU. Cuando algo falla, no hay un documento que diga cómo
quedó la red; hay que reconstruirlo de memoria o de capturas. Con la red
declarada en un archivo, el despliegue es repetible, revisable antes de
aplicarlo y destruible por completo cuando ya no se necesita. Y un cambio
de control (CAB) se aprueba sobre el archivo, no sobre una lista de pasos
manuales.

## Archivos

| Archivo | Descripción |
| ------- | ----------- |
| `main.bicep` | Plantilla Bicep: VNet, 4 subredes, 3 NSG, Bastion y puerta de enlace VPN opcional. |
| `main.tf` | Lo mismo en Terraform (proveedor `azurerm`). |
| `variables.tf` | Variables de Terraform, con los valores por defecto de esta red. |
| `outputs.tf` | Salidas de Terraform: VNet, Bastion y puerta de enlace. |
| `terraform.tfvars.example` | Ejemplo de valores para `terraform.tfvars` (no versionado). |
| `deploy.sh` | Envoltorio: `deploy` (Bicep o Terraform), `show` y `destroy`. |
| `.gitignore` | Excluye el estado de Terraform, `terraform.tfvars` y `certs-p2s/`. |

## Qué despliega

La topología es la misma del módulo 09, con los mismos nombres, prefijos
y reglas. Nada cambia entre un motor y otro: el archivo es la fuente de
verdad, no el motor.

```text
VNet vnet-corporativa  10.10.0.0/16
  snet-app            10.10.1.0/24  NSG nsg-app: 443 ← Internet, 22/3389 ← Bastion
  snet-datos          10.10.2.0/24  NSG nsg-datos: 1433 ← snet-app, sin salida a internet
  AzureBastionSubnet  10.10.3.0/26  Azure Bastion (SKU Standard) + NSG nsg-bastion
  GatewaySubnet       10.10.4.0/24  Puerta de enlace VPN P2S (opcional, VpnGw1)
Pool de clientes VPN: 172.16.0.0/24 (IKEv2 + OpenVPN, certificado)
```

| Recurso | Bicep | Terraform |
| ------- | ----- | --------- |
| VNet + 4 subredes | `Microsoft.Network/virtualNetworks` | `azurerm_virtual_network` + `azurerm_subnet` |
| NSG de aplicaciones | `nsg-app` | `azurerm_network_security_group.nsg_app` |
| NSG de datos | `nsg-datos` | `azurerm_network_security_group.nsg_datos` |
| NSG de Bastion | `nsg-bastion` | `azurerm_network_security_group.nsg_bastion` |
| Asociación subred–NSG | Dentro de la VNet | `azurerm_subnet_network_security_group_association` |
| Bastion | `Microsoft.Network/bastionHosts` | `azurerm_bastion_host` |
| Puerta de enlace VPN | `Microsoft.Network/virtualNetworkGateways` (si `withVpn`) | `azurerm_virtual_network_gateway` (si `with_vpn`) |

Las reglas de los NSG son las del módulo 09: `nsg-app` (100
Allow-HTTPS-Internet, 110 Allow-SSH-RDP-Bastion), `nsg-datos` (100
Allow-SQL-App, 100 Deny-Internet-Outbound) y `nsg-bastion` (100
Allow-Bastion-HTTPS, 110 Allow-GatewayManager, 120
Allow-Bastion-DataPlane, 100 Allow-Bastion-AzureCloud, 110
Allow-Bastion-Outbound). La subred de la puerta de enlace no lleva NSG:
Azure no lo permite en GatewaySubnet.

## Requisitos previos

- Permiso de colaborador (o equivalente) en la suscripción o en el grupo
  de recursos.
- Sesión iniciada: `az login`.
- Bicep: Azure CLI con Bicep (`az bicep install` la primera vez).
- Terraform: Terraform 1.5 o superior.
- Para la VPN P2S, un certificado raíz. `deploy.sh` lo genera con
  `openssl` en `./certs-p2s/` si no existe; solo se sube a Azure el
  certificado público. La clave privada nunca sale de la máquina local ni
  se guarda en el repositorio.

## Uso

```bash
# Bicep (por defecto): despliega la red completa (sin VPN)
./deploy.sh deploy
./deploy.sh deploy --resource-group rg-red-segura --location mexicocentral

# Bicep con puerta de enlace VPN de punto a sitio
./deploy.sh deploy --with-vpn

# Terraform: lo mismo, con el otro motor
./deploy.sh deploy --engine terraform
./deploy.sh deploy --engine terraform --with-vpn

# Ver la topología creada (igual con ambos motores)
./deploy.sh show

# Destruir la red completa con un solo comando
./deploy.sh destroy --yes
./deploy.sh destroy --engine terraform --yes
```

Sin el envoltorio, las órdenes directas son:

```bash
# Bicep
az group create --name rg-red-segura --location mexicocentral
az deployment group create --resource-group rg-red-segura \
  --template-file main.bicep

# Bicep con VPN (el certificado público en base64, generado como en el módulo 09)
az deployment group create --resource-group rg-red-segura \
  --template-file main.bicep \
  --parameters withVpn=true vpnRootCertData="$(base64 -w0 certs-p2s/p2s-root.cer)"

# Terraform
terraform init
terraform plan
terraform apply
terraform destroy
```

## Salida esperada

- `deploy`: el grupo de recursos y la red completa — VNet con sus cuatro
  subredes, los tres NSG con sus reglas, la IP pública y el host Bastion;
  con `--with-vpn`, además la IP pública de la VPN y la puerta de enlace
  VpnGw1 con el pool de clientes 172.16.0.0/24. La creación de Bastion y de
  la puerta de enlace tarda varios minutos cada una: el despliegue
  completo toma del orden de 15 a 30 minutos.
- `show`: la VNet con sus subredes y prefijos, cada NSG con sus reglas, el
  host Bastion con su SKU y su DNS, y la puerta de enlace VPN con su SKU
  y su pool de clientes.
- `destroy`: con Bicep, confirmación de que la eliminación del grupo de
  recursos se inició; con Terraform, la lista de recursos destruidos. El
  borrado de Bastion y de la puerta de enlace tarda varios minutos.

## Seguridad y control de costos

- Ninguna VM de esta topología lleva IP pública: la administración entra
  por Bastion y el acceso remoto por la VPN P2S con certificado. Los
  puertos 22 y 3389 nunca quedan abiertos a internet.
- La subred de datos no tiene salida directa a internet: si un servicio de
  datos necesita salir (por ejemplo, a un repositorio de paquetes), se hace
  por un NAT Gateway o por un proxy explícito, no abriendo la salida.
- Bastion Standard y la puerta de enlace VpnGw1 cobran por hora mientras
  existen. Cuando la red ya no se necesite, `destroy` la elimina por
  completo con un solo comando. La alerta de presupuesto del módulo
  `07-finops-costos` cubre este gasto.
- `destroy` es destructivo: borra la VNet, los NSG, Bastion y la puerta de
  enlace. Antes de ejecutarlo, confirma que no haya recursos de otro
  trabajo en el mismo grupo. Con Terraform, `destroy` usa el estado local:
  no borres el grupo de recursos a mano si desplegaste con Terraform, o el
  estado quedará desactualizado.
- Los rangos 10.10.0.0/16 (VNet) y 172.16.0.0/24 (pool VPN) son valores por
  defecto: antes de desplegar en una suscripción con redes existentes,
  confirma que no se solapen con otra VNet ni con la red local que se
  conecte por VPN.
- Sin secretos en el repositorio: las plantillas no llevan credenciales,
  claves ni tokens. El certificado raíz P2S se pasa como parámetro y solo
  en su forma pública; la clave privada queda en `./certs-p2s/`, excluida
  por `.gitignore`. `terraform.tfvars` tampoco se versiona.
- Antes de aplicar un cambio, revísalo: `az deployment group what-if`
  para Bicep y `terraform plan` para Terraform muestran qué se crea, qué
  cambia y qué se destruye, antes de tocar nada.
```

