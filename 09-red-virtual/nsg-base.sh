#!/usr/bin/env bash
# Reglas NSG base para una VM expuesta en Azure.
#
# Aplica a un grupo de seguridad de red (NSG) el conjunto mínimo de reglas
# para una máquina virtual que recibe tráfico desde internet, y audita un
# NSG existente en busca de puertos de administración abiertos al mundo.
#
# Principio: la VM no lleva IP pública propia para administrarse. El
# tráfico que llega desde internet es solo el del servicio (HTTPS, puerto
# 443). La administración (SSH 22 / RDP 3389) entra únicamente desde la
# subred de Azure Bastion, o desde una sola IP de administración que se
# pasa por parámetro. Todo lo demás queda denegado por la regla implícita
# de denegación de cada NSG.
#
# Reglas que aplica (entrantes):
#   100  Allow-HTTPS-Internet      Internet            -> 443
#   110  Allow-Admin-Bastion       <subred Bastion>    -> 22, 3389
#   120  Allow-SSH-AdminIP         <IP de admin>/32    -> 22   (solo con --admin-ip)
# Reglas que aplica (salientes):
#   100  Allow-HTTPS-Outbound      Cualquiera          -> Internet:443
#   110  Allow-VNet-Outbound       Cualquiera          -> VirtualNetwork
#   120  Deny-Internet-Outbound    Cualquiera          -> Internet (denegado)
#
# La auditoría (check) marca como riesgo cualquier regla entrante que
# permita 22 o 3389 desde Internet (0.0.0.0/0 o *) y cualquier regla con
# origen * hacia un puerto de administración. Devuelve código 2 cuando
# encuentra al menos una regla de riesgo, 0 cuando el NSG está limpio.
#
# Uso:
#   ./nsg-base.sh apply [--resource-group rg-red-segura] [--nsg nsg-vm-base]
#                       [--location mexicocentral]
#                       [--bastion-prefix 10.10.3.0/26]
#                       [--admin-ip 203.0.113.10]
#                       [--vnet vnet-corporativa --subnet snet-app]
#   ./nsg-base.sh check [--resource-group rg-red-segura] [--nsg nsg-vm-base]
#   ./nsg-base.sh show  [--resource-group rg-red-segura] [--nsg nsg-vm-base]
#
# Valores por defecto coherentes con el módulo 09-red-virtual: el NSG
# nsg-app de ese módulo ya aplica estas mismas reglas; este script las
# deja listas para cualquier VM expuesta, dentro o fuera de esa red.
#
# Requiere: Azure CLI y sesión iniciada (az login). Para apply y para
# asociar el NSG a una subred, colaborador (o equivalente) en el grupo de
# recursos; para check y show basta lector.
#
# Costo: un NSG no tiene costo. Aplicar estas reglas no crea ningún
# recurso con cargo.

set -euo pipefail

usage() {
    echo "Uso: $0 <apply|check|show> [opciones]" >&2
    echo "  apply  [--resource-group rg] [--nsg nombre] [--location loc]" >&2
    echo "         [--bastion-prefix prefijo] [--admin-ip IP]" >&2
    echo "         [--vnet nombre --subnet nombre]" >&2
    echo "           Crea el NSG (si no existe) con las reglas base y, con" >&2
    echo "           --vnet y --subnet, lo asocia a esa subred." >&2
    echo "  check  [--resource-group rg] [--nsg nombre]" >&2
    echo "           Audita el NSG: marca reglas que exponen 22 o 3389 a internet." >&2
    echo "  show   [--resource-group rg] [--nsg nombre]" >&2
    echo "           Lista las reglas del NSG." >&2
    exit 1
}

require_tools() {
    command -v az >/dev/null 2>&1 || { echo "Azure CLI (az) no está instalada o no está en el PATH." >&2; exit 1; }
}

require_session() {
    az account show >/dev/null 2>&1 || { echo "Sin sesión de Azure CLI. Inicia sesión primero: az login" >&2; exit 1; }
}

resource_group="rg-red-segura"
nsg="nsg-vm-base"
location="mexicocentral"
bastion_prefix="10.10.3.0/26"
admin_ip=""
vnet=""
subnet=""

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --resource-group) resource_group="$2"; shift 2 ;;
            --nsg)            nsg="$2"; shift 2 ;;
            --location)       location="$2"; shift 2 ;;
            --bastion-prefix) bastion_prefix="$2"; shift 2 ;;
            --admin-ip)       admin_ip="$2"; shift 2 ;;
            --vnet)           vnet="$2"; shift 2 ;;
            --subnet)         subnet="$2"; shift 2 ;;
            *) echo "Opción no reconocida: $1" >&2; usage ;;
        esac
    done
}

# Crea o actualiza una regla. Parámetros: nombre, prioridad, dirección,
# acceso, protocolo, puertos destino, origen, destino.
nsg_rule() {
    local rule="$1" priority="$2" direction="$3" access="$4"
    local protocol="$5" dest_ports="$6" source="$7" dest="$8"
    # Los puertos llegan como texto ("443" o "22 3389"): se separan en
    # una lista sin expansión de comodines, para que "*" llegue tal cual.
    local -a port_args=()
    read -ra port_args <<< "$dest_ports"
    az network nsg rule create --resource-group "$resource_group" --nsg-name "$nsg" \
        --name "$rule" --priority "$priority" --direction "$direction" \
        --access "$access" --protocol "$protocol" \
        --source-address-prefixes "$source" \
        --destination-address-prefixes "$dest" \
        --destination-port-ranges "${port_args[@]}" --only-show-errors
}

apply() {
    if az network nsg show --resource-group "$resource_group" --name "$nsg" >/dev/null 2>&1; then
        echo "NSG existente: $nsg (se actualizan sus reglas base)."
    else
        echo "Creando NSG: $nsg en $resource_group ($location)."
        az network nsg create --resource-group "$resource_group" --name "$nsg" \
            --location "$location" --only-show-errors
    fi

    # Entrada: solo el servicio desde internet; administración solo
    # desde Bastion (y, si se pasa, desde una sola IP de administración).
    nsg_rule Allow-HTTPS-Internet  100 Inbound Allow Tcp 443 Internet '*'
    nsg_rule Allow-Admin-Bastion   110 Inbound Allow Tcp "22 3389" "$bastion_prefix" '*'
    if [[ -n "$admin_ip" ]]; then
        nsg_rule Allow-SSH-AdminIP 120 Inbound Allow Tcp 22 "$admin_ip/32" '*'
    fi

    # Salida: la VM sale a internet solo por HTTPS (actualizaciones y
    # repositorios) y libre dentro de su red virtual; el resto de la
    # salida a internet queda denegado.
    nsg_rule Allow-HTTPS-Outbound 100 Outbound Allow Tcp 443 '*' Internet
    nsg_rule Allow-VNet-Outbound  110 Outbound Allow Tcp '*' '*' VirtualNetwork
    nsg_rule Deny-Internet-Outbound 120 Outbound Deny '*' '*' '*' Internet

    if [[ -n "$vnet" || -n "$subnet" ]]; then
        if [[ -z "$vnet" || -z "$subnet" ]]; then
            echo "Para asociar el NSG a una subred se necesitan --vnet y --subnet juntos." >&2
            exit 1
        fi
        echo "Asociando NSG $nsg a la subred $subnet de $vnet."
        az network vnet subnet update --resource-group "$resource_group" \
            --vnet-name "$vnet" --name "$subnet" \
            --network-security-group "$nsg" --only-show-errors
    fi

    echo "Reglas base aplicadas al NSG $nsg."
    echo "Verificación: $0 check --resource-group $resource_group --nsg $nsg"
}

# Audita el NSG: una regla entrante que permita 22 o 3389 desde
# Internet (0.0.0.0/0 o *) es un riesgo y se marca con [RIESGO].
check() {
    local rules
    rules=$(az network nsg rule list --resource-group "$resource_group" --nsg-name "$nsg" \
        --query "[?direction=='Inbound'].{Regla:name, Prioridad:priority, Acceso:access, Protocolo:protocol, Puertos:join(',', destinationPortRanges), Origen:join(',', sourceAddressPrefixes)}" \
        -o tsv 2>/dev/null) || { echo "No se pudo leer el NSG $nsg en $resource_group." >&2; exit 1; }

    local findings=0
    while IFS=$'\t' read -r rule priority access protocol ports source; do
        [[ -z "$rule" ]] && continue
        local risk=""
        if [[ "$access" == "Allow" ]]; then
            case "$source" in
                "*" | "0.0.0.0/0" | "Internet")
                    case ",$ports," in
                        *",22,"*|*",3389,"*|*",22-3389,"*) risk=" [RIESGO: puerto de administración abierto a internet]" ;;
                    esac
                    ;;
            esac
        fi
        if [[ -n "$risk" ]]; then
            findings=$((findings + 1))
        fi
        printf '%s (prioridad %s, %s %s, puertos %s, origen %s)%s\n' \
            "$rule" "$priority" "$access" "$protocol" "$ports" "$source" "$risk"
    done <<< "$rules"

    if [[ "$findings" -eq 0 ]]; then
        echo "Sin reglas entrantes que expongan 22 o 3389 a internet."
    else
        echo "$findings regla(s) exponen un puerto de administración a internet. Ciérralas con: $0 apply --resource-group $resource_group --nsg $nsg"
        exit 2
    fi
}

show() {
    az network nsg rule list --resource-group "$resource_group" --nsg-name "$nsg" \
        --query "[].{Regla:name, Prioridad:priority, Dirección:direction, Acceso:access, Protocolo:protocol, Origen:sourceAddressPrefixes, Destino:destinationAddressPrefixes, Puertos:destinationPortRanges}" \
        -o table
}

[[ $# -ge 1 ]] || usage
require_tools
action="$1"; shift
parse_args "$@"

case "$action" in
    apply) require_session; apply ;;
    check) require_session; check ;;
    show)  require_session; show ;;
    *) echo "Acción no reconocida: $action" >&2; usage ;;
esac
