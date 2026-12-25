# Apunte: un respaldo que nunca se restauró es solo una promesa

Apunte de la comparativa de respaldos en tres nubes del
[Azure Ops Toolkit](https://github.com/Jesus-Emmanuel-Jimenez-Carlos/azure-ops-toolkit)
(`comparativas/respaldos/`). Acompaña a la comparativa
`comparativas/respaldos/README.md` — Azure Backup, AWS Backup y GCP
Backup and DR, con la prueba de restauración documentada — y al módulo
05 de este repositorio (`05-storage-backups/`), que cubre el respaldo y
la verificación de puntos de recuperación en Azure.

La idea es una sola: que el respaldo exista no demuestra que la
recuperación funcione. La única prueba es restaurar. Todo lo que sigue
explica por qué, qué puede fallar aunque el informe diga que todo está
bien y cómo se comprueba.

## Lo que demuestra un respaldo y lo que no demuestra

Un trabajo de respaldo que terminó correctamente demuestra tres cosas:
que el servicio de respaldo se ejecutó, que creó un punto de
recuperación con fecha y hora, y que ese punto sigue guardado mientras
dure su retención. Nada más. No demuestra que los datos de ese punto
se puedan leer, que sean los datos correctos, que se puedan restaurar
en un recurso nuevo ni que la restauración termine a tiempo.

La diferencia importa porque el respaldo y la restauración son dos
trabajos distintos, con fallos distintos. El respaldo falla de forma
visible: el trabajo aparece como fallido y alguien puede verlo. La
restauración falla de forma silenciosa: no se intenta hasta el día en
que hace falta, y ese día ya no hay margen para descubrir el problema.

| Lo que dice el informe | Lo que realmente garantiza |
| ---------------------- | -------------------------- |
| El trabajo de respaldo terminó correctamente | Se creó un punto de recuperación en esa fecha y hora |
| Hay puntos de recuperación de los últimos 30 días | Hay puntos de los días en que el trabajo no falló, dentro de la retención vigente |
| La retención es de 30 días | Los puntos se guardan 30 días; un punto de hace 25 días solo existe si el respaldo de ese día se ejecutó y no se borró antes |
| El almacén tiene eliminación temporal o retención bloqueada | Nadie puede borrar los puntos antes de tiempo, ni por error ni de forma maliciosa |
| La directiva o el plan está asignado al recurso | Ese recurso entra en el plan; no garantiza que el trabajo se ejecute ni que el punto sirva |
| La restauración se hizo una vez y funcionó | Funcionó ese día, con esa directiva y ese punto; no garantiza que funcione hoy |

Ninguna fila de esa tabla es un error del servicio de respaldo. Cada
servicio hace lo que promete: guardar puntos de recuperación según la
directiva o el plan. Lo que no promete es que la recuperación vaya a
funcionar cuando se necesite. Esa parte es responsabilidad de quien
opera los respaldos.

## Las cinco formas en que un respaldo existe y no sirve

### 1. La retención es más corta que la necesidad

Es el fallo más común y el más silencioso, porque nada aparece como
error. El respaldo existe, con su fecha y su hora, y se guarda durante
su retención. El problema aparece cuando lo que hay que recuperar es
más viejo que la retención.

El caso de la comparativa del Día 11: un archivo de hace tres semanas
(21 días) con un almacén cuya retención mínima forzada era de 7 días.
El respaldo estaba ahí, con su fecha y su hora, pero solo guardaba los
últimos 7 días. No se pudo recuperar lo de hace 21 días porque ese
punto ya no existía.

La retención se decide con el RPO y con la necesidad real de
recuperación, no por comodidad. Si el negocio puede pedir algo de hace
tres semanas, la retención tiene que cubrir tres semanas. En la
comparativa, el plan de GCP se crea con 30 días de retención y el
almacén con una retención mínima forzada de 7 días: esos dos números
responden a preguntas distintas — la mínima forzada impide borrar
antes de tiempo, la retención del plan decide cuánto se guarda.

### 2. El trabajo terminó bien, pero el punto no sirve

Un trabajo de respaldo puede terminar como correcto y dejar un punto
de recuperación incompleto o ilegible: un disco que se respaldó a
mitad de una escritura, una base de datos sin vaciar a disco, un
archivo que cambió durante el respaldo. El informe del trabajo no
dice nada de esto: el trabajo terminó, el punto existe.

Por eso la prueba de restauración de la comparativa usa una huella
SHA-256. Se respalda un archivo de control con contenido conocido, se
anota su huella antes del respaldo, se restaura en un lugar aparte y
se compara la huella de lo restaurado con la anotada. Dos archivos con
la misma huella son el mismo archivo. Si las huellas no coinciden, la
restauración falló aunque el trabajo aparezca como correcto.

La consistencia de aplicación es la versión operativa de este punto:
en Azure, las copias consistentes con la aplicación se toman con el
agente y con scripts previos y posteriores; en AWS, según el servicio
protegido; en GCP, con el vaciado de invitados (guest flush) y scripts
previos y posteriores a la instantánea. Un respaldo sin consistencia
de aplicación puede restaurar archivos, pero no una base de datos en
un estado coherente.

### 3. Se respaldó el recurso equivocado

El plan protege lo que se le asignó, no lo que se suponía que
protegería. Una máquina virtual dada de alta con su directiva, un
disco con su horario de instantáneas, un recurso con su etiqueta: si
la asignación está mal, el respaldo es correcto y el dato no está.

Los casos habituales: una máquina virtual nueva sin dar de alta en el
respaldo; un disco añadido a la máquina después de crear el plan; una
etiqueta mal escrita en AWS, donde la selección por etiqueta es lo que
mete los recursos en el plan; una base de datos que vive en un disco
que no entra en el horario de instantáneas de GCP.

La revisión es barata y se hace con los mismos comandos de la
comparativa: listar los puntos de recuperación del recurso y
comprobar que el último punto es de la fecha que se espera. En Azure,
`az backup recoverypoint list` sobre el contenedor de la máquina
virtual; en AWS, `aws backup list-recovery-points-by-resource`; en
GCP, `gcloud compute snapshots list` o los puntos del plan de Backup
and DR. Si el comando no devuelve nada, el recurso no está dado de
alta o el nombre no coincide — y eso hay que saberlo antes del día en
que haga falta.

### 4. La restauración necesita algo que ya no está

Restaurar no es solo leer un punto de recuperación. Hace falta la
cuenta de almacenamiento destino en Azure, el rol y los metadatos en
AWS, el proyecto y la zona en GCP. Y hace falta que quien restaura
tenga los permisos para hacerlo, que la clave de cifrado siga
disponible y que la red aislada donde se restaura exista.

Cada una de esas piezas puede cambiar entre el día del respaldo y el
día de la restauración: un rol retirado, una clave rotada, una cuenta
de almacenamiento eliminada, una suscripción distinta. El punto de
recuperación sigue ahí, intacto, y la restauración no arranca.

Por eso la restauración de prueba se hace completa: no basta con
comprobar que el punto existe; hay que crear el recurso nuevo, entrar
en él y leer el archivo de control. La prueba de la comparativa
termina cuando la huella se compara, no cuando el trabajo de
restauración termina. Y por eso la restauración se hace siempre en
una red aislada y con recursos nuevos: restaurar un respaldo en
producción sin aislarlo puede devolver a producción datos viejos o un
recurso con el mismo nombre que el original.

### 5. La restauración funciona, pero tarda demasiado

El RTO — cuánto tiempo se puede tardar en recuperar — no se mide en
la documentación del servicio, se mide en la prueba. Un disco grande,
una máquina virtual con varios discos, una base de datos que hay que
levantar y comprobar: el tiempo desde que se inicia la restauración
hasta que el recurso está usable es el RTO real.

Si ese tiempo supera lo que el negocio admite, el respaldo no protege,
aunque la restauración funcione. La prueba de la comparativa anota el
tiempo de restauración medido junto a la huella, en el registro de la
prueba. Sin ese número, el RTO es una suposición.

## Cómo se comprueba: la prueba, en una frase

Respaldar algo conocido, alterar o borrar el original, restaurarlo en
un lugar aislado con otro nombre y comprobar con la huella SHA-256 que
lo restaurado es exactamente lo que se respaldó, midiendo cuánto
tardó. Los pasos completos, con los comandos de cada nube, están en
la sección "La prueba de restauración documentada" de la comparativa
(`comparativas/respaldos/README.md`); este apunte no los repite, los
usa.

El registro de cada prueba — fecha, recurso, punto de recuperación,
qué se restauró, huella antes y después, resultado, tiempo medido y
limpieza — es lo que convierte una prueba en evidencia. Una prueba sin
registro es una anécdota: nadie puede comprobar después qué se probó
ni cuándo.

## Cada cuánto se comprueba

La prueba se repite de forma periódica — al menos cada trimestre — y
después de cada cambio que pueda afectar a la recuperación:

- Después de cambiar una directiva o un plan: frecuencia, retención,
  almacén o selección de recursos.
- Después de añadir o quitar recursos protegidos: una máquina virtual
  nueva, un disco nuevo, una base de datos nueva.
- Después de cambiar permisos, roles o claves de cifrado.
- Después de un cambio en la red donde se restauraría.

Un respaldo cuya restauración no se ha comprobado se trata como si no
existiera. No porque el respaldo sea inútil, sino porque nadie ha
demostrado que sirva. La regla no cambia entre nubes: en Azure, en
AWS y en GCP, la prueba es la misma y el registro es el mismo.

## Las preguntas antes de confiar en un respaldo

Antes de dar un respaldo por bueno, estas son las preguntas que hay
que poder responder. Si alguna no tiene respuesta, el respaldo es una
promesa, no una garantía.

1. **¿Cuándo se hizo la última restauración de prueba de este recurso?**
   Fecha concreta. "Hace poco" no es una respuesta.
2. **¿Coincidieron las huellas?** La huella SHA-256 del archivo de
   control antes del respaldo y después de la restauración. Si no se
   compararon, la prueba no se hizo.
3. **¿Cuánto tardó?** El tiempo medido de restauración, comparado con
   el RTO que el negocio admite.
4. **¿El punto que se necesitaría existe hoy?** No el último punto: el
   punto de la fecha que se tendría que recuperar. La retención y los
   trabajos fallidos de los días intermedios deciden si existe.
5. **¿Está protegido contra el borrado?** Eliminación temporal en
   Azure, Vault Lock en AWS, retención mínima forzada en GCP. Si un
   borrado puede eliminar los puntos, la retención no protege nada.
6. **¿Hay copia fuera de la región principal?** Al menos una copia en
   otra región, para que un fallo regional no se lleve también la
   recuperación.
7. **¿Los trabajos fallidos generan una alerta que alguien revisa?**
   Un respaldo fallido que nadie ve es igual que no tener respaldo
   (ver módulo 04, Azure Monitor).

## Costo: lo que cuesta no comprobarlo

El gasto de los respaldos no está en el servicio: está en cuánto se
retiene y durante cuánto tiempo. Retener más cuesta más
almacenamiento; retener menos puede dejarte sin la copia que
necesitas. Esa es la tensión real, y se resuelve con el RPO y con la
necesidad de recuperación, no por comodidad.

La prueba también tiene un costo, y hay que controlarlo: cada recurso
restaurado en una prueba se elimina al terminar. Un recurso de prueba
olvidado sigue cobrando. El registro de la prueba incluye la limpieza
por eso: confirmar que los recursos restaurados se eliminaron.

El costo de no comprobarlo es el otro lado de la cuenta. Descubrir el
día del incidente que el punto no existe, que la restauración no
arranca o que tarda más de lo admitido no tiene precio en la
comparativa, porque no es un precio: es el dato perdido y el tiempo
sin servicio.

## Qué este apunte no afirma

La prueba de restauración está documentada con sus pasos y sus
comandos, verificados contra la documentación pública de cada nube.
No se ejecutó contra una suscripción real en esta corrida: las
herramientas `az`, `aws` y `gcloud` no están instaladas en esta
máquina, igual que en los días anteriores de la serie. Por eso no hay
capturas ni salidas de comandos reales: se describe lo que devuelve
cada comando, no un resultado concreto. La primera ejecución real se
hace en un entorno no productivo, siguiendo los pasos de la
comparativa.

## En una frase

Un respaldo es una promesa; una restauración comprobada, con la
huella comparada y el tiempo medido, es la garantía. Hasta que no se
restaura, no se sabe si el respaldo protege algo.
