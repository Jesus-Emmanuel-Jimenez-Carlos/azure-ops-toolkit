<#
.SYNOPSIS
    Verificación de respaldos de una máquina virtual con Azure Backup.

.DESCRIPTION
    Muestra el estado del elemento protegido, la fecha del último punto de
    recuperación y el resultado de los últimos trabajos de respaldo de una VM.
    Usa los módulos Az.RecoveryServices y Az.Storage.

.PARAMETER ResourceGroupName
    Grupo de recursos del almacén de Recovery Services.

.PARAMETER VaultName
    Nombre del almacén de Recovery Services.

.PARAMETER VmName
    Nombre de la máquina virtual protegida.

.EXAMPLE
    .\verify-backups.ps1 -ResourceGroupName "rg-operaciones" -VaultName "rsv-operaciones" -VmName "vm-web-01"
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroupName,

    [Parameter(Mandatory = $true)]
    [string]$VaultName,

    [Parameter(Mandatory = $true)]
    [string]$VmName
)

$ErrorActionPreference = "Stop"

$vault = Get-AzRecoveryServicesVault -ResourceGroupName $ResourceGroupName -Name $VaultName
Set-AzRecoveryServicesVaultContext -Vault $vault

$item = Get-AzRecoveryServicesBackupItem -BackupManagementType AzureVM -WorkloadType AzureVM |
    Where-Object { $_.Name -like "*$VmName" }

if (-not $item) {
    throw "La VM $VmName no tiene ningún elemento protegido en el almacén $VaultName."
}

Write-Output "VM: $VmName"
Write-Output "Estado de protección: $($item.ProtectionState)"
Write-Output "Último punto de recuperación: $($item.LastRecoveryPoint)"
Write-Output "Directiva: $($item.ProtectionPolicyName)"
Write-Output ""

$recoveryPoints = Get-AzRecoveryServicesBackupRecoveryPoint -Item $item |
    Sort-Object RecoveryPointTime -Descending |
    Select-Object -First 5 RecoveryPointTime, RecoveryPointType

Write-Output "Últimos puntos de recuperación:"
$recoveryPoints | Format-Table -AutoSize

$jobs = Get-AzRecoveryServicesBackupJob -From (Get-Date).AddDays(-7) -Status Completed |
    Where-Object { $_.WorkloadName -eq $VmName } |
    Sort-Object StartTime -Descending |
    Select-Object -First 5 Operation, Status, StartTime, EndTime

Write-Output "Últimos trabajos de respaldo completados (7 días):"
if ($jobs) {
    $jobs | Format-Table -AutoSize
}
else {
    Write-Output "Sin trabajos completados en los últimos 7 días."
}

$failedJobs = Get-AzRecoveryServicesBackupJob -From (Get-Date).AddDays(-7) -Status Failed |
    Where-Object { $_.WorkloadName -eq $VmName }

if ($failedJobs) {
    Write-Warning "Hay trabajos de respaldo fallidos en los últimos 7 días:"
    $failedJobs | Select-Object Operation, Status, StartTime, ErrorDetails | Format-Table -AutoSize
}
else {
    Write-Output "Sin trabajos fallidos en los últimos 7 días."
}
