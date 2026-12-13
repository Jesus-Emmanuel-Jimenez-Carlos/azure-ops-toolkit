# 02 — Azure VMs: altas, bajas, modificaciones e incidencias

Scripts para el ciclo de vida de máquinas virtuales en Azure y para la solución de incidencias comunes: estado, reinicio, redimensionado y diagnóstico de arranque.

## Problema que resuelve

Atender una VM que no responde, cambiar su tamaño o crear y retirar máquinas de forma manual consume tiempo y se presta a omisiones. Estos scripts concentran las operaciones habituales de un administrador de máquinas virtuales en comandos claros y repetibles.

## Archivos

| Archivo | Descripción |
| ------- | ----------- |
| `manage-vms.sh` | Ciclo de vida y operaciones con Azure CLI. |
| `troubleshoot-vm.ps1` | Diagnóstico de incidencias con el módulo Az de PowerShell. |

## Requisitos previos

- Rol Colaborador (o Operador de máquinas virtuales) sobre el grupo de recursos.
- Azure CLI (`manage-vms.sh`) o PowerShell 7 con el módulo `Az` (`troubleshoot-vm.ps1`).
- Sesión iniciada: `az login` o `Connect-AzAccount`.

## Uso

```bash
# Estado de todas las VMs de un grupo de recursos
./manage-vms.sh status --resource-group rg-operaciones

# Reiniciar una VM que no responde
./manage-vms.sh restart --resource-group rg-operaciones --vm vm-web-01

# Cambiar el tamaño de una VM (la VM se detiene y se vuelve a iniciar)
./manage-vms.sh resize --resource-group rg-operaciones --vm vm-web-01 --size Standard_D2s_v5

# Crear una VM nueva
./manage-vms.sh create --resource-group rg-operaciones --vm vm-app-02 --image Ubuntu2204 --size Standard_B2s

# Eliminar una VM y sus discos
./manage-vms.sh delete --resource-group rg-operaciones --vm vm-temporal-01
```

```powershell
# Diagnóstico completo de una VM: estado de energía, estado del agente y registro de arranque
.\troubleshoot-vm.ps1 -ResourceGroupName "rg-operaciones" -VmName "vm-web-01"
```

## Salida esperada

- `status`: tabla con nombre, estado de energía y tamaño de cada VM.
- `restart` / `resize`: confirmación de la operación y estado final de la VM.
- `troubleshoot-vm.ps1`: estado de energía, estado de aprovisionamiento, estado del agente invitado y las últimas líneas del registro de arranque (boot diagnostics).

## Seguridad y control de cambios

- El redimensionado y el reinicio interrumpen el servicio de la VM: prográmalos en ventana de mantenimiento y avisa a los usuarios afectados.
- La eliminación con `--delete` borra también los discos de datos asociados: confirma el nombre de la VM antes de continuar.
