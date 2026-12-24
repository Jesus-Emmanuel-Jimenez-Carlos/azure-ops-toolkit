# Comparativa — Respaldos en tres nubes: Azure Backup, AWS Backup y GCP Backup and DR

Un respaldo que nunca se restauró es solo una promesa. Las tres nubes
responden a las mismas preguntas — qué se protege, cada cuánto, cuánto
tiempo se guarda y cómo se recupera — con servicios distintos que comparten
la misma estructura: un almacén donde se guardan los puntos de
recuperación, un plan que dice cuándo respaldar y cuánto retener, y un
trabajo de restauración que crea recursos nuevos en lugar de sobrescribir
los que ya existen. Esta comparativa explica cada modelo con los comandos
que permiten comprobarlo en cada nube, y documenta la prueba de
restauración que se aplica igual en las tres.

Forma parte de la Fase 2 del portafolio: el mismo concepto — respaldo y
recuperación — aplicado en las tres nubes. El módulo 05 de este
repositorio (`05-storage-backups/`) cubre el respaldo y la verificación de
puntos de recuperación en Azure; aquí el foco es el modelo de cada nube y
cómo se traslada de una a otra. El apunte del Día 12
(`comparativas/respaldos/apunte-restauracion.md`) explica por qué un
respaldo sin restauración comprobada no protege nada.

## En 30 segundos

Esta comparativa explica cómo se respalda y se recupera en Azure, AWS y
Google Cloud, con los comandos de cada nube. El modelo es el mismo en
las tres: un almacén guarda los puntos de recuperación, un plan dice
cuándo respaldar y cuánto guardar, y la restauración crea recursos
nuevos en lugar de sobrescribir los originales. Incluye la prueba de
restauración documentada: respaldar algo conocido, restaurarlo aparte y
comprobar con su huella SHA-256 que es exactamente lo mismo. Está
pensada para quien opera respaldos y necesita trasladar el modelo de una
nube a otra sin reescribirlo.

## Cómo leer este documento

- **Empieza por la tabla de un vistazo** (`Las tres nubes de un
  vistazo`): una fila por decisión — qué servicio, qué almacén, qué
  plan, qué se retiene y cómo se recupera.
- **Lee la sección de tu nube** (Azure, AWS o GCP): cada una explica
  su modelo en tres puntos y luego muestra el ciclo completo con
  comandos — crear el almacén, definir el plan, listar puntos y
  trabajos, y restaurar.
- **Haz la prueba de restauración** (`La prueba de restauración
  documentada`): es la misma en las tres nubes y es lo que convierte
  el respaldo en una garantía comprobada.
- **Cierra con la línea base** (`La misma línea base en las tres
  nubes`): seis reglas que valen igual en Azure, AWS y GCP. Si
  vienes de otra nube, esa sección es el puente.
- **Los valores entre `< >` son marcadores**: sustitúyelos por tus
  nombres reales (grupo de recursos, almacén, máquina virtual,
  región). Nada de lo que aparece entre `< >` es un valor real.

## Términos clave

Los términos se usan en todo el documento con el mismo significado.
Si un término te suena distinto en tu nube, la tabla de un vistazo
muestra su equivalente en cada una.

| Término | Qué significa aquí |
| ------- | ------------------ |
| **RPO** (objetivo de punto de recuperación) | Cuánto dato se puede perder, medido en tiempo. Un RPO de 24 horas admite perder hasta un día de cambios; la frecuencia del respaldo sale de aquí. |
| **RTO** (objetivo de tiempo de recuperación) | Cuánto tiempo se puede tardar en recuperar. La prueba de restauración mide el RTO real, no el que dice la documentación. |
| **Almacén** (*vault*) | Donde se guardan los puntos de recuperación. Cada nube lo llama distinto, pero la función es la misma: un contenedor con sus propias reglas de retención y borrado. |
| **Directiva / plan de respaldo** | Las reglas que dicen cuándo respaldar y cuánto retener. En Azure se llama directiva (*backup policy*); en AWS y GCP, plan (*backup plan*). |
| **Punto de recuperación** | La copia de un recurso en una fecha y hora concretas. Es la unidad que se restaura: cada respaldo crea uno. |
| **Retención** | Cuánto tiempo se guarda un punto de recuperación antes de eliminarse. Retener más cuesta más almacenamiento; retener menos puede dejarte sin la copia que necesitas. |
| **Copia entre regiones** | Un punto de recuperación copiado a un almacén de otra región, para que un fallo regional no se lleve también la recuperación. |
| **Consistencia de aplicación** | El respaldo se toma con la aplicación en un estado coherente (por ejemplo, con la base de datos vaciada a disco), no a mitad de una escritura. |
| **Eliminación temporal** (*soft delete*) | Un borrado que se puede revertir durante un periodo. Es la red de seguridad contra el borrado por error. |
| **Vault Lock / retención mínima forzada** | Un bloqueo que impide borrar puntos de recuperación antes de que venza su retención, ni siquiera a un administrador. Es la protección contra el borrado malicioso. |

## Las tres nubes de un vistazo

| Aspecto | Azure Backup | AWS Backup | GCP Backup and DR |
| ------- | ------------ | ---------- | ----------------- |
| Servicio | Azure Backup, sobre almacenes de Recovery Services | AWS Backup, servicio centralizado para varios servicios de AWS | Backup and DR Service, para Compute Engine, Cloud SQL y más |
| Almacén | Almacén de Recovery Services (Recovery Services vault) | Backup vault (almacén de respaldo) | Backup vault (almacén de respaldo) |
| Plan | Directiva de respaldo (backup policy): frecuencia y retención | Backup plan: reglas con horario, ventana, ciclo de vida y copias | Backup plan: reglas de horario y retención, asociado a un almacén |
| Qué protege | Máquinas virtuales de Azure, discos, archivos, bases de datos de SQL y Azure Files, entre otros | EC2, EBS, RDS, DynamoDB, EFS, S3 y más, bajo un solo plan | Instancias de Compute Engine, discos, Cloud SQL, AlloyDB, Filestore y bases de datos en máquinas virtuales |
| Retención | Diaria, semanal, mensual y anual en la directiva; retención a largo plazo en el almacén | Ciclo de vida por regla: días hasta pasar a almacenamiento frío y días hasta eliminar | Días de retención por regla; retención mínima forzada en el almacén |
| Restauración | Restaurar discos, crear una máquina virtual nueva o restaurar archivos desde un punto de recuperación | Trabajo de restauración que crea el recurso nuevo (por ejemplo, una instancia EC2 o una tabla DynamoDB nueva) | Restaurar a una máquina virtual nueva en el mismo u otro proyecto y zona, o restaurar discos sueltos |
| Protección contra borrado | Eliminación temporal (soft delete) en el almacén y retención bloqueada | Vault Lock: bloquea la eliminación de puntos de recuperación antes de que venza la retención | Retención mínima forzada en el almacén: nadie puede borrar un respaldo antes de que venza, ni siquiera un administrador |
| Copia a otra región | Replicación con redundancia geográfica (GRS) del almacén; copia entre regiones con directivas de respaldo | Copia de puntos de recuperación a un almacén de otra región, definida en la regla del plan | Almacén en otra región; instantáneas con almacenamiento multirregional |
| Consistencia de aplicación | Copias consistentes con la aplicación en máquinas virtuales con el agente y scripts previos y posteriores | Respaldos consistentes con la aplicación en recursos compatibles, según el servicio | Consistencia de aplicación con vaciado de invitados (guest flush) y scripts previos y posteriores a la instantánea |

## Azure Backup

Azure Backup protege máquinas virtuales, discos y archivos desde un
almacén de Recovery Services. La directiva define la frecuencia (por
ejemplo, diaria) y la retención (diaria, semanal, mensual y anual). Cada
respaldo crea un punto de recuperación con fecha y hora; la restauración
no toca la máquina original: restaura los discos a una cuenta de
almacenamiento y desde ahí se crea una máquina virtual nueva, o se
restauran archivos sueltos.

Tres controles distinguen el modelo:

- **Directiva por elemento protegido:** cada máquina virtual, disco o
  recurso de archivos lleva su directiva. Cambiar la retención es cambiar
  la directiva, no tocar cada respaldo uno por uno.
- **Eliminación temporal en el almacén:** un borrado accidental del
  almacén o de un punto de recuperación se puede revertir mientras dure
  el periodo de eliminación temporal. Es la red de seguridad contra el
  borrado por error o por un ataque.
- **Restauración sin sobrescribir:** la restauración crea discos nuevos
  en una cuenta de almacenamiento. La máquina original sigue intacta
  mientras se comprueba que lo restaurado funciona.

Los comandos siguientes cubren el ciclo completo en Azure, en orden:
crear el almacén, dar de alta la máquina virtual en el respaldo, listar
los puntos de recuperación y los trabajos, y restaurar los discos de un
punto. Los nombres largos de contenedor e ítem
(`iaasvmcontainer;iaasvmcontainerv2;...`) son el formato que Azure usa
para identificar una máquina virtual protegida: grupo de recursos y
nombre de la máquina, separados por punto y coma. Si el comando de
puntos no devuelve nada, la máquina no está dada de alta o el nombre
del contenedor no coincide.

```bash
# Crear el almacén de Recovery Services
az backup vault create -g "<grupo-de-recursos>" -n "<almacen>" \
  --location "<region>" --output none

# Dar de alta una máquina virtual en Azure Backup con la directiva diaria por omisión
az backup protection enable-for-vm \
  -g "<grupo-de-recursos>" --vault-name "<almacen>" --vm "<vm>" \
  --policy-name DefaultPolicy

# Puntos de recuperación de una máquina virtual
az backup recoverypoint list \
  -g "<grupo-de-recursos>" --vault-name "<almacen>" \
  --container-name "iaasvmcontainer;iaasvmcontainerv2;<grupo-de-recursos>;<vm>" \
  --item-name "vm;iaasvmcontainerv2;<grupo-de-recursos>;<vm>" \
  --query "[].{Fecha:recoveryPointTime, Tipo:recoveryPointType}" -o table

# Últimos trabajos de respaldo del almacén
az backup job list -g "<grupo-de-recursos>" --vault-name "<almacen>" \
  --query "[].{Operacion:operation, Estado:status, Inicio:startTime, Fin:endTime}" -o table

# Restaurar los discos de un punto de recuperación a una cuenta de almacenamiento
az backup restore restore-disks \
  -g "<grupo-de-recursos>" --vault-name "<almacen>" \
  --container-name "iaasvmcontainer;iaasvmcontainerv2;<grupo-de-recursos>;<vm>" \
  --item-name "vm;iaasvmcontainerv2;<grupo-de-recursos>;<vm>" \
  --rp-name "<nombre-del-punto-de-recuperacion>" \
  --storage-account "<cuenta-de-almacenamiento>"
```

Los comandos de alta y de listado son los mismos del módulo 05
(`05-storage-backups/storage-backups.sh`), donde están verificados.
Después de ejecutar: comprueba que el trabajo de respaldo terminó
correctamente — `az backup job list` muestra el estado de cada trabajo
y un trabajo fallido no deja punto de recuperación. La restauración
crea discos nuevos en la cuenta de almacenamiento indicada; desde ahí
se crea la máquina virtual nueva. La original no se toca en ningún
momento.

## AWS Backup

AWS Backup centraliza el respaldo de varios servicios de AWS bajo un solo
plan. El almacén (backup vault) guarda los puntos de recuperación,
cifrados con una clave de KMS. El plan se compone de reglas: cada regla
fija el horario, la ventana de respaldo, el ciclo de vida (cuánto se
conserva y cuándo se elimina) y las copias a otra región. Los recursos se
asignan al plan por selección: por recurso concreto o por etiqueta, de
modo que todo recurso nuevo con la etiqueta queda protegido sin tocar el
plan.

Tres puntos del modelo:

- **Selección por etiqueta:** el plan no enumera máquinas una por una.
  Se asignan los recursos con una etiqueta (por ejemplo,
  `BackupPlan=Diario`) y todo lo que lleve esa etiqueta entra en el
  plan. Es lo que hace que el respaldo escale sin mantenimiento manual.
- **Copia a otra región en la misma regla:** la regla del plan puede
  copiar cada punto de recuperación a un almacén de otra región. La
  copia es parte del plan, no un trabajo aparte que alguien tiene que
  acordarse de lanzar.
- **Vault Lock:** bloquea la eliminación de puntos de recuperación antes
  de que venza su retención. Ni siquiera quien administra el almacén
  puede borrarlos antes de tiempo; es la protección contra el borrado
  malicioso o por error.

Los comandos siguientes cubren el ciclo completo en AWS, en orden:
crear el almacén, crear el plan, asignar los recursos al plan, lanzar
un respaldo inmediato, consultar trabajos y puntos, y restaurar. El
plan y la selección no se escriben en la línea de comandos: se definen
en dos archivos JSON, `plan-respaldo.json` (nombre del plan, horario
en expresión cron, ventana, almacén destino y ciclo de vida) y
`seleccion-respaldo.json` (qué recursos entran en el plan, por
recurso concreto o por etiqueta). Crea esos dos archivos antes de
ejecutar los comandos que los usan.

```bash
# Crear el almacén de respaldo
aws backup create-backup-vault --backup-vault-name "<almacen>"

# Crear el plan desde un archivo JSON con sus reglas
aws backup create-backup-plan --backup-plan file://plan-respaldo.json

# Asignar recursos al plan (por ejemplo, por etiqueta) desde un archivo JSON
aws backup create-backup-selection --backup-plan-id "<id-del-plan>" \
  --backup-selection file://seleccion-respaldo.json

# Respaldo inmediato de un recurso concreto
aws backup start-backup-job --backup-vault-name "<almacen>" \
  --resource-arn "<arn-del-recurso>" \
  --iam-role-arn "<arn-del-rol-de-respaldo>"

# Estado de un trabajo de respaldo
aws backup describe-backup-job --backup-job-id "<id-del-trabajo>"

# Puntos de recuperación de un recurso
aws backup list-recovery-points-by-resource \
  --resource-arn "<arn-del-recurso>" \
  --query 'RecoveryPoints[].{Fecha:CreationDate, Id:RecoveryPointArn, Estado:Status}' \
  --output table

# Metadatos necesarios para restaurar un punto de recuperación
aws backup get-recovery-point-restore-metadata \
  --backup-vault-name "<almacen>" --recovery-point-arn "<arn-del-punto>"

# Iniciar la restauración: crea el recurso nuevo (no sobrescribe el original)
aws backup start-restore-job --recovery-point-arn "<arn-del-punto>" \
  --iam-role-arn "<arn-del-rol-de-respaldo>" \
  --metadata '<clave>=<valor>'

# Estado del trabajo de restauración
aws backup describe-restore-job --restore-job-id "<id-del-trabajo>"
```

El archivo `plan-respaldo.json` define el plan con sus reglas: nombre
del plan, horario en expresión cron, ventana de inicio, almacén destino y
ciclo de vida (días hasta eliminar). El archivo
`seleccion-respaldo.json` define qué recursos entran en el plan. Los
valores de `--metadata` en la restauración dependen del tipo de recurso;
se obtienen con `get-recovery-point-restore-metadata` antes de restaurar.
Antes de restaurar, consulta siempre esos metadatos: sin ellos la
restauración no arranca, porque AWS necesita saber qué recurso nuevo
crear y con qué parámetros. La restauración crea el recurso nuevo; el
original no se toca. Comprueba el estado con `describe-restore-job`
antes de entrar en el recurso restaurado.

## GCP Backup and DR

Google Cloud Backup and DR es el servicio administrado de respaldo de
Google Cloud. El almacén (backup vault) guarda los respaldos en
almacenamiento administrado por Google, en un proyecto de respaldo
separado si se quiere. El plan de respaldo define las reglas (cada cuánto,
en qué ventana y cuánto se retiene) y la asociación del plan vincula una
máquina virtual, un disco o una base de datos con ese plan. Además de
Backup and DR, Compute Engine ofrece instantáneas de discos persistentes
y horarios de instantáneas: una instantánea es una copia incremental del
disco, y un horario la toma automáticamente y la elimina al vencer la
retención.

Tres puntos del modelo:

- **Retención mínima forzada:** el almacén fija una retención mínima que
  nadie puede acortar ni saltarse: los respaldos no se pueden borrar
  antes de que venza, ni siquiera por un administrador. Es la protección
  contra el ransomware y contra el borrado malicioso.
- **Almacén en proyecto separado:** el almacén puede vivir en un
  proyecto distinto al de las máquinas virtuales. Quien administra las
  máquinas no administra los respaldos, y un compromiso del proyecto de
  trabajo no alcanza a los respaldos.
- **Instantáneas como base:** para un disco de Compute Engine, la
  instantánea es la pieza básica: se crea un disco nuevo desde la
  instantánea y una máquina virtual nueva desde ese disco. Backup and DR
  añade encima la programación, la retención forzada y la restauración
  gestionada.

Los comandos siguientes cubren dos mecanismos que se complementan.
Primero Backup and DR, en orden: habilitar la API, crear el almacén
con retención mínima forzada, crear el plan, asociar la máquina
virtual y lanzar un respaldo inmediato. Después, las instantáneas de
disco: crear un horario, aplicarlo a un disco, tomar una instantánea
inmediata, listarla y restaurar desde ella. La retención mínima del
almacén es de 7 días (`604800s` son 604800 segundos); la ventana del
plan (2:00 a 8:00) y el horario de instantáneas (02:00) están en UTC:
revísalos contra tu zona horaria antes de aplicarlos en producción.

```bash
# Habilitar la API de Backup and DR en el proyecto
gcloud services enable backupdr.googleapis.com --project="<id-del-proyecto>"

# Crear el almacén de respaldo, con retención mínima forzada de 7 días (604800 segundos)
gcloud backup-dr backup-vaults create "<almacen>" \
  --location="<region>" \
  --backup-minimum-enforced-retention-duration=604800s

# Crear el plan: diario, de 2:00 a 8:00 UTC, con 30 días de retención
gcloud backup-dr backup-plans create "<plan>" \
  --project="<id-del-proyecto>" \
  --location="<region>" \
  --backup-vault="<almacen>" \
  --resource-type=compute.googleapis.com/Instance \
  --backup-rule=rule-id=regla-diaria,retention-days=30,recurrence=DAILY,time-zone=UTC,backup-window-start=2,backup-window-end=8

# Asociar una máquina virtual al plan
gcloud backup-dr backup-plan-associations create "<asociacion>" \
  --project="<id-del-proyecto>" \
  --location="<region>" \
  --backup-plan="projects/<id-del-proyecto>/locations/<region>/backupPlans/<plan>" \
  --resource="projects/<id-del-proyecto>/zones/<zona>/instances/<vm>" \
  --resource-type=compute.googleapis.com/Instance

# Lanzar un respaldo inmediato de la asociación
gcloud backup-dr backup-plan-associations trigger-backup "<asociacion>" \
  --project="<id-del-proyecto>" --location="<region>" \
  --backup-rule-id=regla-diaria

# Horario de instantáneas de disco: diario a las 02:00 UTC, 30 días de retención
gcloud compute resource-policies create snapshot-schedule "<horario>" \
  --region="<region>" \
  --max-retention-days=30 \
  --on-source-disk-delete=apply-retention-policy \
  --daily-schedule --start-time=02:00

# Aplicar el horario a un disco
gcloud compute disks add-resource-policies "<disco>" \
  --zone="<zona>" --resource-policies="<horario>"

# Instantánea inmediata de un disco
gcloud compute disks snapshot "<disco>" --zone="<zona>" \
  --snapshot-names="<instantanea>"

# Listar las instantáneas
gcloud compute snapshots list \
  --format="table(name, diskSizeGb, creationTimestamp, status)"

# Crear un disco nuevo desde una instantánea (restauración del disco)
gcloud compute disks create "<disco-restaurado>" --zone="<zona>" \
  --source-snapshot="<instantanea>"

# Crear una máquina virtual nueva desde el disco restaurado
gcloud compute instances create "<vm-restaurada>" --zone="<zona>" \
  --machine-type=e2-medium \
  --disk=name="<disco-restaurado>",boot=yes
```

## La prueba de restauración documentada

El respaldo existe para un solo momento: el día en que hay que
restaurar. La prueba consiste en respaldar algo conocido, borrarlo o
alterarlo, restaurarlo en un lugar aislado y comprobar que lo restaurado
es exactamente lo que se respaldó. Se hace igual en las tres nubes, con
los comandos de cada una. Nunca se restaura sobre el recurso original:
la restauración crea recursos nuevos, con otro nombre, en una red
aislada, y se eliminan al terminar la prueba.

La huella SHA-256 es el juez de la prueba: dos archivos con la misma
huella son el mismo archivo. Si las huellas no coinciden, la
restauración falló aunque el trabajo aparezca como correcto. Por eso
la prueba no termina cuando el trabajo termina, sino cuando las
huellas se comparan.

### Preparación (igual en las tres nubes)

1. Crear un archivo de control con contenido conocido en el recurso que
   se va a respaldar, por ejemplo `prueba-restauracion.txt` con la fecha
   y una frase única.
2. Calcular su huella antes del respaldo y anotarla:

   ```bash
   sha256sum prueba-restauracion.txt
   ```

   La huella es la referencia: si lo restaurado tiene la misma huella,
   la restauración es correcta. En Windows PowerShell, el equivalente
   es `Get-FileHash prueba-restauracion.txt -Algorithm SHA256`.
3. Lanzar un respaldo inmediato del recurso (Azure: trabajo de respaldo
   bajo demanda; AWS: `start-backup-job`; GCP: `trigger-backup` o
   instantánea inmediata) y anotar el punto de recuperación creado, con
   su fecha y hora.
4. Alterar o borrar el archivo original en el recurso de origen. La
   prueba solo vale si lo que se restaura es lo que ya no está.

### Restauración y comprobación (por nube)

**Azure:** restaurar los discos del punto de recuperación con
`az backup restore restore-disks` a una cuenta de almacenamiento,
crear una máquina virtual nueva desde el disco restaurado, entrar en
ella y calcular la huella del archivo de control. Compararla con la
huella anotada antes del respaldo.

**AWS:** iniciar la restauración con `aws backup start-restore-job`
sobre el punto de recuperación; la restauración crea el recurso nuevo
(una instancia EC2 nueva o el recurso equivalente). Entrar en el
recurso restaurado y calcular la huella del archivo de control.
Compararla con la huella anotada antes del respaldo.

**GCP:** crear un disco nuevo desde la instantánea o restaurar desde
Backup and DR a una máquina virtual nueva; entrar en ella y calcular la
huella del archivo de control. Compararla con la huella anotada antes
del respaldo.

### Registro de la prueba

Cada prueba se anota con estos campos, para que la siguiente persona
que la lea sepa qué se comprobó y cuándo:

| Campo | Qué se anota |
| ----- | ------------ |
| Fecha de la prueba | Día en que se hizo la restauración |
| Recurso respaldado | Máquina virtual, disco o base de datos, y en qué nube |
| Punto de recuperación | Fecha y hora del punto usado, y su identificador |
| Qué se restauró | Recurso nuevo creado (nombre y ubicación), nunca el original |
| Huella antes / después | La huella SHA-256 del archivo de control antes del respaldo y después de la restauración |
| Resultado | Correcta si las huellas coinciden; fallida si no coinciden, con lo que se encontró |
| Tiempo de restauración (RTO medido) | Tiempo desde que se inició la restauración hasta que el recurso estuvo usable |
| Limpieza | Confirmación de que los recursos restaurados se eliminaron al terminar |

La prueba se repite de forma periódica — al menos cada trimestre, y
después de cada cambio en la directiva o en el plan — porque un respaldo
que funcionaba hace seis meses no garantiza que funcione hoy. Un
respaldo cuya restauración no se ha comprobado se trata como si no
existiera.

**Alcance de este documento:** la prueba está documentada con sus pasos
y sus comandos, verificados contra la documentación pública de cada
nube. No se ejecutó contra una suscripción real en esta corrida: las
herramientas `az`, `aws` y `gcloud` no están instaladas en esta máquina,
igual que en los días anteriores de la serie. Por eso no hay capturas ni
salidas de comandos reales: se describe lo que devuelve cada comando,
no un resultado concreto. La primera ejecución real se hace en un
entorno no productivo, siguiendo los pasos de arriba.

## La misma línea base en las tres nubes

El modelo es portable porque la línea base no depende de la consola. Es
la misma en Azure Backup, en AWS Backup y en GCP Backup and DR:

1. **Todo recurso con datos lleva respaldo programado**, asignado por
   directiva, plan o etiqueta — nunca a mano, máquina por máquina.
2. **RPO y RTO definidos por escrito** antes de elegir la frecuencia:
   cuánto dato se puede perder (RPO) y cuánto tiempo se puede tardar en
   recuperar (RTO). La frecuencia del respaldo sale del RPO; la prueba
   de restauración mide el RTO real.
3. **Retención con bloqueo:** la retención mínima está forzada en el
   almacén (Vault Lock en AWS, retención mínima forzada en GCP,
   eliminación temporal en Azure), para que un borrado no elimine los
   respaldos.
4. **Copia fuera de la región principal:** al menos una copia de los
   respaldos vive en otra región, para que un fallo regional no se lleve
   también la recuperación.
5. **Restauración comprobada de forma periódica**, con su registro: la
   prueba de arriba, con huella comparada y tiempo medido.
6. **Alerta sobre trabajos fallidos:** un respaldo fallido que nadie ve
   es igual que no tener respaldo. Los trabajos fallidos generan una
   alerta que alguien revisa (ver módulo 04, Azure Monitor).

Quien opera respaldos con esta línea base en Azure la reconoce en AWS y
en GCP: solo cambian los nombres de los servicios.

## Qué se traslada y qué no

- **Se traslada:** el modelo — almacén, plan con frecuencia y retención,
  asignación por etiqueta o por asociación, restauración a recursos
  nuevos y prueba con huella comparada. También se traslada la forma de
  auditar: listar los puntos de recuperación y los trabajos, y revisar
  los fallidos.
- **No se traslada:** el nombre de cada servicio ni el lugar de cada
  ajuste. En Azure la directiva vive en el almacén de Recovery Services;
  en AWS, en el plan y sus reglas; en GCP, en el plan de Backup and DR y
  en la asociación, o en el horario de instantáneas del disco.
- **La instantánea no es el respaldo gestionado:** en GCP, la
  instantánea programada del disco protege el disco; Backup and DR
  añade la retención forzada, la gestión centralizada y la restauración
  a otra zona o proyecto. En Azure y en AWS no hay una pieza equivalente
  tan visible: el servicio gestionado es el camino directo.

## Cuándo conviene cada modelo

- **Azure Backup** es el centro cuando la operación ya vive en Azure:
  un solo almacén para máquinas virtuales, discos, archivos y bases de
  datos, con directivas por recurso.
- **AWS Backup** es el centro cuando la operación abarca varios
  servicios de AWS: un solo plan protege EC2, RDS, DynamoDB, EFS y S3,
  con selección por etiqueta y copias entre regiones en la misma regla.
- **GCP Backup and DR** es el centro cuando la operación usa Compute
  Engine, Cloud SQL o Filestore y necesita retención forzada y almacén
  en proyecto separado; para un disco suelto, el horario de instantáneas
  cubre la necesidad sin montar el servicio completo.

En la operación real, casi siempre hay más de una nube: lo que decide no
es qué servicio es mejor en abstracto, sino dónde viven los datos que hay
que recuperar. El plan de respaldo sigue a los datos.

## Licencias y costo

- **Azure Backup:** se cobra por instancia protegida (máquina virtual,
  disco o base de datos) y por el almacenamiento que consumen los puntos
  de recuperación. La directiva DefaultPolicy es diaria; la retención
  larga aumenta el almacenamiento y, con él, el costo.
- **AWS Backup:** se cobra por el almacenamiento de los puntos de
  recuperación (por GB-mes, según la clase de almacenamiento) y por las
  solicitudes de respaldo y restauración. El servicio en sí no lleva
  licencia por usuario.
- **GCP Backup and DR:** se cobra por el almacenamiento de los respaldos
  en el almacén y por las operaciones de respaldo y restauración; las
  instantáneas de disco se cobran por su almacenamiento. El almacén con
  retención mínima forzada impide borrar antes de tiempo, así que la
  retención que se fija es un compromiso de costo: retener más cuesta
  más.

En los tres casos, el gasto no está en el servicio de respaldo: está en
cuánto se retiene y durante cuánto tiempo. Por eso la retención se
decide con el RPO y con el presupuesto, no por comodidad. Cada recurso
restaurado en una prueba se elimina al terminar: un recurso de prueba
olvidado sigue cobrando.

## Seguridad y control de cambios

- Los comandos de esta comparativa solo leen, crean respaldos o
  restauran a recursos nuevos: no modifican ni borran el recurso
  original. Cualquier cambio en una directiva o en un plan se hace con
  un cambio aprobado, después de revisar el informe.
- Sin credenciales, claves ni tokens en este documento. Los comandos
  usan la sesión de `az login`, `aws configure sso` o `gcloud auth
  login`; no guardan secretos.
- Valida cada comando en un entorno no productivo antes de ejecutarlo en
  producción, y revísalo con el proceso de control de cambios que
  aplique en tu organización.
- La restauración de prueba se hace siempre en una red aislada y con
  recursos nuevos: restaurar un respaldo en producción sin aislarlo
  puede devolver a producción datos viejos o un recurso con el mismo
  nombre que el original.
- El apunte del Día 12
  (`comparativas/respaldos/apunte-restauracion.md`) explica por qué un
  respaldo que nunca se restauró es solo una promesa.
