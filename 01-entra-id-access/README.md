# 01 — Entra ID: gestión de usuarios, grupos y accesos

Scripts de automatización para la gestión de usuarios, grupos y accesos en Microsoft Entra ID: altas, bajas, asignación de roles y revisión de accesos.

## Problema que resuelve

El alta y la baja de usuarios, la asignación a grupos y la revisión de quién tiene qué acceso son tareas repetitivas y propensas a errores cuando se hacen a mano en el portal. Estos scripts las ejecutan de forma uniforme y dejan registro de cada cambio en la salida.

## Archivos

| Archivo | Descripción |
| ------- | ----------- |
| `manage-entra-id.ps1` | Altas, bajas, grupos y roles con el módulo Az de PowerShell. |
| `manage-entra-id.sh` | Lo mismo con Azure CLI. |

## Requisitos previos

- Permisos de administrador de usuarios o administrador global en el tenant (o los roles de Entra ID equivalentes).
- PowerShell 7 con el módulo `Az` (`manage-entra-id.ps1`), o Azure CLI (`manage-entra-id.sh`).
- Sesión iniciada: `Connect-AzAccount` o `az login`.

## Uso

Edita las variables de la parte superior del script: dominio del tenant, nombre del usuario, grupo y rol.

```powershell
# PowerShell — alta de un usuario, asignación a un grupo y a un rol
.\manage-entra-id.ps1 -Action NewUser -UserPrincipalName "ana.ruiz@contoso.com" -DisplayName "Ana Ruiz"
```

```bash
# Azure CLI — lista los usuarios y revisa las asignaciones de roles de un grupo de recursos
./manage-entra-id.sh list-users
./manage-entra-id.sh review-access --resource-group rg-operaciones
```

Acciones disponibles en ambos scripts: `new-user`, `remove-user`, `new-group`, `add-group-member`, `assign-role`, `remove-role-assignment`, `list-users`, `list-groups`, `review-access`.

## Salida esperada

- Alta de usuario: muestra el identificador del objeto creado y el nombre principal de usuario.
- Asignación de rol: muestra la asignación creada con su alcance.
- Revisión de accesos: tabla con usuario, rol y alcance, para detectar accesos que ya no corresponden.

## Seguridad y control de cambios

- Las contraseñas temporales se piden de forma interactiva (`Read-Host -AsSecureString`) y **nunca** se escriben en el script ni en el repositorio.
- La baja de un usuario es reversible solo dentro del periodo de retención de Entra ID; valida el usuario antes de confirmar.
- Revisa periódicamente las asignaciones de rol con `review-access` y retira los accesos que ya no se necesiten (mínimo privilegio).
