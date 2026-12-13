<#
.SYNOPSIS
    Diagnóstico de incidencias comunes en una máquina virtual de Azure.

.DESCRIPTION
    Revisa el estado de energía, el estado de aprovisionamiento, el estado
    del agente invitado y descarga el registro de arranque (boot diagnostics)
    para identificar por qué una VM no responde o no arranca.

.PARAMETER ResourceGroupName
    Grupo de recursos de la máquina virtual.

.PARAMETER VmName
    Nombre de la máquina virtual.

.PARAMETER DiagnosticsPath
    Carpeta donde se guarda el registro de arranque descargado.
    Por defecto, una carpeta temporal.

.EXAMPLE
    .\troubleshoot-vm.ps1 -ResourceGroupName "rg-operaciones" -VmName "vm-web-01"
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroupName,

    [Parameter(Mandatory = $true)]
    [string]$VmName,

    [string]$DiagnosticsPath = (Join-Path $env:TEMP "vm-diagnostics")
)

$ErrorActionPreference = "Stop"

$vm = Get-AzVM -ResourceGroupName $ResourceGroupName -Name $VmName -Status

$powerState = ($vm.Statuses | Where-Object { $_.Code -like "PowerState/*" }).DisplayStatus
$provisioningState = ($vm.Statuses | Where-Object { $_.Code -like "ProvisioningState/*" }).DisplayStatus

Write-Output "VM: $VmName"
Write-Output "Estado de energía: $powerState"
Write-Output "Estado de aprovisionamiento: $provisioningState"
Write-Output "Ubicación: $($vm.Location) | Tamaño: $($vm.HardwareProfile.VmSize)"

$agentStatus = $vm.VmAgent.Statuses | Select-Object -First 1
if ($agentStatus) {
    Write-Output "Agente invitado: $($agentStatus.DisplayStatus)"
}
else {
    Write-Output "Agente invitado: sin información (la VM puede estar apagada o sin agente)."
}

$extensionStatuses = $vm.Extensions | ForEach-Object {
    [PSCustomObject]@{
        Extension = $_.Name
        Estado    = ($_.Statuses | Select-Object -First 1).DisplayStatus
    }
}
if ($extensionStatuses) {
    Write-Output ""
    Write-Output "Extensiones:"
    $extensionStatuses | Format-Table -AutoSize
}

if (-not (Test-Path $DiagnosticsPath)) {
    New-Item -ItemType Directory -Path $DiagnosticsPath | Out-Null
}
$vmFolder = Join-Path $DiagnosticsPath $VmName
if (-not (Test-Path $vmFolder)) {
    New-Item -ItemType Directory -Path $vmFolder | Out-Null
}

Write-Output ""
Write-Output "Descargando registro de arranque en: $vmFolder"
if ($vm.StorageProfile.OsDisk.OsType -eq "Windows") {
    Get-AzVMBootDiagnosticsData -ResourceGroupName $ResourceGroupName -Name $VmName -Windows -LocalPath $vmFolder
}
else {
    Get-AzVMBootDiagnosticsData -ResourceGroupName $ResourceGroupName -Name $VmName -Linux -LocalPath $vmFolder
}
Write-Output "Revisa el registro serial (serialconsole.log) en $vmFolder para ver dónde se detuvo el arranque."
