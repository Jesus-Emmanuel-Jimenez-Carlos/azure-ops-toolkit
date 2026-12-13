# 06 — Gestión de parches: Azure Update Manager y cumplimiento

Scripts para la gestión de parches: evaluación y actualización de máquinas con Azure Update Manager, ventanas de mantenimiento y reporte de cumplimiento.

## Problema que resuelve

Mantener las máquinas al día con los parches de seguridad es una tarea continua: hay que saber qué parches faltan, aplicarlos en ventana de mantenimiento y demostrar el cumplimiento. Estos scripts evalúan las máquinas, instalan los parches pendientes y generan el reporte de cumplimiento.

## Archivos

| Archivo | Descripción |
| ------- | ----------- |
| `patch-management.sh` | Evaluación, instalación y ventanas de mantenimiento con Azure CLI. |
| `patch-report.ps1` | Reporte de cumplimiento de parches con Azure CLI desde PowerShell. |

## Requisitos previos

- Rol Colaborador sobre el grupo de recursos de las máquinas.
- Azure CLI en ambos scripts; `patch-report.ps1` además requiere PowerShell 7.
- Sesión iniciada: `az login` o `Connect-AzAccount`.
- Las máquinas deben tener el agente invitado de Azure instalado y conectividad con Azure Update Manager.

## Uso

```bash
# Evaluar qué parches faltan en una VM (sin instalar nada)
./patch-management.sh assess --resource-group rg-operaciones --vm vm-web-01

# Instalar los parches de seguridad pendientes en una VM
./patch-management.sh install --resource-group rg-operaciones --vm vm-web-01

# Crear una ventana de mantenimiento semanal (domingos 02:00–04:00) y asignarla a una VM
./patch-management.sh maintenance-window --resource-group rg-operaciones --vm vm-web-01 --name ventana-domingo

# Reporte de cumplimiento de todas las VMs del grupo de recursos
./patch-management.sh compliance --resource-group rg-operaciones
```

```powershell
# Reporte de cumplimiento: parches pendientes por VM y su criticidad
.\patch-report.ps1 -ResourceGroupName "rg-operaciones"
```

## Salida esperada

- `assess`: número de parches pendientes por clasificación (críticos, de seguridad, otros).
- `install`: resultado de la instalación y si la VM requiere reinicio.
- `compliance`: tabla con VM, parches pendientes y fecha de la última evaluación; sirve como evidencia del estado de parcheo.

## Seguridad y control de cambios

- La instalación de parches puede requerir reinicio: ejecútala solo dentro de la ventana de mantenimiento acordada y avisa a los usuarios afectados.
- Evalúa primero (`assess`) y revisa la lista de parches antes de instalar en producción.
