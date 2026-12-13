<#
.SYNOPSIS
    Consulta de métricas y alertas con Azure Monitor.

.DESCRIPTION
    Muestra el porcentaje de CPU de una máquina virtual en un periodo dado,
    lista las reglas de alerta de métrica y los grupos de acción de un
    grupo de recursos. Usa el módulo Az de PowerShell.

.PARAMETER Action
    Acción a ejecutar: Metrics, ListAlertRules, ListActionGroups.

.PARAMETER ResourceGroupName
    Grupo de recursos del recurso a consultar.

.PARAMETER VmName
    Nombre de la máquina virtual (solo para Metrics).

.PARAMETER Hours
    Horas hacia atrás para la consulta de métricas. Por defecto: 6.

.EXAMPLE
    .\monitor-alerts.ps1 -Action Metrics -ResourceGroupName "rg-operaciones" -VmName "vm-web-01"
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("Metrics", "ListAlertRules", "ListActionGroups")]
    [string]$Action,

    [Parameter(Mandatory = $true)]
    [string]$ResourceGroupName,

    [string]$VmName,
    [int]$Hours = 6
)

$ErrorActionPreference = "Stop"

switch ($Action) {
    "Metrics" {
        if (-not $VmName) {
            throw "Metrics requiere -VmName."
        }
        $vm = Get-AzVM -ResourceGroupName $ResourceGroupName -Name $VmName
        $endTime = (Get-Date).ToUniversalTime()
        $startTime = $endTime.AddHours(-$Hours)
        $metric = Get-AzMetric -ResourceId $vm.Id -MetricName "Percentage CPU" `
            -TimeGrain 01:00:00 -StartTime $startTime -EndTime $endTime -AggregationType Average
        $metric.Data | Select-Object TimeStamp, Average |
            Format-Table -AutoSize
    }

    "ListAlertRules" {
        Get-AzMetricAlertRuleV2 -ResourceGroupName $ResourceGroupName |
            Select-Object Name, Severity, Enabled, TargetResourceId |
            Format-Table -AutoSize
    }

    "ListActionGroups" {
        Get-AzActionGroup -ResourceGroupName $ResourceGroupName |
            Select-Object Name, ShortName, Enabled |
            Format-Table -AutoSize
    }
}
