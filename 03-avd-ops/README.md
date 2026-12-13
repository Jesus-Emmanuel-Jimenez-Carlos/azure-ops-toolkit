# 03 — Azure Virtual Desktop: operación de pools y sesiones

Scripts para la administración de pools de Azure Virtual Desktop (AVD) y sesiones: hosts de sesión, drenado, reinicios y revisión de conexiones.

## Problema que resuelve

Cuando un host de sesión falla o hay que aplicar mantenimiento, el administrador necesita drenar el host (impedir nuevas sesiones), mover o cerrar las sesiones activas y reiniciarlo sin dejar usuarios colgados. Estos scripts ordenan esa secuencia y muestran el estado de cada host y cada sesión.

## Archivos

| Archivo | Descripción |
| ------- | ----------- |
| `manage-avd.ps1` | Operación de host pools y sesiones con el módulo Az.DesktopVirtualization. |
| `manage-avd.sh` | Lo mismo con Azure CLI. |

## Requisitos previos

- Rol Colaborador sobre el grupo de recursos del host pool, o el rol de Operador de virtualización de escritorio.
- PowerShell 7 con los módulos `Az` y `Az.DesktopVirtualization` (`manage-avd.ps1`), o Azure CLI (`manage-avd.sh`).
- Sesión iniciada: `Connect-AzAccount` o `az login`.

## Uso

```powershell
# Estado de los hosts de sesión de un pool
.\manage-avd.ps1 -Action ListHosts -ResourceGroupName "rg-avd" -HostPoolName "hp-operaciones"

# Drenar un host antes de mantenimiento (no acepta sesiones nuevas)
.\manage-avd.ps1 -Action DrainHost -ResourceGroupName "rg-avd" -HostPoolName "hp-operaciones" -SessionHostName "sh-avd-0.contoso.com"

# Volver a habilitar el host cuando termina el mantenimiento
.\manage-avd.ps1 -Action EnableHost -ResourceGroupName "rg-avd" -HostPoolName "hp-operaciones" -SessionHostName "sh-avd-0.contoso.com"

# Listar las sesiones activas de un host
.\manage-avd.ps1 -Action ListSessions -ResourceGroupName "rg-avd" -HostPoolName "hp-operaciones" -SessionHostName "sh-avd-0.contoso.com"
```

```bash
# Estado de los hosts de sesión de un pool
./manage-avd.sh list-hosts --resource-group rg-avd --host-pool hp-operaciones

# Drenar un host y cerrar una sesión activa
./manage-avd.sh drain-host --resource-group rg-avd --host-pool hp-operaciones --session-host sh-avd-0.contoso.com
./manage-avd.sh logoff-session --resource-group rg-avd --host-pool hp-operaciones --session-host sh-avd-0.contoso.com --session-id 3
```

## Salida esperada

- `ListHosts` / `list-hosts`: tabla con host, estado, sesiones activas y si acepta sesiones nuevas.
- `DrainHost`: confirmación de que el host quedó en modo drenado.
- `ListSessions`: usuario, estado de la sesión y hora de conexión de cada sesión activa.

## Seguridad y control de cambios

- Cerrar una sesión activa puede hacer perder trabajo no guardado del usuario: avisa antes y usa el drenado para que las sesiones terminen de forma natural siempre que sea posible.
- El reinicio del host se hace con `az vm restart` sobre la VM del host de sesión; coordínalo con los usuarios conectados.
