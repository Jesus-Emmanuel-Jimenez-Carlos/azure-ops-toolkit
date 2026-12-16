# 08 — Auditoría de accesos en Entra ID: usuarios inactivos, MFA, acceso condicional y roles

Scripts de auditoría de accesos en Microsoft Entra ID: usuarios que llevan
tiempo sin iniciar sesión, quién tiene MFA registrado y quién no, directivas
de acceso condicional y su estado, y revisión de roles de directorio y de
asignaciones RBAC privilegiadas en Azure.

## Problema que resuelve

Los accesos se acumulan: cuentas de personas que ya no están, MFA sin
registrar en cuentas activas, directivas de acceso condicional en modo solo
informe que nunca se activaron y roles de propietario concedidos hace meses
que nadie revisó. Esta auditoría pone los cuatro controles en un solo lugar,
con salida en tabla o en CSV, para decidir qué retirar primero.

## Archivos

| Archivo | Descripción |
| ------- | ----------- |
| `entra-audit.sh` | Usuarios inactivos, MFA, acceso condicional y revisión de roles con Azure CLI y Microsoft Graph. |
| `entra-audit.ps1` | Lo mismo con Microsoft Graph PowerShell y el módulo Az. |

## Requisitos previos

- Permisos de Microsoft Graph: `User.Read.All`, `AuditLog.Read.All`,
  `Policy.Read.All` y `RoleManagement.Read.All` (delegados o de aplicación).
  Un lector de informes de seguridad o un administrador de acceso
  condicional suele tenerlos; el rol Lector global no basta para todos.
- Azure CLI (`entra-audit.sh`, con `jq`) o PowerShell 7 con los módulos
  `Microsoft.Graph` y `Az` (`entra-audit.ps1`).
- Sesión iniciada: `az login` o `Connect-MgGraph` + `Connect-AzAccount`.

El informe de registro de MFA (`credentialUserRegistrationDetails`) es un
informe de Entra ID P1/P2: en un tenant sin esa licencia puede venir vacío.
La consulta de usuarios inactivos usa la propiedad `signInActivity` de
Microsoft Graph, que requiere el encabezado de consistencia eventual; los
usuarios que nunca han iniciado sesión aparecen con el último inicio de
sesión vacío y se revisan aparte.

## Uso

```bash
# Usuarios sin iniciar sesión en los últimos 90 días
./entra-audit.sh inactive-users
./entra-audit.sh inactive-users --days 180

# Quién tiene MFA registrado y quién no
./entra-audit.sh mfa-status

# Directivas de acceso condicional y su estado
./entra-audit.sh conditional-access

# Roles de directorio con miembros y asignaciones RBAC privilegiadas
./entra-audit.sh role-review

# Informe CSV: usuarios inactivos con último inicio de sesión y MFA
./entra-audit.sh report
./entra-audit.sh report --days 180 --output auditoria-diciembre.csv
```

```powershell
# Usuarios sin iniciar sesión en los últimos 90 días
.\entra-audit.ps1 -Action InactiveUsers
.\entra-audit.ps1 -Action InactiveUsers -Days 180

# Quién tiene MFA registrado y quién no
.\entra-audit.ps1 -Action MfaStatus

# Directivas de acceso condicional y su estado
.\entra-audit.ps1 -Action ConditionalAccess

# Roles de directorio con miembros y asignaciones RBAC privilegiadas
.\entra-audit.ps1 -Action RoleReview

# Informe CSV: usuarios inactivos con último inicio de sesión y MFA
.\entra-audit.ps1 -Action Report
.\entra-audit.ps1 -Action Report -Days 180 -Output auditoria-diciembre.csv
```

## Salida esperada

- `inactive-users`: nombre, nombre principal de usuario, cuenta habilitada o
  no y último inicio de sesión de cada usuario sin actividad en el periodo.
  Un valor vacío en el último inicio de sesión significa que el usuario nunca
  ha iniciado sesión.
- `mfa-status`: nombre, nombre principal de usuario, MFA registrado y MFA
  disponible. Una cuenta activa sin MFA registrado es la primera que se
  atiende.
- `conditional-access`: nombre, estado y fecha de creación de cada directiva.
  `EnabledForReportingButNotEnforced` significa que la directiva solo genera
  informes y no aplica ningún control.
- `role-review`: cada rol de directorio con sus miembros, y las asignaciones
  RBAC de Propietario y Administrador de acceso de usuario en Azure.
- `report`: archivo CSV con las columnas `displayName`,
  `userPrincipalName`, `accountEnabled`, `lastSignInDateTime` y
  `mfaRegistered`, listo para compartir con quien aprueba los retiros.

## Qué retirar primero

1. Cuentas habilitadas sin inicio de sesión en 90 días y sin MFA: se
   deshabilitan primero, se eliminan después del periodo que marque la
   política interna.
2. Cuentas activas sin MFA registrado: se les exige el registro antes de
   tocar ningún rol.
3. Asignaciones de Propietario y de Administrador de acceso de usuario que
   no correspondan al puesto actual: se retiran y se dejan solo las
   necesarias (mínimo privilegio).
4. Directivas de acceso condicional en modo solo informe durante meses: se
   revisan y se activan o se eliminan, no se dejan a medias.

## Seguridad y control de cambios

- Estos scripts solo leen: no crean, modifican ni eliminan usuarios, roles
  ni directivas. Cualquier retiro se hace a mano o con un cambio aprobado,
  después de revisar el informe.
- La baja de un usuario es reversible solo dentro del periodo de retención de
  Entra ID; valida el usuario antes de confirmar.
- Los datos de inicio de sesión llegan con horas de retraso: un usuario que
  inició sesión hoy puede aparecer todavía como inactivo hasta que el
  registro se actualice.
- El informe CSV contiene nombres y cuentas del tenant: guárdalo donde
  corresponda y no lo subas al repositorio.
