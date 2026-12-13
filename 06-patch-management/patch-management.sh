#!/usr/bin/env bash
# Gestión de parches con Azure Update Manager y ventanas de mantenimiento.
#
# Uso:
#   ./patch-management.sh assess --resource-group rg-operaciones --vm vm-web-01
#   ./patch-management.sh install --resource-group rg-operaciones --vm vm-web-01 [--classifications Critical,Security]
#   ./patch-management.sh maintenance-window --resource-group rg-operaciones --vm vm-web-01 --name ventana-domingo
#   ./patch-management.sh compliance --resource-group rg-operaciones
#
# Requiere sesión: az login. La instalación de parches puede requerir
# reinicio: ejecútala solo dentro de la ventana de mantenimiento acordada.

set -euo pipefail

usage() {
    echo "Uso: $0 <assess|install|maintenance-window|compliance> --resource-group RG [--vm VM] [--classifications LISTA] [--name NOMBRE]"
    exit 1
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --resource-group)  resource_group="$2"; shift 2 ;;
            --vm)              vm="$2"; shift 2 ;;
            --classifications) classifications="$2"; shift 2 ;;
            --name)            name="$2"; shift 2 ;;
            *) echo "Opción no reconocida: $1" >&2; usage ;;
        esac
    done
}

require() {
    local name="$1" value="${2:-}"
    if [[ -z "$value" ]]; then
        echo "Falta el parámetro --$name" >&2
        exit 1
    fi
}

action="${1:-}"
[[ -z "$action" ]] && usage
shift
parse_args "$@"

require "resource-group" "${resource_group:-}"

case "$action" in
    assess)
        require "vm" "${vm:-}"
        echo "Evaluando parches pendientes en $vm (no instala nada)..."
        az vm assess-patches -g "$resource_group" -n "$vm" \
            --query "{VM:name, CriticosSeguridad:assessmentResult.criticalAndSecurityPatchCount, Otros:assessmentResult.otherPatchCount, ReinicioPendiente:assessmentResult.rebootPending, InicioEvaluacion:assessmentResult.startDateTime}" \
            -o table
        ;;
    install)
        require "vm" "${vm:-}"
        classifications="${classifications:-Critical,Security}"
        echo "Instalando parches ($classifications) en $vm..."
        az vm install-patches -g "$resource_group" -n "$vm" \
            --maximum-duration PT2H \
            --reboot-setting IfRequired \
            --classifications-to-include-windows "$classifications"
        ;;
    maintenance-window)
        require "vm" "${vm:-}"
        require "name" "${name:-}"
        location="$(az group show -g "$resource_group" --query location -o tsv)"
        config_id="$(az maintenance configuration create \
            -g "$resource_group" -n "$name" \
            --maintenance-scope host \
            --location "$location" \
            --maintenance-window start-date-time="2026-12-20 02:00" duration="02:00" recur-every="Week" time-zone="America/Mexico_City" \
            --query id -o tsv)"
        az maintenance assignment create \
            -g "$resource_group" \
            --resource-name "$vm" \
            --provider-name Microsoft.Compute \
            --resource-type virtualMachines \
            --maintenance-configuration-id "$config_id" \
            --location "$location"
        echo "Ventana de mantenimiento '$name' creada y asignada a $vm (domingos 02:00-04:00, America/Mexico_City)."
        ;;
    compliance)
        echo "Reporte de cumplimiento de parches - grupo $resource_group"
        for vm_name in $(az vm list -g "$resource_group" --query "[].name" -o tsv); do
            az vm assess-patches -g "$resource_group" -n "$vm_name" \
                --query "{VM:name, CriticosSeguridad:assessmentResult.criticalAndSecurityPatchCount, Otros:assessmentResult.otherPatchCount, ReinicioPendiente:assessmentResult.rebootPending}" \
                -o table
        done
        ;;
    *)
        usage
        ;;
esac
