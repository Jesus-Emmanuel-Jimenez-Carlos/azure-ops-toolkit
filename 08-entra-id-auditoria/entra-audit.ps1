# Auditoría de accesos en Microsoft Entra ID con Microsoft Graph PowerShell:
# usuarios inactivos, registro de MFA, directivas de acceso condicional y
# revisión de roles (Entra ID y RBAC de Azure).
#
# Uso:
#   .\entra-audit.ps1 -Action InactiveUsers [-Days 90]
#   .\entra-audit.ps1 -Action MfaStatus
#   .\entra-audit.ps1 -Action ConditionalAccess
#   .\entra-audit.ps1 -Action RoleReview
#   .\entra-audit.ps1 -Action Report [-Days 90] [-Output auditoria-accesos.csv]
#
# Requiere sesión: Connect-MgGraph (ámbitos User.Read.All, AuditLog.Read.All,
# Policy.Read.All, RoleManagement.Read.Directory) y Connect-AzAccount para
# la parte de RBAC. El informe de registro de MFA
# (credentialUserRegistrationDetails) es un informe de Entra ID P1/P2: en un
# tenant sin esa licencia puede venir vacío.
#
# Estos scripts solo leen: no crean, modifican ni eliminan nada.

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('InactiveUsers', 'MfaStatus', 'ConditionalAccess', 'RoleReview', 'Report')]
    [string]$Action,

    [int]$Days = 90,

    [string]$Output = 'auditoria-accesos.csv'
)

$GraphScopes = @(
    'User.Read.All'
    'AuditLog.Read.All'
    'Policy.Read.All'
    'RoleManagement.Read.Directory'
)

function Connect-AuditSession {
    if (-not (Get-MgContext)) {
        Connect-MgGraph -Scopes $GraphScopes -ErrorAction Stop
    }
}

# Fecha límite en UTC: usuarios cuyo último inicio de sesión sea anterior.
function Get-CutoffDate {
    return (Get-Date).ToUniversalTime().AddDays(-$Days).ToString('yyyy-MM-ddTHH:mm:ssZ')
}

# Usuarios sin iniciar sesión desde la fecha límite. La consulta por
# signInActivity requiere ConsistencyLevel eventual.
function Get-InactiveUsers {
    Connect-AuditSession
    $cutoff = Get-CutoffDate
    $count = 0
    Get-MgUser -All -ConsistencyLevel eventual -CountVariable count `
        -Filter "signInActivity/lastSignInDateTime le $cutoff" `
        -Property Id, DisplayName, UserPrincipalName, AccountEnabled, CreatedDateTime, SignInActivity `
        | Select-Object DisplayName, UserPrincipalName, AccountEnabled,
            @{ Name = 'LastSignInDateTime'; Expression = { $_.SignInActivity.LastSignInDateTime } }
}

# Registro de MFA por usuario (informe de registro de credenciales, beta).
function Get-MfaStatus {
    Connect-AuditSession
    $uri = 'https://graph.microsoft.com/beta/reports/credentialUserRegistrationDetails?$select=userPrincipalName,userDisplayName,isMfaRegistered,isMfaCapable,isSsprRegistered&$top=999'
    $response = Invoke-MgGraphRequest -Method GET -Uri $uri
    $response.value | Select-Object UserDisplayName, UserPrincipalName, IsMfaRegistered, IsMfaCapable
}

# Directivas de acceso condicional con su estado: Enabled, Disabled o
# EnabledForReportingButNotEnforced (solo informe, sin aplicar).
function Get-ConditionalAccess {
    Connect-AuditSession
    Get-MgIdentityConditionalAccessPolicy -All `
        -Property Id, DisplayName, State, CreatedDateTime `
        | Select-Object DisplayName, State, CreatedDateTime
}

# Roles de directorio de Entra ID con sus miembros, y asignaciones RBAC
# privilegiadas de Azure (Owner y User Access Administrator).
function Get-RoleReview {
    Connect-AuditSession
    Write-Output '== Roles de directorio de Entra ID =='
    Get-MgDirectoryRole -All -ExpandProperty members -Property Id, DisplayName `
        | ForEach-Object {
            $members = ($_.Members | ForEach-Object { $_.AdditionalProperties['userPrincipalName'] }) -join '; '
            [PSCustomObject]@{
                Role    = $_.DisplayName
                Members = $members
            }
        } | Format-Table -AutoSize
    Write-Output ''
    Write-Output '== Asignaciones RBAC privilegiadas de Azure =='
    Get-AzRoleAssignment `
        | Where-Object { $_.RoleDefinitionName -in 'Owner', 'User Access Administrator' } `
        | Select-Object SignInName, RoleDefinitionName, Scope `
        | Format-Table -AutoSize
}

# Informe CSV: cada usuario inactivo con su último inicio de sesión y su
# registro de MFA, cruzados por nombre principal de usuario.
function Export-AuditReport {
    $inactive = Get-InactiveUsers
    $mfa = Get-MfaStatus
    $mfaByUpn = @{}
    foreach ($entry in $mfa) {
        $mfaByUpn[$entry.UserPrincipalName] = $entry.IsMfaRegistered
    }
    $inactive | ForEach-Object {
        [PSCustomObject]@{
            DisplayName        = $_.DisplayName
            UserPrincipalName  = $_.UserPrincipalName
            AccountEnabled     = $_.AccountEnabled
            LastSignInDateTime = if ($_.LastSignInDateTime) { $_.LastSignInDateTime } else { 'nunca' }
            MfaRegistered      = if ($mfaByUpn.ContainsKey($_.UserPrincipalName)) { $mfaByUpn[$_.UserPrincipalName] } else { 'sin dato' }
        }
    } | Export-Csv -Path $Output -NoTypeInformation -Encoding UTF8
    Write-Output "Informe escrito en $Output"
}

switch ($Action) {
    'InactiveUsers'     { Get-InactiveUsers | Format-Table -AutoSize }
    'MfaStatus'         { Get-MfaStatus | Format-Table -AutoSize }
    'ConditionalAccess' { Get-ConditionalAccess | Format-Table -AutoSize }
    'RoleReview'        { Get-RoleReview }
    'Report'            { Export-AuditReport }
}
