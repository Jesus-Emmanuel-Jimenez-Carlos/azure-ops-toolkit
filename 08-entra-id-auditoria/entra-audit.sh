#!/usr/bin/env bash
# Auditoría de accesos en Microsoft Entra ID con Azure CLI y Microsoft Graph:
# usuarios inactivos, registro de MFA, directivas de acceso condicional y
# revisión de roles (Entra ID y RBAC de Azure).
#
# Uso:
#   ./entra-audit.sh inactive-users [--days 90]
#   ./entra-audit.sh mfa-status
#   ./entra-audit.sh conditional-access
#   ./entra-audit.sh role-review
#   ./entra-audit.sh report [--days 90] [--output auditoria-accesos.csv]
#
# Requiere sesión: az login.
# Permisos de Microsoft Graph (delegados o de aplicación):
#   User.Read.All, AuditLog.Read.All, Policy.Read.All,
#   RoleManagement.Read.Directory.
# El informe de registro de MFA (credentialUserRegistrationDetails) es un
# informe de Entra ID P1/P2: en un tenant sin esa licencia puede venir vacío.
#
# Estos scripts solo leen: no crean, modifican ni eliminan nada.

set -euo pipefail

GRAPH="https://graph.microsoft.com"

usage() {
    echo "Uso: $0 <inactive-users|mfa-status|conditional-access|role-review|report> [opciones]" >&2
    echo "  inactive-users      [--days 90]                        Usuarios sin iniciar sesión en N días" >&2
    echo "  mfa-status                                             Quién tiene MFA registrado y quién no" >&2
    echo "  conditional-access                                     Directivas de acceso condicional y su estado" >&2
    echo "  role-review                                            Roles de directorio con miembros y asignaciones RBAC privilegiadas" >&2
    echo "  report              [--days 90] [--output archivo.csv] Informe CSV: usuarios, último inicio de sesión y MFA" >&2
    exit 1
}

require_tools() {
    command -v az >/dev/null 2>&1 || { echo "Azure CLI (az) no está instalada o no está en el PATH." >&2; exit 1; }
    command -v jq >/dev/null 2>&1 || { echo "jq no está instalado o no está en el PATH." >&2; exit 1; }
}

# Lee pares --clave valor en variables del mismo nombre con guiones convertidos a guiones bajos.
parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --days)           days="$2"; shift 2 ;;
            --output)         output="$2"; shift 2 ;;
            *) echo "Opción no reconocida: $1" >&2; usage ;;
        esac
    done
}

days=90
output="auditoria-accesos.csv"

# Fecha límite en UTC: usuarios cuyo último inicio de sesión sea anterior.
cutoff_date() {
    date -u -d "$days days ago" +%Y-%m-%dT00:00:00Z
}

# Usuarios sin iniciar sesión desde la fecha límite. Consulta avanzada de
# Graph: requiere el encabezado ConsistencyLevel=eventual.
inactive_users() {
    local cutoff
    cutoff="$(cutoff_date)"
    az rest --method get \
        --headers "ConsistencyLevel=eventual" \
        --url "$GRAPH/v1.0/users?\$count=true&\$select=id,displayName,userPrincipalName,accountEnabled,createdDateTime,signInActivity&\$filter=signInActivity/lastSignInDateTime le ${cutoff}&\$top=999" \
        | jq -r '.value[] | [.displayName, .userPrincipalName, (.accountEnabled | tostring), (.signInActivity.lastSignInDateTime // "nunca")] | @tsv'
}

# Registro de MFA por usuario (informe de registro de credenciales, beta).
mfa_status() {
    az rest --method get \
        --url "$GRAPH/beta/reports/credentialUserRegistrationDetails?\$select=userPrincipalName,userDisplayName,isMfaRegistered,isMfaCapable,isSsprRegistered&\$top=999" \
        | jq -r '.value[] | [.userDisplayName, .userPrincipalName, (.isMfaRegistered | tostring), (.isMfaCapable | tostring)] | @tsv'
}

# Directivas de acceso condicional con su estado: enabled, disabled o
# enabledForReportingButNotEnforced (solo informe, sin aplicar).
conditional_access() {
    az rest --method get \
        --url "$GRAPH/v1.0/identity/conditionalAccess/policies?\$select=id,displayName,state,createdDateTime&\$top=999" \
        | jq -r '.value[] | [.displayName, .state, .createdDateTime] | @tsv'
}

# Roles de directorio de Entra ID con sus miembros, y asignaciones RBAC
# privilegiadas de Azure (Propietario y Administrador de acceso de usuario).
role_review() {
    echo "== Roles de directorio de Entra ID =="
    az rest --method get \
        --url "$GRAPH/v1.0/directoryRoles?\$expand=members(\$select=id,displayName,userPrincipalName)&\$select=id,displayName&\$top=999" \
        | jq -r '.value[] | "\(.displayName)\t\(.members | length) miembro(s)\t\(.members[]?.userPrincipalName // "" | select(. != ""))"'
    echo
    echo "== Asignaciones RBAC privilegiadas de Azure =="
    az role assignment list --all --include-groups --include-inherited \
        --query "[?roleDefinitionName=='Owner' || roleDefinitionName=='User Access Administrator'].[principalName, roleDefinitionName, scope]" \
        -o tsv
}

# Informe CSV: cada usuario con su último inicio de sesión y su registro de
# MFA, cruzando el listado de usuarios con el informe de registro de
# credenciales por nombre principal de usuario.
report() {
    local cutoff
    cutoff="$(cutoff_date)"
    local users_json mfa_json
    users_json="$(az rest --method get \
        --headers "ConsistencyLevel=eventual" \
        --url "$GRAPH/v1.0/users?\$count=true&\$select=displayName,userPrincipalName,accountEnabled,signInActivity&\$filter=signInActivity/lastSignInDateTime le ${cutoff}&\$top=999")"
    mfa_json="$(az rest --method get \
        --url "$GRAPH/beta/reports/credentialUserRegistrationDetails?\$select=userPrincipalName,isMfaRegistered&\$top=999")"
    {
        echo "displayName,userPrincipalName,accountEnabled,lastSignInDateTime,mfaRegistered"
        jq -r --argjson mfa "$mfa_json" '
            ($mfa.value | map({(.userPrincipalName): .isMfaRegistered}) | add) as $mfa_by_upn
            | .value[] | [
                .displayName,
                .userPrincipalName,
                (.accountEnabled | tostring),
                (.signInActivity.lastSignInDateTime // "nunca"),
                ($mfa_by_upn[.userPrincipalName] // "sin dato" | tostring)
            ] | @csv
        ' <<< "$users_json"
    } > "$output"
    echo "Informe escrito en $output"
}

action="${1:-}"; shift || true
case "$action" in
    inactive-users)      require_tools; parse_args "$@"; inactive_users ;;
    mfa-status)          require_tools; parse_args "$@"; mfa_status ;;
    conditional-access)  require_tools; parse_args "$@"; conditional_access ;;
    role-review)         require_tools; parse_args "$@"; role_review ;;
    report)              require_tools; parse_args "$@"; report ;;
    --help|-h|"")        usage ;;
    *) echo "Acción no reconocida: $action" >&2; usage ;;
esac
