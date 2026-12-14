#!/usr/bin/env bash
# FinOps y costos en Azure con Azure CLI: presupuestos con alertas, discos
# sin usar y máquinas virtuales sobredimensionadas.
#
# Uso:
#   ./cost-alerts.sh budget-create --budget-name presupuesto-mensual --amount 50 --email equipo-operaciones@contoso.com
#   ./cost-alerts.sh budget-create --budget-name presupuesto-rg --amount 50 --email equipo-operaciones@contoso.com --resource-group rg-operaciones
#   ./cost-alerts.sh budget-show --budget-name presupuesto-mensual
#   ./cost-alerts.sh budget-list
#   ./cost-alerts.sh unattached-disks
#   ./cost-alerts.sh oversized-vms [--threshold 10] [--days 7]
#
# Los presupuestos solo avisan: no detienen el gasto. Los datos de costo
# llegan con horas de retraso. Estos scripts no borran nada.
# Requiere sesión: az login.

set -euo pipefail

usage() {
    echo "Uso: $0 <budget-create|budget-show|budget-list|unattached-disks|oversized-vms> [opciones]" >&2
    exit 1
}

# Lee pares --clave valor en variables del mismo nombre con guiones convertidos a guiones bajos.
parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --budget-name)    budget_name="$2"; shift 2 ;;
            --amount)         amount="$2"; shift 2 ;;
            --email)          email="$2"; shift 2 ;;
            --resource-group) resource_group="$2"; shift 2 ;;
            --start-date)     start_date="$2"; shift 2 ;;
            --end-date)       end_date="$2"; shift 2 ;;
            --threshold)      threshold="$2"; shift 2 ;;
            --days)           days="$2"; shift 2 ;;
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

budget_create() {
    require budget-name "${budget_name:-}"
    require amount "${amount:-}"
    require email "${email:-}"
    local start="${start_date:-$(date +%Y-%m-01)}"
    local end="${end_date:-$(date -d "+12 months" +%Y-%m-01)}"
    local notifications
    notifications=$(cat <<EOF
{
  "actual_GreaterThan_80_Percent": {
    "enabled": true,
    "operator": "GreaterThan",
    "threshold": 80,
    "thresholdType": "Actual",
    "contactEmails": ["$email"]
  },
  "forecasted_GreaterThan_100_Percent": {
    "enabled": true,
    "operator": "GreaterThan",
    "threshold": 100,
    "thresholdType": "Forecasted",
    "contactEmails": ["$email"]
  }
}
EOF
)
    local args=(consumption budget create
        --budget-name "$budget_name"
        --amount "$amount"
        --category Cost
        --time-grain Monthly
        --start-date "$start"
        --end-date "$end"
        --notifications "$notifications")
    if [[ -n "${resource_group:-}" ]]; then
        args+=(--resource-group "$resource_group")
    fi
    az "${args[@]}"
}

budget_show() {
    require budget-name "${budget_name:-}"
    local args=(consumption budget show --budget-name "$budget_name"
        --query "{Nombre:name, Monto:amount, Gastado:currentSpend.amount, Moneda:currentSpend.unit, Periodo:timePeriod}")
    if [[ -n "${resource_group:-}" ]]; then
        args+=(--resource-group "$resource_group")
    fi
    az "${args[@]}" -o table
}

budget_list() {
    az consumption budget list \
        --query "[].{Nombre:name, Monto:amount, Periodo:timeGrain}" -o table
}

unattached_disks() {
    echo "Discos administrados sin ninguna VM asociada (siguen cobrando):"
    az disk list \
        --query "[?managedBy==null].{Nombre:name, Grupo:resourceGroup, TamanoGB:diskSizeGb, SKU:sku.name, Ubicacion:location}" \
        -o table
}

oversized_vms() {
    local threshold="${threshold:-10}" days="${days:-7}"
    local start end
    end=$(date -u +%Y-%m-%dT%H:%M:%SZ)
    start=$(date -u -d "$days days ago" +%Y-%m-%dT%H:%M:%SZ)
    echo "VMs con CPU promedio menor al ${threshold}% en los últimos ${days} días (candidatas a redimensionar):"
    printf '%-20s %-18s %s\n' "VM" "TAMAÑO" "CPU PROMEDIO"
    az vm list --query "[].{id:id, name:name, size:hardwareProfile.vmSize}" -o tsv |
    while IFS=$'\t' read -r id name size; do
        local values avg
        values=$(az monitor metrics list --resource "$id" --metric "Percentage CPU" \
            --interval PT1H --aggregation Average \
            --start-time "$start" --end-time "$end" \
            --query "value[0].timeseries[0].data[].average" -o tsv)
        avg=$(printf '%s\n' "$values" | awk '{s+=$1; n++} END {if (n>0) printf "%.1f", s/n}')
        if [[ -z "$avg" ]]; then
            printf '%-20s %-18s %s\n' "$name" "$size" "sin datos de CPU"
        elif awk -v a="$avg" -v t="$threshold" 'BEGIN {exit !(a < t)}'; then
            printf '%-20s %-18s %s%%\n' "$name" "$size" "$avg"
        fi
    done
}

[[ $# -ge 1 ]] || usage
action="$1"; shift
parse_args "$@"

case "$action" in
    budget-create)    budget_create ;;
    budget-show)      budget_show ;;
    budget-list)      budget_list ;;
    unattached-disks) unattached_disks ;;
    oversized-vms)    oversized_vms ;;
    *) echo "Acción no reconocida: $action" >&2; usage ;;
esac
