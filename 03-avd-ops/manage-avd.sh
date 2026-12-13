#!/usr/bin/env bash
# Operación de pools de Azure Virtual Desktop (AVD) y sesiones con Azure CLI.
#
# Uso:
#   ./manage-avd.sh list-hosts    --resource-group rg-avd --host-pool hp-operaciones
#   ./manage-avd.sh list-sessions --resource-group rg-avd --host-pool hp-operaciones --session-host sh-avd-0.contoso.com
#   ./manage-avd.sh drain-host    --resource-group rg-avd --host-pool hp-operaciones --session-host sh-avd-0.contoso.com
#   ./manage-avd.sh enable-host   --resource-group rg-avd --host-pool hp-operaciones --session-host sh-avd-0.contoso.com
#   ./manage-avd.sh logoff-session --resource-group rg-avd --host-pool hp-operaciones --session-host sh-avd-0.contoso.com --session-id 3
#   ./manage-avd.sh restart-host  --resource-group rg-avd --vm sh-avd-0
#
# Requiere sesión: az login. Cerrar una sesión activa puede hacer perder
# trabajo no guardado: avisa al usuario antes y drena el host primero.

set -euo pipefail

usage() {
    echo "Uso: $0 <list-hosts|list-sessions|drain-host|enable-host|logoff-session|restart-host> --resource-group RG --host-pool POOL [--session-host HOST] [--session-id ID] [--vm VM]"
    exit 1
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --resource-group) resource_group="$2"; shift 2 ;;
            --host-pool)      host_pool="$2"; shift 2 ;;
            --session-host)   session_host="$2"; shift 2 ;;
            --session-id)     session_id="$2"; shift 2 ;;
            --vm)             vm="$2"; shift 2 ;;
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
require "host-pool" "${host_pool:-}"

case "$action" in
    list-hosts)
        az desktopvirtualization hostpool sessionhost list \
            -g "$resource_group" --host-pool-name "$host_pool" \
            --query "[].{Host:name, Estado:status, AceptaSesiones:allowNewSession, Sesiones:session, UltimoLatido:lastHeartBeat}" \
            -o table
        ;;
    list-sessions)
        require "session-host" "${session_host:-}"
        az desktopvirtualization user-session list \
            -g "$resource_group" --host-pool-name "$host_pool" \
            --session-host-name "$session_host" \
            --query "[].{Id:id, Usuario:userPrincipalName, Estado:sessionState, Inicio:createTime}" \
            -o table
        ;;
    drain-host)
        require "session-host" "${session_host:-}"
        az desktopvirtualization hostpool sessionhost update \
            -g "$resource_group" --host-pool-name "$host_pool" \
            --name "$session_host" --allow-new-session false
        echo "Host drenado: $session_host ya no acepta sesiones nuevas."
        ;;
    enable-host)
        require "session-host" "${session_host:-}"
        az desktopvirtualization hostpool sessionhost update \
            -g "$resource_group" --host-pool-name "$host_pool" \
            --name "$session_host" --allow-new-session true
        echo "Host habilitado: $session_host vuelve a aceptar sesiones nuevas."
        ;;
    logoff-session)
        require "session-host" "${session_host:-}"
        require "session-id" "${session_id:-}"
        read -rp "Se cerrará la sesión $session_id en $session_host. Escribe SI para confirmar: " confirm
        [[ "$confirm" == "SI" ]] || { echo "Operación cancelada."; exit 0; }
        az desktopvirtualization user-session delete \
            -g "$resource_group" --host-pool-name "$host_pool" \
            --session-host-name "$session_host" --name "$session_id" --yes
        echo "Sesión $session_id cerrada en $session_host."
        ;;
    restart-host)
        require "vm" "${vm:-}"
        az vm restart -g "$resource_group" -n "$vm"
        echo "Reinicio iniciado en la VM del host de sesión: $vm"
        ;;
    *)
        usage
        ;;
esac
