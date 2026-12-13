# 04 — Azure Monitor: alertas, métricas y grupos de acción

Scripts para configurar y consultar alertas con Azure Monitor: reglas de alerta de CPU, grupos de acción, consulta de métricas y revisión de alertas activas.

## Problema que resuelve

Sin alertas, una VM con la CPU al 100% o un servicio caído solo se detecta cuando un usuario se queja. Estos scripts crean las reglas de alerta y los grupos de acción que avisan al equipo, y permiten consultar las alertas activas y las métricas para decidir qué hacer.

## Archivos

| Archivo | Descripción |
| ------- | ----------- |
| `monitor-alerts.sh` | Creación y consulta de alertas con Azure CLI. |
| `monitor-alerts.ps1` | Consulta de métricas y alertas con el módulo Az de PowerShell. |

## Requisitos previos

- Rol Colaborador sobre el grupo de recursos donde se crean las reglas de alerta.
- Azure CLI (`monitor-alerts.sh`) o PowerShell 7 con el módulo `Az` (`monitor-alerts.ps1`).
- Sesión iniciada: `az login` o `Connect-AzAccount`.
- Al menos una VM o recurso a monitorear, y una dirección de correo del equipo que recibirá los avisos.

## Uso

```bash
# Crear el grupo de acción (a quién se avisa) y la regla de alerta de CPU > 80% durante 5 minutos
./monitor-alerts.sh setup --resource-group rg-operaciones --vm vm-web-01 --email equipo-operaciones@contoso.com

# Ver las reglas de alerta del grupo de recursos
./monitor-alerts.sh list-rules --resource-group rg-operaciones

# Ver las alertas activas
./monitor-alerts.sh list-active --resource-group rg-operaciones

# Consultar el promedio de CPU de una VM en las últimas 6 horas
./monitor-alerts.sh metrics --resource-group rg-operaciones --vm vm-web-01
```

```powershell
# Métricas de CPU de una VM en las últimas 6 horas
.\monitor-alerts.ps1 -Action Metrics -ResourceGroupName "rg-operaciones" -VmName "vm-web-01"

# Alertas de métrica configuradas en el grupo de recursos
.\monitor-alerts.ps1 -Action ListAlertRules -ResourceGroupName "rg-operaciones"
```

## Salida esperada

- `setup`: grupo de acción creado y regla de alerta creada, con su umbral y ventana de evaluación.
- `list-active`: lista de alertas en estado activo o resuelto recientemente, con severidad y hora.
- `metrics`: serie temporal con el porcentaje de CPU promedio por intervalo.

## Seguridad y control de cambios

- Los grupos de acción envían avisos a las direcciones configuradas: verifica que solo estén los destinatarios correctos.
- Un umbral demasiado bajo genera ruido; ajústalo a la línea base real de cada recurso antes de poner la regla en producción.
