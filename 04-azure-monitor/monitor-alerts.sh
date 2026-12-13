#!/usr/bin/env bash
# Alertas con Azure Monitor: reglas de alerta de CPU, grupos de acción,
# consulta de métricas y revisión de alertas activas.
#
# Uso:
#   ./monitor-alerts.sh setup --resource-group rg-operaciones --vm vm-web-01 --email equipo-operaciones@contoso.com
#   ./monitor-alerts.sh list-rules  --resource-group rg-operaciones
#   ./monitor-alerts.sh list-active --resource-group rg-operaciones
#   ./monitor-alerts.sh metrics     --resource-group rg-operaciones --vm vm-web-01 [--hours 6]
#
# Requiere sesión: az login.

set -euo pipefail

usage() {
    echo "Uso: $0 <setup|list-rules|list-active|metrics> --resource-group RG [--vm VM] [--email EMAIL] [--hours N]"
    exit 1
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --resource-group) resource_group="$2"; shift 2 ;;
            --vm)             vm="$2"; shift 2 ;;
            --email)          email="$2"; shift 2 ;;
            --hours)          hours="$2"; shift 2 ;;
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
    setup)
        require "vm" "${vm:-}"
        require "email" "${email:-}"
        vm_id="$(az vm show -g "$resource_group" -n "$vm" --query id -o tsv)"
        action_group_name="ag-${vm}-cpu"

        az monitor action-group create \
            -g "$resource_group" -n "$action_group_name" \
            --short-name "${vm:0:12}" \
            --email-receiver "equipo" "$email"

        az monitor metrics alert create \
            -g "$resource_group" -n "alerta-cpu-${vm}" \
            --scopes "$vm_id" \
            --condition "avg Percentage CPU > 80" \
            --window-size 5m \
            --evaluation-frequency 1m \
            --severity 2 \
            --action "$action_group_name" \
            --description "CPU promedio mayor a 80% durante 5 minutos en $vm"

        echo "Regla de alerta creada: alerta-cpu-${vm} (CPU > 80% por 5 min, aviso a $email)."
        ;;
    list-rules)
        az monitor metrics alert list -g "$resource_group" \
            --query "[].{Regla:name, Severidad:severity, Habilitada:enabled}" -o table
        ;;
    list-active)
        az monitor activity-log list -g "$resource_group" --max-events 20 \
            --query "[].{Hora:eventTimestamp, Nivel:level, Estado:status.value, Descripcion:description}" -o table
        ;;
    metrics)
        require "vm" "${vm:-}"
        hours="${hours:-6}"
        vm_id="$(az vm show -g "$resource_group" -n "$vm" --query id -o tsv)"
        start_time="$(date -u -d "$hours hours ago" +%Y-%m-%dT%H:%M:%SZ)"
        az monitor metrics list \
            --resource "$vm_id" \
            --metric "Percentage CPU" \
            --interval PT1H \
            --aggregation Average \
            --start-time "$start_time" \
            --query "value[0].timeseries[0].data[].{Hora:timeStamp, CPU_promedio:average}" \
            -o table
        ;;
    *)
        usage
        ;;
esac
