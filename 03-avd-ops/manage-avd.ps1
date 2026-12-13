<#
.SYNOPSIS
    Operación de pools de Azure Virtual Desktop (AVD) y sesiones.

.DESCRIPTION
    Lista hosts de sesión, drena y rehabilita hosts para mantenimiento,
    lista sesiones activas, envía mensajes a los usuarios y reinicia la VM
    del host de sesión. Usa el módulo Az.DesktopVirtualization.

.PARAMETER Action
    Acción a ejecutar: ListHosts, ListSessions, DrainHost, EnableHost,
    LogoffSession, SendMessage, RestartHost.

.PARAMETER ResourceGroupName
    Grupo de recursos del host pool.

.PARAMETER HostPoolName
    Nombre del host pool.

.PARAMETER SessionHostName
    Nombre del host de sesión, por ejemplo: sh-avd-0.contoso.com

.PARAMETER SessionId
    Identificador numérico de la sesión de usuario.

.PARAMETER VmName
    Nombre de la máquina virtual del host de sesión (solo para RestartHost).

.PARAMETER Message
    Mensaje para enviar a una sesión (solo para SendMessage).

.EXAMPLE
    .\manage-avd.ps1 -Action ListHosts -ResourceGroupName "rg-avd" -HostPoolName "hp-operaciones"
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("ListHosts", "ListSessions", "DrainHost", "EnableHost", "LogoffSession", "SendMessage", "RestartHost")]
    [string]$Action,

    [Parameter(Mandatory = $true)]
    [string]$ResourceGroupName,

    [Parameter(Mandatory = $true)]
    [string]$HostPoolName,

    [string]$SessionHostName,
    [int]$SessionId,
    [string]$VmName,
    [string]$Message
)

$ErrorActionPreference = "Stop"

switch ($Action) {
    "ListHosts" {
        Get-AzWvdSessionHost -ResourceGroupName $ResourceGroupName -HostPoolName $HostPoolName |
            Select-Object Name, Status, AllowNewSession, Sessions, LastHeartBeat |
            Format-Table -AutoSize
    }

    "ListSessions" {
        if (-not $SessionHostName) {
            throw "ListSessions requiere -SessionHostName."
        }
        Get-AzWvdUserSession -ResourceGroupName $ResourceGroupName -HostPoolName $HostPoolName -SessionHostName $SessionHostName |
            Select-Object Name, UserPrincipalName, State, CreateTime |
            Format-Table -AutoSize
    }

    "DrainHost" {
        if (-not $SessionHostName) {
            throw "DrainHost requiere -SessionHostName."
        }
        Update-AzWvdSessionHost -ResourceGroupName $ResourceGroupName -HostPoolName $HostPoolName `
            -Name $SessionHostName -AllowNewSession:$false
        Write-Output "Host drenado: $SessionHostName ya no acepta sesiones nuevas."
    }

    "EnableHost" {
        if (-not $SessionHostName) {
            throw "EnableHost requiere -SessionHostName."
        }
        Update-AzWvdSessionHost -ResourceGroupName $ResourceGroupName -HostPoolName $HostPoolName `
            -Name $SessionHostName -AllowNewSession:$true
        Write-Output "Host habilitado: $SessionHostName vuelve a aceptar sesiones nuevas."
    }

    "LogoffSession" {
        if (-not $SessionHostName -or -not $SessionId) {
            throw "LogoffSession requiere -SessionHostName y -SessionId."
        }
        $confirmation = Read-Host "Se cerrará la sesión $SessionId en $SessionHostName. Escribe SI para confirmar"
        if ($confirmation -ne "SI") {
            Write-Output "Operación cancelada."
            return
        }
        Remove-AzWvdUserSession -ResourceGroupName $ResourceGroupName -HostPoolName $HostPoolName `
            -SessionHostName $SessionHostName -Id $SessionId
        Write-Output "Sesión $SessionId cerrada en $SessionHostName."
    }

    "SendMessage" {
        if (-not $SessionHostName -or -not $SessionId -or -not $Message) {
            throw "SendMessage requiere -SessionHostName, -SessionId y -Message."
        }
        Send-AzWvdUserSessionMessage -ResourceGroupName $ResourceGroupName -HostPoolName $HostPoolName `
            -SessionHostName $SessionHostName -Id $SessionId -MessageBody $Message
        Write-Output "Mensaje enviado a la sesión $SessionId."
    }

    "RestartHost" {
        if (-not $VmName) {
            throw "RestartHost requiere -VmName (la máquina virtual del host de sesión)."
        }
        Restart-AzVM -ResourceGroupName $ResourceGroupName -Name $VmName
        Write-Output "Reinicio iniciado en la VM del host de sesión: $VmName"
    }
}
