#!/usr/bin/env bash
# Discos sin usar en Azure: un comando para listar los discos administrados
# que no tienen ninguna VM asociada y siguen cobrando cada mes.
#
# El comando, tal cual:
#   az disk list --query "[?managedBy==null].{Nombre:name, Grupo:resourceGroup, TamanoGB:diskSizeGb, SKU:sku.name, Ubicacion:location}" -o table
#
# Este script envuelve ese comando con una comprobación previa de sesión y
# un filtro opcional por grupo de recursos. No borra nada: solo lista.
#
# Uso:
#   ./discos-sin-usar.sh
#   ./discos-sin-usar.sh --resource-group rg-operaciones
#   ./discos-sin-usar.sh --format json
#
# Requiere: Azure CLI y sesión iniciada (az login). Lector basta sobre la
# suscripción o el grupo de recursos.
# Un disco sin VM asociada sigue cobrando: antes de borrarlo, confirma el
# nombre y que no tenga copias que necesites; borrarlo elimina sus datos.

set -euo pipefail

resource_group=""
format="table"

usage() {
    echo "Uso: $0 [--resource-group <grupo>] [--format table|json]" >&2
    exit 1
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --resource-group) resource_group="$2"; shift 2 ;;
        --format)         format="$2"; shift 2 ;;
        -h|--help)        usage ;;
        *) echo "Opción no reconocida: $1" >&2; usage ;;
    esac
done

case "$format" in
    table|json) ;;
    *) echo "Formato no válido: $format (usa table o json)" >&2; exit 1 ;;
esac

if ! az account show >/dev/null 2>&1; then
    echo "Sin sesión de Azure CLI. Inicia sesión primero: az login" >&2
    exit 1
fi

query="[?managedBy==null].{Nombre:name, Grupo:resourceGroup, TamanoGB:diskSizeGb, SKU:sku.name, Ubicacion:location}"

args=(disk list --query "$query" -o "$format")
if [[ -n "$resource_group" ]]; then
    args+=(--resource-group "$resource_group")
fi

echo "Discos administrados sin ninguna VM asociada (siguen cobrando):"
az "${args[@]}"
