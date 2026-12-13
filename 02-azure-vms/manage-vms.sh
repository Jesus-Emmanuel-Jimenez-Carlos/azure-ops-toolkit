#!/usr/bin/env bash
# Ciclo de vida y operaciones de máquinas virtuales en Azure con Azure CLI.
#
# Uso:
#   ./manage-vms.sh status  --resource-group rg-operaciones
#   ./manage-vms.sh start   --resource-group rg-operaciones --vm vm-web-01
#   ./manage-vms.sh stop    --resource-group rg-operaciones --vm vm-web-01
#   ./manage-vms.sh restart --resource-group rg-operaciones --vm vm-web-01
#   ./manage-vms.sh resize  --resource-group rg-operaciones --vm vm-web-01 --size Standard_D2s_v5
#   ./manage-vms.sh create  --resource-group rg-operaciones --vm vm-app-02 --image Ubuntu2204 --size Standard_B2s
#   ./manage-vms.sh delete  --resource-group rg-operaciones --vm vm-temporal-01
#   ./manage-vms.sh boot-log --resource-group rg-operaciones --vm vm-web-01
#
# Requiere sesión: az login. El redimensionado detiene la VM; el borrado
# elimina también los discos asociados cuando se confirma.

set -euo pipefail

usage() {
    echo "Uso: $0 <status|start|stop|restart|resize|create|delete|boot-log> --resource-group RG [--vm VM] [--size SIZE] [--image IMAGE]"
    exit 1
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --resource-group) resource_group="$2"; shift 2 ;;
            --vm)             vm="$2"; shift 2 ;;
            --size)           size="$2"; shift 2 ;;
            --image)          image="$2"; shift 2 ;;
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
    status)
        az vm list -d -g "$resource_group" \
            --query "[].{Nombre:name, Estado:powerState, Tamaño:hardwareProfile.vmSize, Ubicación:location}" \
            -o table
        ;;
    start)
        require "vm" "${vm:-}"
        az vm start -g "$resource_group" -n "$vm"
        ;;
    stop)
        require "vm" "${vm:-}"
        az vm stop -g "$resource_group" -n "$vm"
        ;;
    restart)
        require "vm" "${vm:-}"
        az vm restart -g "$resource_group" -n "$vm"
        echo "VM reiniciada: $vm"
        ;;
    resize)
        require "vm" "${vm:-}"
        require "size" "${size:-}"
        echo "El redimensionado detiene la VM $vm."
        az vm deallocate -g "$resource_group" -n "$vm"
        az vm resize -g "$resource_group" -n "$vm" --size "$size"
        az vm start -g "$resource_group" -n "$vm"
        az vm show -g "$resource_group" -n "$vm" \
            --query "{Nombre:name, Tamaño:hardwareProfile.vmSize, Estado:provisioningState}" -o table
        ;;
    create)
        require "vm" "${vm:-}"
        require "image" "${image:-}"
        require "size" "${size:-}"
        read -rp "Nombre del usuario administrador: " admin_user
        az vm create \
            -g "$resource_group" -n "$vm" \
            --image "$image" --size "$size" \
            --admin-username "$admin_user" \
            --generate-ssh-keys
        ;;
    delete)
        require "vm" "${vm:-}"
        read -rp "Se eliminará la VM $vm y sus discos. Escribe SI para confirmar: " confirm
        [[ "$confirm" == "SI" ]] || { echo "Operación cancelada."; exit 0; }
        az vm delete -g "$resource_group" -n "$vm" --yes
        echo "VM eliminada: $vm"
        ;;
    boot-log)
        require "vm" "${vm:-}"
        az vm boot-diagnostics get-boot-log -g "$resource_group" -n "$vm"
        ;;
    *)
        usage
        ;;
esac
