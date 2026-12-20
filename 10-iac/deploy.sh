#!/usr/bin/env bash
# Despliegue de la red virtual segura con infraestructura como código:
# Bicep (main.bicep) o Terraform (main.tf), la misma topología del módulo
# 09-red-virtual. La destrucción elimina la red completa con un solo comando.
#
# Uso:
#   ./deploy.sh deploy [--engine bicep|terraform]
#                      [--resource-group rg-red-segura]
#                      [--location mexicocentral]
#                      [--vnet vnet-corporativa] [--with-vpn]
#   ./deploy.sh show   [--resource-group rg-red-segura]
#   ./deploy.sh destroy [--engine bicep|terraform]
#                       [--resource-group rg-red-segura] [--yes]
#
# Con --with-vpn se genera el certificado raíz P2S en local (openssl) y
# solo se sube el certificado público a Azure. La clave privada queda en
# ./certs-p2s/ y no se sube al repositorio.
#
# Requiere sesión: az login. Permisos: colaborador (o equivalente) en la
# suscripción o en el grupo de recursos. Terraform requiere además la CLI
# de Terraform instalada.
#
# Costo: Bastion Standard y la puerta de enlace VpnGw1 cobran por hora
# mientras existen. Cuando la red ya no se necesite, ./deploy.sh destroy
# elimina la red completa. La alerta de presupuesto del módulo
# 07-finops-costos cubre este gasto.

set -euo pipefail

# Los archivos de IaC viven junto a este script.
cd "$(dirname "$0")"

usage() {
    echo "Uso: $0 <deploy|show|destroy> [opciones]" >&2
    echo "  deploy   [--engine bicep|terraform] [--resource-group rg] [--location loc]" >&2
    echo "             [--vnet nombre] [--with-vpn]" >&2
    echo "             Despliega la red virtual segura con Bicep (por defecto) o Terraform." >&2
    echo "  show     [--resource-group rg]   Muestra la topología creada." >&2
    echo "  destroy  [--engine bicep|terraform] [--resource-group rg] [--yes]" >&2
    echo "             Elimina la red completa. Con bicep borra el grupo de recursos;" >&2
    echo "             con terraform ejecuta terraform destroy." >&2
    exit 1
}

require_tools() {
    command -v az >/dev/null 2>&1 || { echo "Azure CLI (az) no está instalada o no está en el PATH." >&2; exit 1; }
    if [[ "$engine" == terraform ]]; then
        command -v terraform >/dev/null 2>&1 || { echo "Terraform no está instalado o no está en el PATH." >&2; exit 1; }
    fi
    if [[ "$with_vpn" == true ]]; then
        command -v openssl >/dev/null 2>&1 || { echo "OpenSSL no está instalado o no está en el PATH (necesario para el certificado P2S)." >&2; exit 1; }
    fi
}

resource_group="rg-red-segura"
location="mexicocentral"
vnet="vnet-corporativa"
engine="bicep"
with_vpn=false
confirm_destroy=false

# Lee pares --clave valor y banderas en variables del mismo nombre.
parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --resource-group) resource_group="$2"; shift 2 ;;
            --location)       location="$2"; shift 2 ;;
            --vnet)           vnet="$2"; shift 2 ;;
            --engine)
                if [[ "$2" != bicep && "$2" != terraform ]]; then
                    echo "Motor no reconocido: $2 (usa bicep o terraform)." >&2
                    usage
                fi
                engine="$2"; shift 2 ;;
            --with-vpn)       with_vpn=true; shift ;;
            --yes)            confirm_destroy=true; shift ;;
            *) echo "Opción no reconocida: $1" >&2; usage ;;
        esac
    done
}

# Genera el certificado raíz P2S en local si no existe y devuelve su
# contenido público en base64 (lo mismo que espera Azure). La clave privada
# nunca sale de ./certs-p2s/ ni se guarda en el repositorio.
create_p2s_root_cert() {
    local cert_dir="certs-p2s"
    mkdir -p "$cert_dir"
    if [[ ! -f "$cert_dir/p2s-root.cer" ]]; then
        openssl req -x509 -newkey rsa:2048 -keyout "$cert_dir/p2s-root.key" \
            -out "$cert_dir/p2s-root.cer" -days 365 -nodes \
            -subj "/CN=P2S-Root-$vnet" 2>/dev/null
        echo "Certificado raíz creado en $cert_dir/p2s-root.cer (clave privada en $cert_dir/p2s-root.key: no compartir)." >&2
    fi
    base64 -w0 "$cert_dir/p2s-root.cer"
}

deploy_bicep() {
    local root_cert_data=""
    if [[ "$with_vpn" == true ]]; then
        root_cert_data="$(create_p2s_root_cert)"
    fi
    az group create --name "$resource_group" --location "$location" -o none
    az deployment group create --resource-group "$resource_group" \
        --template-file main.bicep \
        --parameters vnetName="$vnet" vnetAddressPrefix='10.10.0.0/16' \
            withVpn="$with_vpn" vpnRootCertData="$root_cert_data" -o none
    echo "Red virtual $vnet creada en el grupo $resource_group ($location) con Bicep."
}

deploy_terraform() {
    terraform init -input=false
    if [[ "$with_vpn" == true ]]; then
        TF_VAR_vpn_root_cert_data="$(create_p2s_root_cert)" \
        terraform apply -auto-approve -input=false \
            -var "resource_group=$resource_group" \
            -var "location=$location" \
            -var "vnet_name=$vnet" \
            -var "with_vpn=true"
    else
        terraform apply -auto-approve -input=false \
            -var "resource_group=$resource_group" \
            -var "location=$location" \
            -var "vnet_name=$vnet" \
            -var "with_vpn=false"
    fi
    echo "Red virtual $vnet creada en el grupo $resource_group ($location) con Terraform."
}

deploy() {
    if [[ "$engine" == terraform ]]; then
        deploy_terraform
    else
        deploy_bicep
    fi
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
        --query "[].{nombre:name, sku:sku.name, poolClientes:vpnClientConfiguration.vpnClientAddressPool.addressPrefixes}" -o table
}

destroy() {
    if [[ "$confirm_destroy" != true ]]; then
        echo "Esto elimina la red completa. Vuelve a ejecutar con --yes para confirmar." >&2
        exit 1
    fi
    if [[ "$engine" == terraform ]]; then
        terraform destroy -auto-approve -input=false \
            -var "resource_group=$resource_group" \
            -var "location=$location" \
            -var "vnet_name=$vnet"
    else
        az group delete --name "$resource_group" --yes --no-wait -o none
        echo "Eliminación del grupo de recursos $resource_group iniciada."
    fi
    echo "La red $vnet quedará eliminada por completo."
}

if [[ $# -lt 1 ]]; then usage; fi
action="$1"; shift
parse_args "$@"
require_tools

case "$action" in
    deploy)  deploy ;;
    show)    show ;;
    destroy) destroy ;;
    *) echo "Acción no reconocida: $action" >&2; usage ;;
esac
