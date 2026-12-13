#!/usr/bin/env bash
# Storage Accounts y verificación de respaldos con Azure CLI.
#
# Uso:
#   ./storage-backups.sh upload --resource-group rg-operaciones --account stalacen01 --container respaldos --file ./reporte-mensual.pdf
#   ./storage-backups.sh list-blobs --resource-group rg-operaciones --account stalacen01 --container respaldos
#   ./storage-backups.sh enable-backup --resource-group rg-operaciones --vault rsv-operaciones --vm vm-web-01
#   ./storage-backups.sh list-recovery-points --resource-group rg-operaciones --vault rsv-operaciones --vm vm-web-01
#   ./storage-backups.sh list-backup-jobs --resource-group rg-operaciones --vault rsv-operaciones
#
# Requiere sesión: az login. Los nombres de cuentas de almacenamiento son
# únicos en todo Azure: usa un nombre propio.

set -euo pipefail

usage() {
    echo "Uso: $0 <upload|list-blobs|enable-backup|list-recovery-points|list-backup-jobs> --resource-group RG [--account CUENTA] [--container CONTENEDOR] [--file ARCHIVO] [--vault ALMACEN] [--vm VM]"
    exit 1
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --resource-group) resource_group="$2"; shift 2 ;;
            --account)        account="$2"; shift 2 ;;
            --container)      container="$2"; shift 2 ;;
            --file)           file="$2"; shift 2 ;;
            --vault)          vault="$2"; shift 2 ;;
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

# Nombres que Azure Backup usa para identificar una VM protegida.
backup_container_name() { echo "iaasvmcontainer;iaasvmcontainerv2;${resource_group};${vm}"; }
backup_item_name()       { echo "vm;iaasvmcontainerv2;${resource_group};${vm}"; }

action="${1:-}"
[[ -z "$action" ]] && usage
shift
parse_args "$@"

require "resource-group" "${resource_group:-}"

case "$action" in
    upload)
        require "account" "${account:-}"
        require "container" "${container:-}"
        require "file" "${file:-}"
        [[ -f "$file" ]] || { echo "No se encontró el archivo: $file" >&2; exit 1; }
        az storage account create -g "$resource_group" -n "$account" \
            --sku Standard_LRS --kind StorageV2 --allow-blob-public-access false \
            --output none
        az storage container create --account-name "$account" -n "$container" \
            --auth-mode login --output none
        az storage blob upload --account-name "$account" -c "$container" \
            --file "$file" --name "$(basename "$file")" --auth-mode login \
            --overwrite false
        echo "Archivo subido: $(basename "$file") al contenedor $container."
        ;;
    list-blobs)
        require "account" "${account:-}"
        require "container" "${container:-}"
        az storage blob list --account-name "$account" -c "$container" \
            --auth-mode login \
            --query "[].{Nombre:name, Tamaño:properties.contentLength, Modificado:properties.lastModified}" \
            -o table
        ;;
    enable-backup)
        require "vault" "${vault:-}"
        require "vm" "${vm:-}"
        az backup vault create -g "$resource_group" -n "$vault" --location "$(az group show -g "$resource_group" --query location -o tsv)" --output none
        az backup protection enable-for-vm \
            -g "$resource_group" --vault-name "$vault" --vm "$vm" \
            --policy-name DefaultPolicy
        echo "VM $vm dada de alta en Azure Backup (directiva DefaultPolicy)."
        ;;
    list-recovery-points)
        require "vault" "${vault:-}"
        require "vm" "${vm:-}"
        az backup recoverypoint list \
            -g "$resource_group" --vault-name "$vault" \
            --container-name "$(backup_container_name)" \
            --item-name "$(backup_item_name)" \
            --query "[].{Fecha:recoveryPointTime, Tipo:recoveryPointType}" \
            -o table
        ;;
    list-backup-jobs)
        require "vault" "${vault:-}"
        az backup job list -g "$resource_group" --vault-name "$vault" \
            --query "[].{Operación:operation, Estado:status, Inicio:startTime, Fin:endTime}" \
            -o table
        ;;
    *)
        usage
        ;;
esac
