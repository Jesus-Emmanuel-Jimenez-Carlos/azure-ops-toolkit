<#
.SYNOPSIS
    Gestión de usuarios, grupos y accesos en Microsoft Entra ID.

.DESCRIPTION
    Alta y baja de usuarios, creación de grupos, asignación a grupos y roles,
    y revisión de accesos. Usa el módulo Az de PowerShell.

    La contraseña temporal se solicita de forma interactiva y no se guarda
    en el script ni en ningún archivo.

.PARAMETER Action
    Acción a ejecutar: NewUser, RemoveUser, NewGroup, AddGroupMember,
    AssignRole, RemoveRoleAssignment, ListUsers, ListGroups, ReviewAccess.

.PARAMETER UserPrincipalName
    Nombre principal de usuario, por ejemplo: ana.ruiz@contoso.com

.PARAMETER DisplayName
    Nombre para mostrar del usuario o del grupo.

.PARAMETER GroupObjectId
    Identificador de objeto del grupo en Entra ID.

.PARAMETER UserObjectId
    Identificador de objeto del usuario en Entra ID.

.PARAMETER RoleName
    Nombre del rol de Azure, por ejemplo: Reader, Contributor.

.PARAMETER Scope
    Alcance de la asignación de rol, por ejemplo:
    /subscriptions/<id>/resourceGroups/rg-operaciones

.EXAMPLE
    .\manage-entra-id.ps1 -Action NewUser -UserPrincipalName "ana.ruiz@contoso.com" -DisplayName "Ana Ruiz"
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("NewUser", "RemoveUser", "NewGroup", "AddGroupMember", "AssignRole", "RemoveRoleAssignment", "ListUsers", "ListGroups", "ReviewAccess")]
    [string]$Action,

    [string]$UserPrincipalName,
    [string]$DisplayName,
    [string]$GroupObjectId,
    [string]$UserObjectId,
    [string]$RoleName,
    [string]$Scope
)

$ErrorActionPreference = "Stop"

switch ($Action) {
    "NewUser" {
        if (-not $UserPrincipalName -or -not $DisplayName) {
            throw "NewUser requiere -UserPrincipalName y -DisplayName."
        }
        $mailNickname = ($UserPrincipalName -split "@")[0]
        $securePassword = Read-Host "Contraseña temporal para $UserPrincipalName" -AsSecureString
        $user = New-AzADUser -DisplayName $DisplayName `
            -UserPrincipalName $UserPrincipalName `
            -MailNickname $mailNickname `
            -Password $securePassword `
            -AccountEnabled $true
        Write-Output "Usuario creado: $($user.DisplayName) ($($user.UserPrincipalName)) - Id: $($user.Id)"
        Write-Output "El usuario debe cambiar la contraseña temporal en su primer inicio de sesión."
    }

    "RemoveUser" {
        if (-not $UserPrincipalName) {
            throw "RemoveUser requiere -UserPrincipalName."
        }
        $user = Get-AzADUser -UserPrincipalName $UserPrincipalName
        if (-not $user) {
            throw "No se encontró el usuario $UserPrincipalName."
        }
        $confirmation = Read-Host "Se eliminará a $($user.DisplayName) ($UserPrincipalName). Escribe SI para confirmar"
        if ($confirmation -ne "SI") {
            Write-Output "Operación cancelada."
            return
        }
        Remove-AzADUser -ObjectId $user.Id
        Write-Output "Usuario eliminado: $UserPrincipalName"
    }

    "NewGroup" {
        if (-not $DisplayName) {
            throw "NewGroup requiere -DisplayName."
        }
        $mailNickname = ($DisplayName -replace "[^a-zA-Z0-9]", "").ToLower()
        $group = New-AzADGroup -DisplayName $DisplayName -MailNickname $mailNickname -SecurityEnabled $true
        Write-Output "Grupo creado: $($group.DisplayName) - Id: $($group.Id)"
    }

    "AddGroupMember" {
        if (-not $GroupObjectId -or -not $UserObjectId) {
            throw "AddGroupMember requiere -GroupObjectId y -UserObjectId."
        }
        Add-AzADGroupMember -TargetGroupObjectId $GroupObjectId -MemberObjectId $UserObjectId
        Write-Output "Usuario $UserObjectId agregado al grupo $GroupObjectId."
    }

    "AssignRole" {
        if (-not $UserObjectId -or -not $RoleName -or -not $Scope) {
            throw "AssignRole requiere -UserObjectId, -RoleName y -Scope."
        }
        $assignment = New-AzRoleAssignment -ObjectId $UserObjectId -RoleDefinitionName $RoleName -Scope $Scope
        Write-Output "Rol asignado: $RoleName a $UserObjectId en $Scope (Id: $($assignment.Id))."
    }

    "RemoveRoleAssignment" {
        if (-not $UserObjectId -or -not $RoleName -or -not $Scope) {
            throw "RemoveRoleAssignment requiere -UserObjectId, -RoleName y -Scope."
        }
        Remove-AzRoleAssignment -ObjectId $UserObjectId -RoleDefinitionName $RoleName -Scope $Scope
        Write-Output "Asignación de rol retirada: $RoleName a $UserObjectId en $Scope."
    }

    "ListUsers" {
        Get-AzADUser | Select-Object DisplayName, UserPrincipalName, Id, AccountEnabled |
            Format-Table -AutoSize
    }

    "ListGroups" {
        Get-AzADGroup | Select-Object DisplayName, Id, SecurityEnabled |
            Format-Table -AutoSize
    }

    "ReviewAccess" {
        if (-not $Scope) {
            throw "ReviewAccess requiere -Scope (grupo de recursos, suscripción o recurso)."
        }
        Get-AzRoleAssignment -Scope $Scope |
            Select-Object DisplayName, RoleDefinitionName, Scope, ObjectType |
            Sort-Object RoleDefinitionName, DisplayName |
            Format-Table -AutoSize
    }
}
