# 07 — FinOps y costos: presupuestos, discos sin usar y VMs sobredimensionadas

Scripts para gobernar el gasto de Azure: presupuestos mensuales con alertas
por correo, discos administrados sin ninguna VM asociada y máquinas virtuales
con CPU promedio baja, candidatas a redimensionar.

## Problema que resuelve

La factura de la nube crece en silencio. Un disco que quedó sin VM asociada
sigue cobrando cada mes, una VM dimensionada a ojo desperdicia capacidad y un
presupuesto sin alertas solo se conoce cuando llega la factura. Estos scripts
ponen los tres controles básicos: avisar antes de pasarse del presupuesto,
encontrar lo que cobra sin usarse y medir qué VMs están sobradas.

## Archivos

| Archivo | Descripción |
| ------- | ----------- |
| `cost-alerts.sh` | Presupuestos, discos sin usar y VMs sobredimensionadas con Azure CLI. |
| `cost-alerts.ps1` | Lo mismo con el módulo Az de PowerShell. |
| `discos-sin-usar.sh` | Un solo comando para listar los discos administrados sin ninguna VM asociada que siguen cobrando. |

## Requisitos previos

- Rol Colaborador sobre la suscripción o el grupo de recursos para crear
  presupuestos; Lector basta para listar discos y VMs.
- Azure CLI (`cost-alerts.sh`) o PowerShell 7 con los módulos `Az` y
  `Az.Billing` (`cost-alerts.ps1`).
- Sesión iniciada: `az login` o `Connect-AzAccount`.

El cmdlet `New-AzConsumptionBudget` forma parte de `Az.Billing` y su
disponibilidad depende del tipo de contrato de Azure. Si no está disponible
en tu suscripción, usa la versión de Azure CLI, que cubre las mismas
acciones.

## Uso

```bash
# Crear un presupuesto mensual de 50 USD con alertas al 80% del gasto real
# y al 100% del gasto pronosticado, para toda la suscripción
./cost-alerts.sh budget-create --budget-name presupuesto-mensual --amount 50 --email equipo-operaciones@contoso.com

# Lo mismo, solo para un grupo de recursos
./cost-alerts.sh budget-create --budget-name presupuesto-rg --amount 50 --email equipo-operaciones@contoso.com --resource-group rg-operaciones

# Ver el gasto actual de un presupuesto
./cost-alerts.sh budget-show --budget-name presupuesto-mensual

# Listar los presupuestos
./cost-alerts.sh budget-list

# Discos administrados sin ninguna VM asociada
./cost-alerts.sh unattached-disks

# VMs con CPU promedio menor al 10% en los últimos 7 días
./cost-alerts.sh oversized-vms --threshold 10 --days 7

# El mismo listado de discos sin usar, en un solo comando
./discos-sin-usar.sh
./discos-sin-usar.sh --resource-group rg-operaciones
./discos-sin-usar.sh --format json
```

```powershell
# Presupuesto mensual de 50 USD con alerta al 80% del gasto real
.\cost-alerts.ps1 -Action BudgetCreate -BudgetName presupuesto-mensual -Amount 50 -ContactEmail equipo-operaciones@contoso.com

# Gasto actual de un presupuesto
.\cost-alerts.ps1 -Action BudgetShow -BudgetName presupuesto-mensual

# Discos administrados sin ninguna VM asociada
.\cost-alerts.ps1 -Action UnattachedDisks

# VMs con CPU promedio menor al 10% en los últimos 7 días
.\cost-alerts.ps1 -Action OversizedVms -Threshold 10 -Days 7
```

## Salida esperada

- `budget-create`: el presupuesto creado con su monto, periodo y
  notificaciones (80% real, 100% pronosticado en la versión de Azure CLI).
- `budget-show`: nombre, monto, gasto actual y moneda del presupuesto.
- `unattached-disks`: tabla con nombre, grupo de recursos, tamaño, SKU y
  ubicación de cada disco sin VM asociada. Si la tabla sale vacía, no hay
  discos cobrando sin uso.
- `oversized-vms`: nombre, tamaño y CPU promedio de cada VM por debajo del
  umbral. Una VM con CPU baja no siempre se redimensiona: revisa si tiene
  picos por horario o si es un servicio en espera antes de cambiar su tamaño.

## Costos y control de cambios

- Un presupuesto solo avisa: no detiene el gasto ni apaga recursos. Si hace
  falta una acción automática al superar el umbral, se enlaza la alerta a un
  grupo de acción con un runbook.
- Los datos de costo llegan con horas de retraso: la alerta es un aviso
  temprano, no un corte en tiempo real.
- La fecha de inicio de un presupuesto mensual cae el día 1 del mes. Por
  defecto el script usa el día 1 del mes en curso y un fin a 12 meses.
- Estos scripts no borran nada: solo crean presupuestos y listan recursos.
  Borrar un disco sin usar elimina sus datos: confirma el nombre del disco
  y que no tenga copias que necesites antes de borrarlo.
```

