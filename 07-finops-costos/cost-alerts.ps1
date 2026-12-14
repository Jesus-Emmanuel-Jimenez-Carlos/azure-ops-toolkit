<#
.SYNOPSIS
    FinOps y costos en Azure: presupuestos con alertas, discos sin usar y
    máquinas virtuales sobredimensionadas.

.DESCRIPTION
    Crea presupuestos mensuales con alerta al 80% del gasto real, muestra el
    gasto actual de un presupuesto, lista los presupuestos, lista los discos
    administrados sin ninguna VM asociada y lista las VMs con CPU promedio
    baja en los últimos días, candidatas a redimensionar.

    Los presupuestos solo avisan: no detienen el gasto. Los datos de costo
    llegan con horas de retraso. Este script no borra nada.

    El cmdlet New-AzConsumptionBudget forma parte del módulo Az.Billing y su
    disponibilidad depende del tipo de contrato de Azure. Si no está
    disponible en tu suscripción, usa la versión de Azure CLI
    (cost-alerts.sh), que cubre las mismas acciones.

.PARAMETER Action
    Acción a ejecutar: BudgetCreate, BudgetShow, BudgetList,
    UnattachedDisks, OversizedVms.

.PARAMETER BudgetName
    Nombre del presupuesto.

.PARAMETER Amount
    Monto mensual del presupuesto, en la moneda de la suscripción.

.PARAMETER ContactEmail
    Correo que recibe la alerta del presupuesto.

.PARAMETER ResourceGroupName
    Grupo de recursos del presupuesto. Si no se indica, el presupuesto es
    de toda la suscripción.

.PARAMETER Threshold
    Porcentaje de CPU promedio por debajo del cual una VM se marca como
    candidata a redimensionar. Por defecto: 10.

.PARAMETER Days
    Días hacia atrás para el promedio de CPU. Por defecto: 7.

.EXAMPLE
    .\cost-alerts.ps1 -Action BudgetCreate -BudgetName presupuesto-mensual -Amount 50 -ContactEmail equipo-operaciones@contoso.com

.EXAMPLE
    .\cost-alerts.ps1 -Action UnattachedDisks

.EXAMPLE
    .\cost-alerts.ps1 -Action OversizedVms -Threshold 10 -Days 7
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("BudgetCreate", "BudgetShow", "BudgetList", "UnattachedDisks", "OversizedVms")]
    [string]$Action,

    [string]$BudgetName,

    [decimal]$Amount,

    [string[]]$ContactEmail,

    [string]$ResourceGroupName,

    [decimal]$Threshold = 10,

    [int]$Days = 7
)

$ErrorActionPreference = "Stop"

function Get-BudgetParams {
    $params = @{
        Name       = $BudgetName
        Amount     = $Amount
        Category   = "Cost"
        TimeGrain  = "Monthly"
        StartDate  = (Get-Date -Day 1).ToString("yyyy-MM-dd")
        EndDate    = (Get-Date -Day 1).AddMonths(12).ToString("yyyy-MM-dd")
    }
    if ($ResourceGroupName) {
        $params["ResourceGroupName"] = $ResourceGroupName
    }
    return $params
}

switch ($Action) {
    "BudgetCreate" {
        if (-not $BudgetName -or -not $Amount -or -not $ContactEmail) {
            throw "BudgetCreate requiere -BudgetName, -Amount y -ContactEmail."
        }
        $params = Get-BudgetParams
        # Una notificación por llamada: 80% del gasto real. Para más
        # umbrales, repite el comando con otro NotificationKey y
        # NotificationThreshold.
        New-AzConsumptionBudget @params `
            -ContactEmail $ContactEmail `
            -NotificationKey "Actual80" `
            -NotificationThreshold 80 `
            -NotificationEnabled
    }

    "BudgetShow" {
        if (-not $BudgetName) {
            throw "BudgetShow requiere -BudgetName."
        }
        $params = @{ Name = $BudgetName }
        if ($ResourceGroupName) {
            $params["ResourceGroupName"] = $ResourceGroupName
        }
        Get-AzConsumptionBudget @params |
            Select-Object Name, Amount, TimeGrain,
                @{ Name = "GastoActual"; Expression = { $_.CurrentSpend.Amount } },
                @{ Name = "Moneda"; Expression = { $_.CurrentSpend.Unit } } |
            Format-Table -AutoSize
    }

    "BudgetList" {
        Get-AzConsumptionBudget |
            Select-Object Name, Amount, TimeGrain |
            Format-Table -AutoSize
    }

    "UnattachedDisks" {
        Write-Host "Discos administrados sin ninguna VM asociada (siguen cobrando):"
        Get-AzDisk | Where-Object { $null -eq $_.ManagedBy } |
            Select-Object Name, ResourceGroupName, DiskSizeGB,
                @{ Name = "SKU"; Expression = { $_.Sku.Name } },
                Location |
            Format-Table -AutoSize
    }

    "OversizedVms" {
        $start = (Get-Date).AddDays(-$Days)
        $end = Get-Date
        Write-Host "VMs con CPU promedio menor al $Threshold% en los últimos $Days días (candidatas a redimensionar):"
        foreach ($vm in Get-AzVM) {
            $metric = Get-AzMetric -ResourceId $vm.Id -MetricName "Percentage CPU" `
                -TimeGrain 01:00:00 -StartTime $start -EndTime $end `
                -AggregationType Average -WarningAction SilentlyContinue
            $values = $metric.Data | Where-Object { $null -ne $_.Average } | Select-Object -ExpandProperty Average
            if ($values.Count -eq 0) {
                Write-Host ("{0,-20} {1,-18} sin datos de CPU" -f $vm.Name, $vm.HardwareProfile.VmSize)
                continue
            }
            $avg = [math]::Round(($values | Measure-Object -Average).Average, 1)
            if ($avg -lt $Threshold) {
                Write-Host ("{0,-20} {1,-18} {2}%" -f $vm.Name, $vm.HardwareProfile.VmSize, $avg)
            }
        }
    }
}
