# Comparativa — Identidad en tres nubes: Entra ID, AWS IAM Identity Center y GCP Cloud Identity

La identidad es el plano de control de las tres nubes. Cambian los nombres
de los servicios y de las consolas, pero las preguntas son las mismas en
Azure, en AWS y en Google Cloud: quién eres, qué puedes hacer y en qué
condiciones. Esta comparativa explica cómo responde cada nube a esas tres
preguntas, con los comandos de lectura que permiten comprobarlo en cada una.

Forma parte de la Fase 2 del portafolio: el mismo concepto — identidad y
accesos — aplicado en las tres nubes. El módulo 08 de este repositorio
(`08-entra-id-auditoria/`) cubre la auditoría de accesos en Entra ID; aquí
el foco es el modelo de cada nube y cómo se traslada de una a otra. La tabla
de equivalencias detallada (usuario, grupo, rol, MFA, acceso condicional)
es el Día 10: `comparativas/identidad/tabla-equivalencias.md`.

## Las tres nubes de un vistazo

| Aspecto | Microsoft Entra ID (Azure) | AWS IAM Identity Center | GCP Cloud Identity |
| ------- | -------------------------- | ----------------------- | ------------------ |
| Directorio de personas | El propio Entra ID; también sincroniza con Active Directory local mediante Entra Connect | Identity Store integrado, u otro proveedor de identidad externo (SAML/SCIM) | Cloud Identity o Google Workspace; también federación de identidades de personal |
| Inicio de sesión único | SSO a Azure, Microsoft 365 y miles de aplicaciones SaaS | SSO a cuentas de AWS y a aplicaciones empresariales | SSO a Google Cloud, Workspace y aplicaciones SaaS |
| MFA | Registro de MFA y métodos por usuario; exigible con acceso condicional | MFA del proveedor de identidad, o MFA integrada de Identity Center | MFA de la cuenta de Google; verificación en dos pasos |
| Acceso condicional | Directivas de acceso condicional: dispositivo, ubicación, riesgo (licencia P1) | Condiciones en los conjuntos de permisos y en las políticas IAM; controles de sesión del proveedor de identidad | Acceso contextual (BeyondCorp): dispositivo, ubicación, nivel de acceso |
| Acceso privilegiado | Privileged Identity Management (PIM): activación temporal con aprobación (licencia P2) | Conjuntos de permisos con duración de sesión limitada; acceso justo a tiempo con grupos | Roles con condiciones y caducidad; activación temporal mediante herramientas de acceso privilegiado |
| Revisión de accesos | Access Reviews: revisión periódica de pertenencias y asignaciones (licencia P2) | Revisión de asignaciones de conjuntos de permisos por cuenta | Recomendaciones de IAM y revisión de vinculaciones por proyecto y carpeta |
| Auditoría | Registros de inicio de sesión y de auditoría de Entra ID; exportables a Log Analytics | CloudTrail registra cada llamada a la API en cada cuenta | Registros de auditoría de Cloud (Admin Activity, Data Access) por proyecto |

## Microsoft Entra ID

Entra ID es el directorio de Azure y de Microsoft 365. Un usuario, un
grupo y un rol existen una sola vez y se usan en toda la plataforma: el
mismo grupo que da acceso a una suscripción de Azure da acceso a un equipo
de Teams y a una aplicación SaaS. Los permisos sobre recursos de Azure se
asignan con RBAC de Azure; los permisos sobre el propio directorio
(administrador de usuarios, administrador de acceso condicional) son roles
de directorio.

Tres controles distinguen el modelo:

- **Acceso condicional:** decide en cada inicio de sesión si se exige MFA,
  un dispositivo administrado o una ubicación conocida, antes de conceder
  el acceso. Una directiva en modo solo informe que nunca se activa no
  protege nada (ver módulo 08).
- **Acceso privilegiado temporal:** PIM convierte un rol permanente en una
  activación con caducidad y, si se configura así, con aprobación de otra
  persona. El administrador no tiene el permiso todo el tiempo: lo activa
  cuando lo necesita.
- **Revisión periódica:** Access Reviews pregunta a quien corresponde si
  cada pertenencia y cada asignación siguen vigentes, y retira lo que nadie
  confirma.

```bash
# Usuarios del directorio
az ad user list --query "[].{usuario:userPrincipalName, habilitado:accountEnabled}" -o table

# Miembros de un grupo
az ad group member list --group "Operaciones-Nube" --query "[].displayName" -o table

# Asignaciones de rol sobre una suscripción
az role assignment list --subscription "<id-de-suscripcion>" \
  --query "[].{principal:principalName, rol:roleDefinitionName, alcance:scope}" -o table
```

## AWS IAM Identity Center

IAM Identity Center es el servicio de AWS para el acceso del personal a
varias cuentas de AWS y a aplicaciones empresariales, con un solo inicio de
sesión. Su directorio integrado es el Identity Store, pero en una
organización que ya usa Entra ID lo habitual es federar: Entra ID sigue
siendo el proveedor de identidad y se sincroniza con SCIM, de modo que las
altas y bajas se hacen en un solo lugar.

El concepto central es el **conjunto de permisos** (*permission set*): una
plantilla con los permisos de una función (por ejemplo, solo lectura de
operaciones) que se asigna a un usuario o grupo sobre una o varias cuentas.
Al asignarlo, Identity Center crea en cada cuenta un rol IAM gestionado por
el servicio. La persona no recibe claves de larga duración: inicia sesión
en el portal de acceso de AWS y asume el rol de la cuenta que le toca.

Tres puntos del modelo:

- **Sin claves de larga duración para personas:** el acceso de personal
  pasa por el portal SSO y por roles temporales; las claves de acceso de
  IAM quedan reservadas a servicios y cargas de trabajo, y el usuario raíz
  queda guardado con MFA y sin uso diario.
- **Asignación por grupo, no por persona:** el grupo (por ejemplo,
  `AWS-Operaciones`) recibe el conjunto de permisos; la persona lo recibe
  al entrar en el grupo y lo pierde al salir. Es el mismo principio que en
  Entra ID.
- **Duración de sesión acotada:** cada conjunto de permisos define cuánto
  dura la sesión; al caducar, hay que volver a iniciar sesión. El acceso de
  administrador no queda abierto de forma indefinida.

```bash
# Instancia de Identity Center y su Identity Store
aws sso-admin list-instances --query 'Instances[0].{instancia:InstanceArn, tienda:IdentityStoreId}' --output table

# Usuarios del Identity Store
aws identitystore list-users --identity-store-id "<id-de-la-tienda>" \
  --query 'Users[].UserName' --output table

# Conjuntos de permisos definidos
aws sso-admin list-permission-sets --instance-arn "<arn-de-la-instancia>" \
  --query 'PermissionSets' --output table

# Cuentas de la organización
aws organizations list-accounts --query 'Accounts[].{cuenta:Name, id:Id}' --output table
```

## GCP Cloud Identity

Cloud Identity es el directorio de Google Cloud: usuarios y grupos que se
usan en Google Cloud, en Workspace y en las aplicaciones federadas. La
jerarquía de recursos es organización, carpeta y proyecto, y los permisos
se heredan hacia abajo: un rol concedido en la organización alcanza a
todos sus proyectos, y uno concedido en un proyecto solo afecta a ese
proyecto.

El concepto central es el **rol IAM**: un conjunto de permisos que se
vincula a un miembro (usuario, grupo o cuenta de servicio) sobre un
recurso. Los roles predefinidos cubren las funciones habituales; los roles
básicos (`Owner`, `Editor`, `Viewer`) son demasiado amplios para el uso
diario y se evitan en producción. Las cuentas de servicio son las
identidades de lo que no es una persona — aplicaciones, máquinas virtuales
y automatizaciones — y se tratan con el mismo rigor: sin claves
gestionadas por el usuario cuando se puede evitar, y con el mínimo rol que
necesitan.

Tres puntos del modelo:

- **Herencia por jerarquía:** una vinculación en la carpeta de producción
  alcanza a todos sus proyectos. Antes de conceder un rol arriba, se
  revisa qué alcanza abajo.
- **Condiciones y caducidad:** una vinculación puede llevar condiciones
  (por ejemplo, solo hasta una fecha) y un rol puede limitarse a un
  recurso concreto. El acceso temporal se expresa en la propia vinculación.
- **Acceso contextual:** con BeyondCorp, el acceso a los recursos de
  Google Cloud también puede exigir un dispositivo y una ubicación que
  cumplan las condiciones, igual que el acceso condicional de Entra ID.

```bash
# Cuentas de servicio de un proyecto
gcloud iam service-accounts list --project="<id-del-proyecto>" \
  --format="table(email, displayName, disabled)"

# Política IAM de un proyecto: quién tiene qué rol
gcloud projects get-iam-policy "<id-del-proyecto>" \
  --format="table(bindings.role, bindings.members)"

# Política IAM de la organización
gcloud organizations get-iam-policy "<id-de-la-organizacion>" \
  --format="table(bindings.role, bindings.members)"

# Todas las políticas IAM de una organización (inventario de accesos)
gcloud asset search-all-iam-policies --scope="organizations/<id-de-la-organizacion>" \
  --format="table(resource, policy.bindings[].role)"
```

## La misma línea base en las tres nubes

El modelo es portable porque la línea base no depende de la consola. Es la
misma en Entra ID, en IAM Identity Center y en Cloud Identity:

1. **Un solo inicio de sesión** por persona, sin cuentas locales por nube
   ni claves compartidas.
2. **MFA exigido** para todos, sin excepciones para administradores.
3. **Sin administrador permanente:** el acceso elevado se activa cuando se
   necesita y caduca solo.
4. **Asignación por grupo y por función**, nunca persona por persona y
   nunca con roles amplios por comodidad.
5. **Revisión periódica** de quién tiene qué, con retiro de lo que nadie
   confirma.
6. **Registro centralizado** de inicios de sesión y de cambios de acceso,
   revisado, no solo almacenado.

Quien opera con esta línea base en Azure la reconoce en AWS y en GCP: solo
cambian los nombres de los servicios.

## Qué se traslada y qué no

- **Se traslada:** el modelo — directorio, grupos, roles, MFA, acceso
  condicional, activación temporal y revisión periódica. También se
  traslada la forma de auditar: listar quién tiene qué y qué se usó
  realmente, y retirar lo que sobra (módulo 08 en Azure).
- **No se traslada:** el nombre de cada servicio ni el lugar de cada
  ajuste. En Azure el rol vive en RBAC y en el directorio; en AWS, en el
  conjunto de permisos y en IAM; en GCP, en la vinculación de rol sobre la
  jerarquía.
- **Federar es la respuesta habitual:** una organización que ya opera en
  Entra ID lo usa como proveedor de identidad de IAM Identity Center y de
  Cloud Identity (SAML para el inicio de sesión, SCIM para el
  aprovisionamiento). Las personas se gestionan en un solo directorio y
  cada nube recibe solo lo que necesita.

## Dos huecos que la federación no cierra

Federar las tres nubes a un solo proveedor de identidad deja la baja en
un solo sitio: se desactiva a la persona en el directorio que gobierna y
el acceso se corta en Azure, en AWS y en GCP. Eso es cierto para todo lo
que pasa por el proveedor federado. Hay dos casos que no pasan por él y
que sobreviven a la baja si no se tratan aparte: las identidades locales
y las sesiones ya emitidas.

### 1. Identidades locales que no pasan por la federación

Una identidad local es una identidad creada directamente en una nube, que
esa nube autentica por su cuenta y que el proveedor federado nunca ve. La
sincronización SCIM no la crea, el directorio federado no la desactiva y
la baja en Entra ID no cambia nada para ella: la clave sigue siendo
válida porque la valida la propia nube, no el proveedor de identidad.

| Nube | Identidad local | La credencial que sobrevive |
| ---- | --------------- | --------------------------- |
| Microsoft Entra ID (Azure) | Entidad de servicio de un registro de aplicación, con secreto de cliente o certificado | El secreto o el certificado: quien lo tiene entra como la aplicación aunque la persona ya no exista |
| AWS IAM Identity Center | Usuario IAM creado directamente en una cuenta, fuera de Identity Center, con claves de acceso o contraseña de consola | Las claves de acceso: no pasan por el portal SSO ni por el proveedor federado |
| GCP Cloud Identity | Cuenta de servicio con una clave descargada (archivo JSON); también un usuario creado directamente en Cloud Identity en lugar de sincronizado desde el proveedor | El archivo JSON: quien lo tiene entra aunque la persona ya no exista |

Tres precisiones:

- **En Entra ID no hay claves de usuario de larga duración** como en AWS.
  El equivalente es la credencial de una entidad de servicio: un secreto
  de cliente o un certificado de un registro de aplicación. La identidad
  administrada (*managed identity*) es el patrón seguro porque va ligada
  al recurso y no se puede llevar nadie: donde se pueda, se usa identidad
  administrada y no secreto.
- **Las cuentas de acceso de emergencia existen a propósito.** Son cuentas
  locales excluidas del acceso condicional, para entrar si el proveedor
  federado falla. No se eliminan: se inventarían aparte, con su secreto
  guardado fuera del alcance diario y con su uso revisado en los registros.
- **La clave raíz de AWS no debe existir.** Si una cuenta de AWS tiene
  claves de acceso en su usuario raíz, se eliminan: el raíz no se usa a
  diario y se guarda con MFA.

La línea base es la misma en las tres nubes: inventario de credenciales
de larga duración, sin claves para personas, rotación de las que existen
y retiro de las que nadie usa. La federación no las cubre porque nunca
pasan por el proveedor federado: hay que buscarlas en cada nube.

```bash
# Credenciales de un registro de aplicación en Entra ID (solo metadatos: el valor del secreto no se muestra)
az ad app credential list --id "<id-de-la-aplicacion>" -o table

# Entidades de servicio del directorio
az ad sp list --query "[].{nombre:displayName, id:appId}" -o table

# Usuarios IAM de una cuenta de AWS
aws iam list-users --query 'Users[].UserName' --output table

# Claves de acceso de un usuario IAM
aws iam list-access-keys --user-name "<usuario>" \
  --query 'AccessKeyMetadata[].{id:AccessKeyId, estado:Status, creado:CreateDate}' --output table

# Último uso de una clave de acceso (una clave sin uso es la primera candidata a retirarse)
aws iam get-access-key-last-used --access-key-id "<id-de-la-clave>" \
  --query 'AccessKeyLastUsed.{ultimoUso:LastUsedDate, servicio:ServiceName}'

# Claves de una cuenta de servicio en GCP
gcloud iam service-accounts keys list --iam-account="<correo-de-la-cuenta-de-servicio>" \
  --format="table(name, keyType, validAfterTime, validBeforeTime)"

# Cuentas de servicio de un proyecto
gcloud iam service-accounts list --project="<id-del-proyecto>" \
  --format="table(email, displayName, disabled)"
```

### 2. Sesiones y tokens ya emitidos

Desactivar una cuenta impide los inicios de sesión nuevos; no siempre
cierra lo que ya está abierto. Cada nube trata distinto lo ya emitido:

- **Entra ID:** revocar las sesiones (desde el centro de administración
  de Entra ID, `revokeSignInSessions` en Microsoft Graph) invalida los
  tokens de actualización: la sesión no se renueva. Los tokens de acceso
  ya emitidos siguen válidos hasta que caducan, alrededor de una hora.
  Hay una ventana de hasta una hora entre la revocación y la caducidad.
- **AWS:** las credenciales temporales de un rol asumido no se pueden
  revocar directamente. El control es una política que niega las
  solicitudes de tokens emitidos antes de un momento dado (condición
  sobre `aws:TokenIssueTime`): todo lo emitido antes de la baja se
  rechaza aunque aún no haya caducado. La duración de la sesión del
  conjunto de permisos (por omisión 1 hora, hasta 12 horas) acota la
  ventana.
- **GCP:** los tokens de actualización de un usuario se pueden revocar
  desde la administración, y los tokens de acceso caducan en una hora.
  Desactivar la cuenta de servicio o eliminar sus claves impide que se
  emitan tokens nuevos.

Por eso una baja urgente no termina al desactivar la cuenta: termina al
revocar las sesiones y al comprobar en los registros que no hubo accesos
después de la baja. La baja se confirma en el informe de auditoría de
cada nube, no en la consola donde se hizo el cambio.

### La baja completa: federación, locales y sesiones

En orden, de lo que corta el acceso primero a lo que lo confirma:

1. **Desactivar la cuenta en el directorio que gobierna a las personas**
   (Entra ID, si es el federado) y retirar a la persona de los grupos en
   las tres nubes, o verificar que la sincronización SCIM lo hizo. Esto
   cierra los inicios de sesión nuevos por el camino federado.
2. **Revocar las sesiones emitidas en cada nube:** en Entra ID, revocar
   las sesiones; en AWS, aplicar la negación por momento de emisión del
   token y retirar las asignaciones de conjuntos de permisos; en GCP,
   revocar los tokens de actualización.
3. **Retirar las identidades locales ligadas a la persona:** desactivar y
   eliminar las claves de acceso IAM en AWS; eliminar las claves
   descargadas de cuentas de servicio en GCP (o desactivar la cuenta de
   servicio); retirar los secretos y certificados de los registros de
   aplicación que la persona poseía en Entra ID.
4. **Retirar las asignaciones que quedan:** asignaciones de conjuntos de
   permisos en AWS, vinculaciones IAM en GCP y asignaciones de rol en
   Azure, o verificar que la retirada del grupo ya las retiró.
5. **Comprobar en los registros de cada nube que no hubo accesos después
   de la baja:** registros de inicio de sesión de Entra ID, CloudTrail en
   AWS y registros de auditoría de Cloud en GCP.
6. **Registrar la baja con su hora y su evidencia.** La confirmación es
   el informe de auditoría, no la consola donde se hizo el cambio.

La federación cierra la puerta principal. Las identidades locales y las
sesiones ya emitidas son las puertas laterales: la baja está completa
solo cuando las tres están cerradas. La tabla de equivalencias del Día 10
(`comparativas/identidad/tabla-equivalencias.md`) traduce fila por fila
cada control de esta guía entre las tres nubes.

## Cuándo conviene cada modelo

- **Entra ID** es el centro cuando la organización ya vive en Microsoft
  365 o en Active Directory: un solo directorio para correo, archivos,
  aplicaciones y Azure.
- **IAM Identity Center** es el centro cuando la operación es
  multi-cuenta en AWS: un solo portal de acceso, conjuntos de permisos por
  función y roles temporales por cuenta, sin claves de larga duración.
- **Cloud Identity** es el centro cuando la organización usa Google
  Workspace o cuando la jerarquía organización–carpeta–proyecto encaja con
  la forma en que se separa producción de desarrollo.

En la operación real, casi siempre hay más de una nube: lo que decide no
es qué servicio es mejor en abstracto, sino cuál es el directorio que ya
gobierna a las personas. Ese directorio federa a los demás.

## Licencias y costo

- **Entra ID:** el directorio y el MFA básico están incluidos; el acceso
  condicional requiere Entra ID P1, y PIM y Access Reviews requieren P2.
  Sin P1 no hay acceso condicional: es el control que más protege y el
  primero que se justifica.
- **IAM Identity Center:** sin costo adicional; se paga por los servicios
  de AWS que se usan. No hay licencia por usuario para el inicio de sesión
  único.
- **Cloud Identity:** la edición gratuita cubre la gestión de usuarios y
  grupos; el acceso contextual y las funciones avanzadas de seguridad
  requieren ediciones de pago (Workspace o BeyondCorp Enterprise).

En los tres casos, la identidad en sí no es el gasto: el gasto está en los
recursos que la identidad puede tocar. Por eso la línea base empieza por
limitar quién puede tocar qué.

## Seguridad y control de cambios

- Los comandos de esta comparativa solo leen: no crean usuarios, no
  asignan roles ni modifican directivas. Cualquier cambio de acceso se hace
  con un cambio aprobado, después de revisar el informe.
- Sin credenciales, claves ni tokens en este documento. Los comandos usan
  la sesión de `az login`, `aws configure sso` o `gcloud auth login`; no
  guardan secretos.
- Valida cada comando en un entorno no productivo antes de ejecutarlo en
  producción, y revísalo con el proceso de control de cambios que aplique
  en tu organización.
- Una vinculación concedida en la organización o en una carpeta de GCP, o
  una asignación de rol en la raíz de una suscripción de Azure, alcanza
  mucho más que un recurso: antes de conceder arriba, revisa qué alcanza
  abajo.
- La tabla de equivalencias detallada (usuario, grupo, rol, MFA, acceso
  condicional) es el Día 10 de esta serie.
