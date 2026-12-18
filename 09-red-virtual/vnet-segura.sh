#!/usr/bin/env bash
# Red virtual segura en Azure con Azure CLI: VNet con subredes segmentadas,
# grupos de seguridad de red (NSG) con mínimo privilegio, Azure Bastion para
# el acceso administrativo sin exponer RDP/SSH a internet y, opcionalmente,
# una puerta de enlace VPN de punto a sitio (P2S) con autenticación por
# certificado.
#
# Uso:
#   ./vnet-segura.sh deploy [--resource-group rg-red-segura]
#                          [--location mexicocentral]
#                          [--vnet vnet-corporativa]
#                          [--with-vpn]
#   ./vnet-segura.sh show   [--resource-group rg-red-segura]
#   ./vnet-segura.sh destroy [--resource-group rg-red-segura] [--yes]
#
# Topología por defecto (todo parametrizable):
#   VNet 10.10.0.0/16
#     snet-app            10.10.1.0/24  Aplicaciones (NSG: 443 desde internet,
#                                        22/3389 solo desde Bastion)
#     snet-datos          10.10.2.0/24  Datos (NSG: 1433 solo desde snet-app,
#                                        sin salida directa a internet)
#     AzureBastionSubnet  10.10.3.0/26  Azure Bastion (SKU Standard)
#     GatewaySubnet       10.10.4.0/24  Puerta de enlace VPN P2S (opcional)
#   Pool de clientes VPN: 172.16.0.0/24 (IKEv2 + OpenVPN, certificado)
#
# Requiere sesión: az login. Permisos: colaborador (o equivalente) en la
# suscripción o en el grupo de recursos.
#
# Costo: Bastion Standard y la puerta de enlace VpnGw1 cobran por hora
# mientras existen. Cuando la red ya no se necesite, ./vnet-segura.sh
# destroy elimina el grupo de recursos completo con un solo comando. La
# alerta de presupuesto del módulo 07-finops-costos cubre este gasto.
#
# La VPN P2S genera su certificado raíz en local (openssl) y solo sube el
# certificado público a Azure. La clave privada nunca sale de la máquina
# local ni se guarda en el repositorio.

set -euo pipefail

usage() {
    echo "Uso: $0 <deploy|show|destroy> [opciones]" >&2
    echo "  deploy   [--resource-group rg] [--location loc] [--vnet nombre] [--with-vpn]" >&2
    echo "             Crea el grupo de recursos, la VNet, las subredes, los NSG," >&2
    echo "             Bastion y, con --with-vpn, la puerta de enlace VPN P2S." >&2
    echo "  show     [--resource-group rg]   Muestra la topología creada." >&2
    echo "  destroy  [--resource-group rg] [--yes]   Elimina el grupo de recursos completo." >&2
    exit 1
}

require_tools() {
    command -v az >/dev/null 2>&1 || { echo "Azure CLI (az) no está instalada o no está en el PATH." >&2; exit 1; }
}

resource_group="rg-red-segura"
location="mexicocentral"
vnet="vnet-corporativa"
with_vpn=false
confirm_destroy=false

# Lee pares --clave valor y banderas en variables del mismo nombre.
parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --resource-group) resource_group="$2"; shift 2 ;;
            --location)       location="$2"; shift 2 ;;
            --vnet)           vnet="$2"; shift 2 ;;
            --with-vpn)       with_vpn=true; shift ;;
            --yes)            confirm_destroy=true; shift ;;
            *) echo "Opción no reconocida: $1" >&2; usage ;;
        esac
    done
}

# Crea un NSG con una regla. Parámetros: nombre, regla, prioridad,
# dirección, acceso, protocolo, puerto de origen, puerto de destino,
# origen, destino.
nsg_rule() {
    local nsg="$1" rule="$2" priority="$3" direction="$4" access="$5"
    local protocol="$6" source_port="$7" dest_port="$8" source="$9" dest="${10}"
    az network nsg rule create --resource-group "$resource_group" --nsg-name "$nsg" \
        --name "$rule" --priority "$priority" --direction "$direction" \
        --access "$access" --protocol "$protocol" \
        --source-port-ranges "$source_port" --destination-port-ranges "$dest_port" \
        --source-address-prefixes "$source" --destination-address-prefixes "$dest" \
        -o none
}

# NSG de aplicaciones: 443 abierto a internet, 22/3389 solo desde Bastion.
create_nsg_app() {
    az network nsg create --resource-group "$resource_group" --name nsg-app -o none
    nsg_rule nsg-app Allow-HTTPS-Internet 100 Inbound Allow Tcp '*' 443 Internet '*'
    nsg_rule nsg-app Allow-SSH-RDP-Bastion 110 Inbound Allow Tcp '*' 22,3389 10.10.3.0/26 '*'
}

# NSG de datos: SQL solo desde la subred de aplicaciones y sin salida
# directa a internet.
create_nsg_datos() {
    az network nsg create --resource-group "$resource_group" --name nsg-datos -o none
    nsg_rule nsg-datos Allow-SQL-App 100 Inbound Allow Tcp '*' 1433 10.10.1.0/24 '*'
    nsg_rule nsg-datos Deny-Internet-Outbound 100 Outbound Deny '*' '*' '*' Internet
}

# NSG de Bastion: 443 desde internet (lo exige el servicio) y las reglas de
# plataforma que Azure Bastion necesita para funcionar: 443 desde
# GatewayManager, 8080/5701 desde la red virtual, salida 443 a AzureCloud y
# salida 22/3389 solo a las subredes de trabajo. Sin estas reglas de
# plataforma, Bastion deja de responder.
create_nsg_bastion() {
    az network nsg create --resource-group "$resource_group" --name nsg-bastion -o none
    nsg_rule nsg-bastion Allow-Bastion-HTTPS 100 Inbound Allow Tcp '*' 443 Internet '*'
    nsg_rule nsg-bastion Allow-GatewayManager 110 Inbound Allow Tcp '*' 443 GatewayManager '*'
    nsg_rule nsg-bastion Allow-Bastion-DataPlane 120 Inbound Allow Tcp '*' 8080,5701 VirtualNetwork '*'
    nsg_rule nsg-bastion Allow-Bastion-AzureCloud 100 Outbound Allow Tcp '*' 443 '*' AzureCloud
    nsg_rule nsg-bastion Allow-Bastion-Outbound 110 Outbound Allow Tcp '*' 22,3389 '*' 10.10.1.0/24,10.10.2.0/24
}

# Certificado raíz autofirmado para la VPN P2S. Solo se sube a Azure el
# certificado público; la clave privada queda en ./certs-p2s/ y no se
# comparte ni se guarda en el repositorio.
create_p2s_root_cert() {
    local cert_dir="certs-p2s"
    mkdir -p "$cert_dir"
    if [[ ! -f "$cert_dir/p2s-root.cer" ]]; then
        openssl req -x509 -newkey rsa:2048 -keyout "$cert_dir/p2s-root.key" \
            -out "$cert_dir/p2s-root.cer" -days 365 -nodes \
            -subj "/CN=P2S-Root-$vnet" 2>/dev/null
        echo "Certificado raíz creado en $cert_dir/p2s-root.cer (clave privada en $cert_dir/p2s-root.key: no compartir)."
    fi
    base64 -w0 "$cert_dir/p2s-root.cer"
}

deploy() {
    az group create --name "$resource_group" --location "$location" -o none

    az network vnet create --resource-group "$resource_group" --name "$vnet" \
        --address-prefix 10.10.0.0/16 \
        --subnet-name snet-app --subnet-prefix 10.10.1.0/24 -o none

    create_nsg_app
    create_nsg_datos
    create_nsg_bastion

    az network vnet subnet create --resource-group "$resource_group" --vnet-name "$vnet" \
        --name snet-app --address-prefix 10.10.1.0/24 \
        --network-security-group nsg-app -o none
    az network vnet subnet create --resource-group "$resource_group" --vnet-name "$vnet" \
        --name snet-datos --address-prefix 10.10.2.0/24 \
        --network-security-group nsg-datos -o none
    az network vnet subnet create --resource-group "$resource_group" --vnet-name "$vnet" \
        --name AzureBastionSubnet --address-prefix 10.10.3.0/26 \
        --network-security-group nsg-bastion -o none
    az network vnet subnet create --resource-group "$resource_group" --vnet-name "$vnet" \
        --name GatewaySubnet --address-prefix 10.10.4.0/24 -o none

    az network public-ip create --resource-group "$resource_group" --name pip-bastion \
        --sku Standard --allocation-method Static -o none
    az network bastion create --resource-group "$resource_group" --name bastion \
        --vnet-name "$vnet" --public-ip-address pip-bastion \
        --location "$location" --sku Standard -o none

    if [[ "$with_vpn" == true ]]; then
        local root_cert_data
        root_cert_data="$(create_p2s_root_cert)"
        az network public-ip create --resource-group "$resource_group" --name pip-vpn \
            --sku Standard --allocation-method Static -o none
        az network vnet-gateway create --resource-group "$resource_group" --name vgw-p2s \
            --vnet "$vnet" --public-ip-address pip-vpn \
            --gateway-type Vpn --vpn-type RouteBased --sku VpnGw1 \
            --address-prefixes 172.16.0.0/24 \
            --client-protocol IkeV2 OpenVPN \
            --root-cert-data "$root_cert_data" -o none
    fi

    echo "Red virtual $vnet creada en el grupo $resource_group ($location)."
    echo "Comprueba la topología con: $0 show --resource-group $resource_group"
}

# Muestra VNet y subredes, NSG con sus reglas, Bastion y puerta de enlace.
show() {
    echo "== Red virtual =="
    az network vnet show --resource-group "$resource_group" --name "$vnet" \
        --query "{nombre:name, prefijo:addressSpace.addressPrefixes, subredes:subnets[].{nombre:name, prefijo:addressPrefix, nsg:networkSecurityGroup.id}}" -o table
    echo
    echo "== Grupos de seguridad de red =="
    az network nsg list --resource-group "$resource_group" \
        --query "[].{nombre:name, reglas:securityRules[].{nombre:name, prioridad:priority, direccion:direction, acceso:access, protocolo:protocol, puertoDestino:destinationPortRange, origen:sourceAddressPrefix}}" -o table
    echo
    echo "== Bastion =="
    az network bastion list --resource-group "$resource_group" \
        --query "[].{nombre:name, sku:sku.name, dns:dnsName}" -o table
    echo
    echo "== Puerta de enlace VPN =="
    az network vnet-gateway list --resource-group "$resource_group" \
        --query "[].{nombre:name, sku:sku.name, tipo:vpnType, pool:vpnClientConfiguration.vpnClientAddressPool.addressPrefixes}}" -o table
}

destroy() {
    if [[ "$confirm_destroy" != true ]]; then
        echo "Esto eliminará el grupo de recursos $resource_group con TODO su contenido (VNet, NSG, Bastion y puerta de enlace VPN)." >&2
        echo "Confirma con --yes." >&2
        exit 1
    fi
    az group delete --name "$resource_group" --yes --no-wait
    echo "Eliminación del grupo $resource_group iniciada."
}

action="${1:-}"; shift || true
case "$action" in
    deploy)  require_tools; parse_args "$@"; deploy ;;
    show)    require_tools; parse_args "$@"; show ;;
    destroy) require_tools; parse_args "$@"; destroy ;;
    --help|-h|"") usage ;;
    *) echo "Acción no reconocida: $action" >&2; usage ;;
esac
