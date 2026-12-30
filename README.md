# Azure Ops Toolkit

Toolkit de automatización para la operación diaria de Azure: gestión de identidades y accesos, máquinas virtuales, Azure Virtual Desktop, monitoreo, respaldos y gestión de parches.

## Autor

**Jesús Emmanuel Jiménez Carlos** — Ingeniero en Sistemas, con más de 9 años de experiencia en infraestructura y redes.

- Administrador de Active Directory en Soluciones Tecnológicas (2023–2024).
- Operación de centros de datos en SERTEC y CompuCad.
- Certificaciones Microsoft: **AZ-900, AI-900, DP-900, MS-900, SC-900**.
- **AZ-104 en preparación**.

## Módulos

| Módulo | Qué resuelve |
| ------ | ------------ |
| [01-entra-id-access](01-entra-id-access) | Gestión de usuarios, grupos y accesos en Entra ID: altas, bajas, asignación de roles y revisión de accesos. |
| [02-azure-vms](02-azure-vms) | Altas, bajas y modificaciones de máquinas virtuales, y solución de incidencias comunes (estado, reinicio, redimensionado, diagnóstico de arranque). |
| [03-avd-ops](03-avd-ops) | Administración de pools de Azure Virtual Desktop y sesiones: hosts de sesión, drenado, reinicios y conexiones activas. |
| [04-azure-monitor](04-azure-monitor) | Alertas con Azure Monitor: reglas de alerta de CPU, grupos de acción, consulta de métricas y alertas activas. |
| [05-storage-backups](05-storage-backups) | Storage Accounts y verificación de respaldos: cuentas, contenedores, blobs y puntos de recuperación con Azure Backup. |
| [06-patch-management](06-patch-management) | Gestión de parches: evaluación y actualización de máquinas con Azure Update Manager, ventanas de mantenimiento y reporte de cumplimiento. |
| [07-finops-costos](07-finops-costos) | FinOps y costos: alertas de presupuesto, discos sin usar que siguen cobrando y máquinas virtuales sobredimensionadas. |
| [08-entra-id-auditoria](08-entra-id-auditoria) | Auditoría de accesos en Entra ID: usuarios inactivos, registro de MFA, acceso condicional y revisión de roles. |
| [09-red-virtual](09-red-virtual) | Red virtual segura: VNet segmentada, subredes, NSG, VPN de punto a sitio y Bastion, con diagrama. |
| [10-iac](10-iac) | Infraestructura como código: la red segura del módulo 09 declarada en Bicep y en Terraform, desplegada y destruida con un comando. |

## Comparativas multi-nube

El mismo concepto, aplicado en Azure, AWS y Google Cloud.

| Comparativa | Qué resuelve |
| ----------- | ------------ |
| [comparativas/identidad](comparativas/identidad) | Identidad en tres nubes: Entra ID, AWS IAM Identity Center y GCP Cloud Identity — el mismo modelo de accesos con otros nombres. |
| [comparativas/respaldos](comparativas/respaldos) | Respaldos en tres nubes: Azure Backup, AWS Backup y GCP Backup and DR — el mismo modelo de respaldo y recuperación, con la prueba de restauración documentada. |
| [comparativas/monitoreo](comparativas/monitoreo) | Monitoreo en tres nubes: Azure Monitor, Amazon CloudWatch y Google Cloud Monitoring — el mismo modelo de métricas, alertas y registros, con la misma alerta de CPU en las tres. |
| [comparativas/costos-redes](comparativas/costos-redes) | Costos y redes en tres nubes: Cost Management, Cost Explorer y Billing para el gasto, y VNet, VPC y VPC para la red — la tabla comparativa maestra. |

## Cierre de la serie

[comparativas/cierre.md](comparativas/cierre.md) — qué se operó en tres nubes
del 14 al 29 de diciembre de 2026 (10 módulos de Azure y 4 comparativas
multi-nube), las cifras que se repiten en toda la serie y qué sigue: AZ-104,
ITIL Foundation, AZ-305 y SC-300. Release v2.0 del toolkit.

## Requisitos

- Una suscripción de Azure. Se recomienda usar una suscripción no productiva para validar los scripts antes de ejecutarlos en producción.
- [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) (versión 2.50 o superior) para los scripts `.sh`.
- PowerShell 7 y el módulo [Az](https://learn.microsoft.com/powershell/azure/install-azure-powershell) para los scripts `.ps1`.
- Permisos suficientes sobre la suscripción o el grupo de recursos (por ejemplo, Colaborador, o roles específicos como Administrador de usuarios en Entra ID y Operador de máquinas virtuales).

## Uso

1. Clona el repositorio:

   ```bash
   git clone https://github.com/Jesus-Emmanuel-Jimenez-Carlos/azure-ops-toolkit.git
   cd azure-ops-toolkit
   ```

2. Inicia sesión en Azure:

   ```bash
   az login
   az account set --subscription "<id-de-suscripcion>"
   ```

   o en PowerShell:

   ```powershell
   Connect-AzAccount
   Set-AzContext -Subscription "<id-de-suscripcion>"
   ```

3. Entra al módulo que necesites, edita las variables de la parte superior del script (suscripción, grupo de recursos, nombres) y ejecútalo. Cada módulo tiene su propio README con el problema que resuelve, los pasos y la salida esperada.

## Seguridad y control de cambios

- No hay credenciales, secretos ni datos reales en el repositorio. Las contraseñas temporales se solicitan de forma interactiva y nunca se escriben en los scripts.
- Los scripts usan la sesión de `az login` o `Connect-AzAccount`; no guardan tokens ni claves.
- Valida cada script en un entorno no productivo antes de ejecutarlo en producción, y revísalo con el proceso de control de cambios que aplique en tu organización.
- Aplica el principio de mínimo privilegio: usa cuentas con solo los permisos necesarios para cada tarea.
- Los recursos que crean estos scripts generan costo en Azure. Revisa y elimina los recursos que ya no necesites con `az group delete --name <grupo-de-recursos>`.

## Licencia

MIT — úsalo y adáptalo libremente, citando al autor.
