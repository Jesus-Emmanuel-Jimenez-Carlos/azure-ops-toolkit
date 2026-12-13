#!/usr/bin/env bash
# Gestión de usuarios, grupos y accesos en Microsoft Entra ID con Azure CLI.
#
# Uso:
#   ./manage-entra-id.sh new-user --upn ana.ruiz@contoso.com --display-name "Ana Ruiz"
#   ./manage-entra-id.sh remove-user --upn ana.ruiz@contoso.com
#   ./manage-entra-id.sh new-group --display-name "Soporte Nivel 2"
#   ./manage-entra-id.sh add-group-member --group <id-grupo> --member-id <id-usuario>
#   ./manage-entra-id.sh assign-role --assignee <id-usuario> --role Reader --scope <alcance>
#   ./manage-entra-id.sh remove-role-assignment --assignee <id-usuario> --role Reader --scope <alcance>
#   ./manage-entra-id.sh list-users
#   ./manage-entra-id.sh list-groups
#   ./manage-entra-id.sh review-access --scope <alcance>
#
# La contraseña temporal se solicita de forma interactiva y no se guarda
# en el script ni en ningún archivo. Requiere sesión: az login.

set -euo pipefail

usage() {
    echo "Uso: $0 <new-user|remove-user|new-group|add-group-member|assign-role|remove-role-assignment|list-users|list-groups|review-access> [opciones]"
    exit 1
}

# Lee pares --clave valor en variables del mismo nombre con guiones convertidos a guiones bajos.
parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --upn)              upn="$2"; shift 2 ;;
            --display-name)     display_name="$2"; shift 2 ;;
            --group)            group="$2"; shift 2 ;;
            --member-id)        member_id="$2"; shift 2 ;;
            --assignee)         assignee="$2"; shift 2 ;;
            --role)             role="$2"; shift 2 ;;
            --scope)            scope="$2"; shift 2 ;;
            --resource-group)   resource_group="$2"; shift 2 ;;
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

case "$action" in
    new-user)
        require "upn" "${upn:-}"
        require "display-name" "${display_name:-}"
        read -rsp "Contraseña temporal para $upn: " password
        echo
        az ad user create \
            --display-name "$display_name" \
            --user-principal-name "$upn" \
            --password "$password" \
            --force-change-password-next-sign-in true
        ;;
    remove-user)
        require "upn" "${upn:-}"
        user_id="$(az ad user show --id "$upn" --query id -o tsv)"
        read -rp "Se eliminará al usuario $upn ($user_id). Escribe SI para confirmar: " confirm
        [[ "$confirm" == "SI" ]] || { echo "Operación cancelada."; exit 0; }
        az ad user delete --id "$user_id"
        echo "Usuario eliminado: $upn"
        ;;
    new-group)
        require "display-name" "${display_name:-}"
        mail_nickname="$(echo "$display_name" | tr -cd 'a-zA-Z0-9' | tr '[:upper:]' '[:lower:]')"
        az ad group create --display-name "$display_name" --mail-nickname "$mail_nickname"
        ;;
    add-group-member)
        require "group" "${group:-}"
        require "member-id" "${member_id:-}"
        az ad group member add --group "$group" --member-id "$member_id"
        echo "Usuario $member_id agregado al grupo $group."
        ;;
    assign-role)
        require "assignee" "${assignee:-}"
        require "role" "${role:-}"
        require "scope" "${scope:-}"
        az role assignment create --assignee "$assignee" --role "$role" --scope "$scope"
        ;;
    remove-role-assignment)
        require "assignee" "${assignee:-}"
        require "role" "${role:-}"
        require "scope" "${scope:-}"
        az role assignment delete --assignee "$assignee" --role "$role" --scope "$scope"
        echo "Asignación de rol retirada: $role a $assignee en $scope."
        ;;
    list-users)
        az ad user list --query "[].{Nombre:displayName, UPN:userPrincipalName, Id:id}" -o table
        ;;
    list-groups)
        az ad group list --query "[].{Nombre:displayName, Id:id}" -o table
        ;;
    review-access)
        require "scope" "${scope:-}"
        az role assignment list --scope "$scope" \
            --query "[].{Usuario:principalName, Rol:roleDefinitionName, Alcance:scope}" -o table
        ;;
    *)
        usage
        ;;
esac
