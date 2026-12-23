# Tabla de equivalencias — Identidad en tres nubes: Entra ID, AWS IAM Identity Center y GCP Cloud Identity

La misma función con tres nombres distintos es el error más común al operar
varias nubes. "Solo lectura" en Azure es un rol RBAC; en AWS, un conjunto de
permisos; en GCP, un rol IAM vinculado a un recurso. Si se traduce por el
nombre, se concede de más o de menos. Esta tabla traduce concepto por
concepto — usuario, grupo, rol, MFA y acceso condicional — entre las tres
nubes, con la precisión que falta cuando se mira solo la consola.

Es el Día 10 de la serie y el complemento de la comparativa del Día 9
(`comparativas/identidad/README.md`): allí está el modelo de cada nube y la
línea base común; aquí, la equivalencia exacta, fila por fila, con el
comando de solo lectura que permite comprobar cada una. El Módulo 08 de
este repositorio (`08-entra-id-auditoria/`) cubre la auditoría de accesos
en Entra ID, que es el lado de Azure de esta tabla.

## Cómo leer la tabla

- **Equivalente** significa que cumple la misma función, no que funcione
  igual por dentro. Donde la equivalencia no es exacta, la columna de notas
  lo dice: ahí es donde se cometen los errores.
- En Azure hay **dos sistemas de roles distintos**: los roles de
  directorio, que gobiernan el propio Entra ID, y los roles RBAC de Azure,
  que gobiernan los recursos (suscripciones, grupos de recursos, máquinas
  virtuales). No se mezclan: un administrador de usuarios no tiene por eso
  acceso a las máquinas virtuales, ni un Owner de suscripción administra
  el directorio.
- En AWS el permiso de una persona no vive en la cuenta: vive en el
  **conjunto de permisos**, y al asignarlo Identity Center crea un rol IAM
  gestionado por el servicio en cada cuenta. La persona asume ese rol al
  iniciar sesión; no recibe claves.
- En GCP el permiso es una **vinculación**: un miembro (usuario, grupo o
  cuenta de servicio) más un rol, sobre un recurso de la jerarquía
  (organización, carpeta o proyecto). La misma vinculación concedida en la
  organización alcanza a todos los proyectos que cuelgan de ella.

## La tabla

| Concepto | Microsoft Entra ID (Azure) | AWS IAM Identity Center | GCP Cloud Identity | Notas |
| -------- | --------------------------- | ----------------------- | ------------------ | ----- |
| Directorio de personas | El propio Entra ID | Identity Store integrado, u otro proveedor de identidad federado (SAML/SCIM) | Cloud Identity o Google Workspace | En AWS y en GCP lo habitual es federar con el directorio que ya gobierna a las personas; en el Día 9, ese directorio es Entra ID |
| Usuario | Usuario del directorio (`userPrincipalName`) | Usuario del Identity Store (`UserName`) | Cuenta de usuario de Google | Un usuario, una sola identidad: sin cuentas locales por nube |
| Grupo | Grupo de seguridad (o grupo de Microsoft 365) | Grupo del Identity Store | Grupo de Google | La asignación se hace por grupo, nunca persona por persona |
| Rol sobre recursos | Rol RBAC de Azure (`Owner`, `Contributor`, `Reader`, roles personalizados) asignado con un alcance | Conjunto de permisos (*permission set*) asignado sobre una o varias cuentas; crea un rol IAM en cada cuenta | Rol IAM (predefinido o personalizado) vinculado a un miembro sobre un recurso | En Azure el rol vive en RBAC y se asigna con alcance; en AWS vive en el conjunto de permisos; en GCP vive en la vinculación. Los roles básicos de GCP (`Owner`, `Editor`, `Viewer`) son demasiado amplios para el uso diario y se evitan |
| Rol sobre el directorio | Rol de directorio (`Global Administrator`, `User Administrator`, `Conditional Access Administrator`) | No aplica: Identity Center no tiene un directorio propio que administrar de la misma forma; la administración es de la instancia y de las asignaciones | Rol IAM sobre la organización (`roles/resourcemanager.organizationAdmin`, `roles/iam.organizationRoleAdmin`) | No hay equivalencia uno a uno: en Azure el directorio y los recursos tienen roles separados; en GCP, la organización es un recurso más de la jerarquía |
| Asignación de permisos | Asignación de rol RBAC (quién + rol + alcance) | Asignación de cuenta (*account assignment*): usuario o grupo + conjunto de permisos + cuenta | Vinculación IAM (*binding*): miembro + rol + recurso | En los tres casos la pregunta es la misma: quién, con qué rol, sobre qué alcance |
| Alcance | Grupo de administración, suscripción, grupo de recursos o recurso | Cuenta de AWS (y unidad organizativa, vía AWS Organizations) | Organización, carpeta o proyecto | El alcance concedido arriba alcanza mucho más que un recurso: en GCP una vinculación en la organización alcanza a todos sus proyectos; en Azure, una asignación en la raíz de la suscripción, a todos sus recursos |
| Inicio de sesión único (SSO) | SSO a Azure, Microsoft 365 y aplicaciones SaaS | Portal de acceso de AWS: SSO a cuentas y a aplicaciones empresariales | SSO a Google Cloud, Workspace y aplicaciones SaaS | El mismo inicio de sesión en las tres nubes cuando se federa con un solo directorio |
| MFA | Registro de MFA por usuario; exigible con acceso condicional | MFA del proveedor de identidad federado; para usuarios del Identity Store, MFA integrada de Identity Center | Verificación en dos pasos de la cuenta de Google | En los tres casos el MFA se exige, no se sugiere: sin MFA no hay acceso, tampoco para administradores |
| Acceso condicional | Directivas de acceso condicional: dispositivo, ubicación, riesgo (licencia P1) | Condiciones en los conjuntos de permisos y en las políticas IAM; controles de sesión del proveedor de identidad | Acceso contextual (BeyondCorp): dispositivo, ubicación y nivel de acceso, con Access Context Manager | No hay una directiva de acceso condicional como tal en AWS ni en GCP: el control se reparte entre el proveedor de identidad, la duración de la sesión y las condiciones de la vinculación |
| Acceso privilegiado temporal | Privileged Identity Management (PIM): activación temporal con aprobación (licencia P2) | Duración de sesión limitada por conjunto de permisos (por omisión 1 hora, hasta 12 horas) | Roles con condiciones y caducidad en la propia vinculación (por ejemplo, solo hasta una fecha) | En Azure el acceso elevado se activa y caduca; en AWS y en GCP se expresa como duración o caducidad del permiso. El principio es el mismo: ningún administrador permanente |
| Revisión de accesos | Access Reviews: revisión periódica de pertenencias y asignaciones (licencia P2) | Revisión de las asignaciones de conjuntos de permisos por cuenta | Recomendaciones de IAM y revisión de vinculaciones por proyecto y carpeta | La revisión es el control que cierra el ciclo: sin ella, los accesos concedidos para un proyecto quedan para siempre |
| Auditoría | Registros de inicio de sesión y de auditoría de Entra ID; exportables a Log Analytics | CloudTrail registra cada llamada a la API en cada cuenta | Registros de auditoría de Cloud (Admin Activity, Data Access) por proyecto | Los tres registros responden a la misma pregunta: quién entró, a qué, y qué cambió |
| Identidad no humana | Identidad administrada (*managed identity*) y entidad de servicio (*service principal*) | Rol IAM para servicios (rol de instancia, rol de ejecución) | Cuenta de servicio (*service account*) | La identidad de lo que no es una persona se trata con el mismo rigor: sin claves de larga duración cuando se puede evitar, y con el mínimo rol que necesita |
| Federación (una nube confía en otra) | Entra ID como proveedor de identidad (SAML/OIDC) | SAML para el inicio de sesión, SCIM para el aprovisionamiento desde Entra ID | Federación de identidades de personal (SAML/OIDC) y federación de cargas de trabajo | Federar es la respuesta habitual: las personas se gestionan en un solo directorio y cada nube recibe solo lo que necesita |

## Tres equivalencias que se interpretan mal

**1. "Administrador" no significa lo mismo en las tres nubes.** En Azure,
`Global Administrator` administra el directorio, no las máquinas virtuales;
el acceso a los recursos es un rol RBAC aparte. En AWS, un conjunto de
permisos `AdministratorAccess` sobre una cuenta equivale a control total de
esa cuenta, no del directorio. En GCP, el rol básico `Owner` sobre un
proyecto es control total de ese proyecto, y sobre la organización, de
toda la organización. Antes de conceder un "administrador", se revisa en
qué sistema de roles vive y qué alcance tiene.

**2. El acceso condicional no tiene un equivalente directo fuera de
Entra ID.** En Azure es una directiva que decide en cada inicio de sesión
(dispositivo, ubicación, riesgo). En AWS esa decisión se reparte: el
proveedor de identidad federado aplica sus propias condiciones y el
conjunto de permisos limita la duración de la sesión. En GCP se expresa
con acceso contextual y con condiciones en la vinculación. Quien busca la
directiva de acceso condicional en la consola de AWS o de GCP no la
encuentra porque no existe con ese nombre: existe repartida.

**3. El grupo no siempre se sincroniza solo.** En Entra ID el grupo es el
mismo para Azure, Microsoft 365 y las aplicaciones federadas. En AWS, si
el Identity Store es externo, los grupos llegan por SCIM desde el
proveedor de identidad; si la sincronización se detiene, las bajas no se
propagan. En GCP, los grupos de Google se usan en las vinculaciones IAM,
pero un grupo creado solo en la consola de Cloud no existe fuera de ella.
La baja de una persona se verifica en cada nube, no se supone.

## Lo que no tiene equivalente limpio: identidades locales y sesiones ya emitidas

Hay dos casos en los que la tabla no basta, porque no hay un control
equivalente en las tres nubes y el acceso sobrevive a la baja si no se
trata aparte.

**Identidades locales que no pasan por el directorio federado.** En AWS,
un usuario IAM con claves de acceso es una identidad local de la cuenta:
no pasa por Identity Center ni por el proveedor federado, y una baja en el
directorio no lo desactiva. En GCP, una cuenta de servicio con una clave
descargada (un archivo JSON) es lo mismo: quien tiene el archivo entra
aunque la persona ya no exista. En Entra ID no hay un equivalente directo
de "clave de usuario de larga duración": las identidades de cargas de
trabajo usan identidades administradas o entidades de servicio con
credenciales que se rotan. La línea base es la misma en las tres nubes:
inventario de claves de larga duración, sin claves para personas, rotación
y retiro de las que nadie usa.

**Sesiones y tokens ya emitidos.** Revocar el acceso no siempre revoca la
sesión que ya está abierta. En Entra ID, revocar las sesiones invalida los
tokens de actualización; los tokens de acceso siguen válidos hasta caducar
(por omisión, alrededor de una hora). En AWS, las credenciales temporales
de una sesión asumida no se pueden revocar directamente: se niegan con una
política que rechaza los tokens emitidos antes de un momento dado. En GCP,
los tokens de actualización de un usuario se pueden revocar desde la
administración, y los tokens de acceso caducan en una hora. Por eso una
baja urgente no termina al desactivar la cuenta: termina al revocar las
sesiones y al comprobar en los registros que no hubo accesos después.

## El mismo puesto en las tres nubes: ejemplo de lectura

Una persona de operaciones necesita solo lectura en las tres nubes. La
traducción, fila por fila, es esta:

| Necesidad | Entra ID (Azure) | AWS IAM Identity Center | GCP Cloud Identity |
| --------- | ------------------ | ----------------------- | ------------------ |
| Solo lectura en los recursos | Rol RBAC `Reader` sobre la suscripción | Conjunto de permisos `ViewOnlyAccess` sobre la cuenta | Rol `roles/viewer` sobre el proyecto |
| Pertenencia al equipo | Grupo `Operaciones-Nube` | Grupo `AWS-Operaciones` en el Identity Store | Grupo `operaciones-nube` de Google |
| MFA exigido | Directiva de acceso condicional que exige MFA (P1) | MFA del proveedor de identidad federado | Verificación en dos pasos exigida por directiva |
| Revisión | Access Reviews del grupo (P2) | Revisión de la asignación del conjunto de permisos | Revisión de la vinculación en el proyecto |

Los comandos de solo lectura que comprueban cada equivalencia son los de
la comparativa del Día 9: en Azure, `az role assignment list` sobre la
suscripción y `az ad group member list` sobre el grupo; en AWS,
`aws sso-admin list-permission-sets` y `aws identitystore list-users`
sobre el Identity Store; en GCP, `gcloud projects get-iam-policy` sobre
el proyecto y `gcloud iam service-accounts list` para las cuentas de
servicio. Lo que cambia entre nubes es el comando; lo que se comprueba es
lo mismo: quién tiene qué, sobre qué alcance, y desde cuándo.

## Cómo usar esta tabla en una baja

1. Desactivar la cuenta en el directorio que gobierna a las personas
   (Entra ID, si es el federado) y verificar la desactivación en cada nube,
   no solo en una.
2. Retirar a la persona de los grupos en las tres nubes, o verificar que la
   sincronización SCIM lo hizo: la pertenencia al grupo es lo que sostiene
   el acceso.
3. Revocar las sesiones emitidas en cada nube (ver la sección anterior) y
   comprobar en los registros que no hubo accesos después de la baja.
4. Retirar las claves de larga duración que la persona pudiera tener: claves
   de acceso IAM en AWS y claves de cuentas de servicio en GCP.
5. Revisar las asignaciones que quedan: la baja se confirma en el informe
   de auditoría de cada nube, no en la consola donde se hizo el cambio.

## Licencias y costo

- **Entra ID:** el directorio y el MFA básico están incluidos; el acceso
  condicional requiere Entra ID P1, y PIM y Access Reviews requieren P2
  (ver Día 9).
- **IAM Identity Center:** sin costo adicional; se paga por los servicios
  de AWS que se usan.
- **Cloud Identity:** la edición gratuita cubre la gestión de usuarios y
  grupos; el acceso contextual y las funciones avanzadas de seguridad
  requieren ediciones de pago (Workspace o BeyondCorp Enterprise).

## Seguridad y control de cambios

- Los comandos mencionados solo leen: no crean usuarios, no asignan roles
  ni modifican directivas. Cualquier cambio de acceso se hace con un cambio
  aprobado, después de revisar el informe.
- Sin credenciales, claves ni tokens en este documento. Los comandos usan
  la sesión de `az login`, `aws configure sso` o `gcloud auth login`; no
  guardan secretos.
- Valida cada equivalencia en un entorno no productivo antes de aplicarla
  en producción, y revísala con el proceso de control de cambios que
  aplique en tu organización.
- Esta tabla traduce conceptos, no sustituye la documentación de cada
  servicio: si Microsoft, AWS o Google cambian un nombre o una edición, la
  tabla se actualiza.
