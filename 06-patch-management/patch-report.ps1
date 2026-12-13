<#
.SYNOPSIS
    Reporte de cumplimiento de parches de las máquinas virtuales de un grupo de recursos.

.DESCRIPTION
    Evalúa cada VM del grupo de recursos con Azure Update Manager y genera
    una tabla con los parches pendientes por clasificación y la fecha de la
    última evaluación. Sirve como evidencia del estado de parcheo.

.PARAMETER ResourceGroupName
    Grupo de recursos de las máquinas virtuales a evaluar.

.EXAMPLE
    .\patch-report.ps1 -ResourceGroupName "rg-operaciones"
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroupName
)

$ErrorActionPreference = "Stop"

$vmNames = az vm list -g $ResourceGroupName --query "[].name" -o tsv
if (-not $vmNames) {
    Write-Output "No hay máquinas virtuales en el grupo de recursos $ResourceGroupName."
    return
}

$report = foreach ($vmName in $vmNames) {
    Write-Verbose "Evaluando $vmName..."
    $assessment = az vm assess-patches -g $ResourceGroupName -n $vmName -o json | ConvertFrom-Json
    $result = $assessment.assessmentResult
    $patches = $result.availablePatches

    [PSCustomObject]@{
        VM                 = $vmName
        CriticosSeguridad  = $result.criticalAndSecurityPatchCount
        Otros              = $result.otherPatchCount
        TotalPendientes    = ($result.criticalAndSecurityPatchCount + $result.otherPatchCount)
        ReinicioPendiente  = $result.rebootPending
        UltimaEvaluacion   = $result.startDateTime
        ParchesCriticos    = ($patches | Where-Object { $_.classifications -contains "Critical" } |
            Select-Object -ExpandProperty kbId -Unique) -join ", "
    }
}

$report | Sort-Object TotalPendientes -Descending | Format-Table -AutoSize

$nonCompliant = $report | Where-Object { $_.TotalPendientes -gt 0 }
if ($nonCompliant) {
    Write-Output ""
    Write-Output "VMs con parches pendientes: $($nonCompliant.Count) de $($report.Count)."
}
else {
    Write-Output ""
    Write-Output "Todas las VMs del grupo están al día con los parches."
}
