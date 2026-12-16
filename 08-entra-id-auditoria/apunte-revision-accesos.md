# Apunte: cómo leer un informe de accesos y qué retirar primero

Guía de lectura del informe que genera el Módulo 08 del
[Azure Ops Toolkit](https://github.com/Jesus-Emmanuel-Jimenez-Carlos/azure-ops-toolkit)
(`08-entra-id-auditoria/`). El informe se obtiene con:

```bash
./entra-audit.sh report
./entra-audit.sh report --days 180 --output auditoria-diciembre.csv
```

```powershell
.\entra-audit.ps1 -Action Report
.\entra-audit.ps1 -Action Report -Days 180 -Output auditoria-diciembre.csv
```

El informe es un CSV con cinco columnas. Todo lo que sigue se decide a
partir de esas cinco columnas y de dos comprobaciones fuera del informe: la
lista de personal activo y la lista de cuentas de servicio y de acceso de
emergencia del tenant.

## Las cinco columnas

| Columna | Qué significa |
| ------- | ------------- |
| `displayName` | Nombre visible de la cuenta. |
| `userPrincipalName` | La cuenta de inicio de sesión (usuario@dominio). Es el identificador con el que se cruza contra la lista de personal. |
| `accountEnabled` | `true` si la cuenta puede iniciar sesión; `false` si ya está deshabilitada pero sigue existiendo. |
| `lastSignInDateTime` | Fecha y hora del último inicio de sesión. Vacía cuando el usuario nunca ha iniciado sesión. |
| `mfaRegistered` | `true` si tiene autenticación multifactor registrada; `false` si no. |

## Cómo leer cada señal

### Último inicio de sesión vacío

Una cuenta con `lastSignInDateTime` vacío nunca ha iniciado sesión. Antes
de decidir nada, hay que distinguir tres casos:

- **Alta reciente que aún no se usa:** la cuenta se creó para alguien que
  todavía no empieza. Se deja y se revisa en la siguiente auditoría.
- **Alta que nunca se usó:** la persona ya no va a entrar, o la cuenta se
  creó por error. Es candidata a deshabilitar.
- **Cuenta de servicio o de aplicación:** no inicia sesión como una persona.
  No se toca en esta revisión; tiene su propio control.

### Cuenta habilitada sin actividad en 90 días

Es la señal principal del informe. Una cuenta que puede iniciar sesión y
que nadie ha usado en 90 días es una puerta abierta: la contraseña sigue
vigente y nadie vigila esa cuenta. Se cruza contra la lista de personal
activo: si la persona ya no trabaja ahí, la cuenta debió darse de baja el
día de su salida.

### Cuenta activa sin MFA

`mfaRegistered` en `false` con la cuenta habilitada y en uso significa que
una contraseña basta para entrar. Es la segunda señal en importancia,
porque no depende de la antigüedad de la cuenta: una cuenta en uso diario
sin MFA es tan vulnerable como una cuenta olvidada.

### Roles y directivas: lo que el CSV no muestra

El informe CSV cubre usuarios y MFA. La revisión completa usa también las
otras acciones del módulo (`role-review` y `conditional-access`):

- **Roles de directorio y RBAC privilegiados:** Propietario y Administrador
  de acceso de usuario. Un rol que ya no corresponde al puesto actual se
  retira, aunque la persona siga en la organización.
- **Directivas de acceso condicional en modo solo informe**
  (`EnabledForReportingButNotEnforced`): una directiva que lleva meses
  generando informes sin aplicar ningún control no protege nada. Se activa
  o se elimina; no se deja a medias.

## Qué retirar primero

El orden no es arbitrario: primero lo que un atacante aprovecharía antes y
con menos esfuerzo.

1. **Cuentas habilitadas, sin inicio de sesión en 90 días y sin MFA.**
   Se deshabilitan primero; se eliminan después del periodo que marque la
   política interna. Es el riesgo más alto con el menor esfuerzo de
   corrección.
2. **Cuentas activas sin MFA registrado.** Se les exige el registro de MFA
   antes de tocar ningún rol: sin MFA, cualquier otro control es débil.
3. **Asignaciones de Propietario y de Administrador de acceso de usuario
   que no correspondan al puesto actual.** Se retiran y se dejan solo las
   necesarias: mínimo privilegio. Un rol heredado de un proyecto terminado
   es tan peligroso como una cuenta olvidada.
4. **Directivas de acceso condicional en modo solo informe durante meses.**
   Se revisan con quien las creó: se activan o se eliminan.
5. **Cuentas que nunca iniciaron sesión y que no corresponden a un alta
   pendiente.** Se deshabilitan; si nadie las reclama en el periodo de la
   política, se eliminan.

## Antes de retirar nada

- **Cuentas de acceso de emergencia (break-glass):** están diseñadas para
  no tener MFA y para no usarse nunca salvo en una emergencia. No se
  deshabilitan ni se eliminan; se excluyen de las directivas de acceso
  condicional y se vigilan por separado.
- **Cuentas de servicio:** no aparecen en la lista de personal. Se
  confirman con el equipo que las administra antes de tocarlas.
- **Retraso en los datos:** los registros de inicio de sesión llegan con
  horas de retraso. Un usuario que inició sesión hoy puede aparecer todavía
  como inactivo hasta que el registro se actualice. Ante la duda, se
  confirma con la persona antes de deshabilitar.
- **La baja es reversible solo dentro del periodo de retención de Entra ID.**
  Se valida el usuario antes de confirmar y se documenta quién aprobó cada
  retiro.
- **Deshabilitar antes que eliminar.** La deshabilitación corta el acceso de
  inmediato y se puede revertir; la eliminación es el paso final, después
  del periodo que marque la política interna.
- **El CSV contiene nombres y cuentas del tenant.** Se guarda donde
  corresponda y no se sube al repositorio.

## El ciclo

La auditoría no es un evento único: se repite cada mes, con el mismo
informe y el mismo orden de retiro. Cada revisión deja menos cuentas
olvidadas que la anterior, y el informe del mes siguiente es la prueba de
que los retiros se hicieron.
