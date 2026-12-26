# Comparativa — Monitoreo en tres nubes: Azure Monitor, Amazon CloudWatch y Google Cloud Monitoring

Un sistema sin monitoreo solo se conoce cuando falla: la primera noticia
llega con la queja de un usuario, no con un aviso del sistema. Las tres
nubes responden a las mismas preguntas — qué se mide, cuándo se avisa,
a quién se avisa y dónde quedan los registros para investigar después —
con servicios distintos que comparten la misma estructura: métricas que
se recogen solas, reglas de alerta con umbral y ventana de evaluación,
un canal de aviso con destinatarios verificados y un almacén de
registros donde se consulta lo que pasó. Esta comparativa explica cada
modelo con los comandos que permiten comprobarlo en cada nube, y cierra
con la misma alerta de CPU configurada en las tres, que el Día 14
recoge como referencia rápida lado a lado.

Forma parte de la Fase 2 del portafolio: el mismo concepto — monitoreo y
alertas — aplicado en las tres nubes. El módulo 04 de este repositorio
(`04-azure-monitor/`) cubre las alertas de CPU, los grupos de acción y
la consulta de métricas en Azure; aquí el foco es el modelo de cada
nube y cómo se traslada de una a otra. La comparativa de respaldos del
Día 11 (`comparativas/respaldos/`) ya remite a este módulo: un trabajo
de respaldo fallido que nadie ve es igual que no tener respaldo.

## En 30 segundos

Esta comparativa explica cómo se monitorea y se alerta en Azure, AWS y
Google Cloud, con los comandos de cada nube. El modelo es el mismo en
las tres: las métricas de plataforma se recogen sin agente, una regla
de alerta compara la métrica contra un umbral durante una ventana de
evaluación, el aviso llega a un canal con destinatarios verificados y
los registros quedan centralizados para investigar lo que pasó. Incluye
el ciclo completo en cada nube — crear el canal de aviso, crear la
alerta de CPU, listar las alertas activas y consultar métricas y
registros — y una línea base de seis reglas que valen igual en las
tres. Está pensada para quien opera infraestructura y necesita trasladar
su monitoreo de una nube a otra sin reescribirlo.

## Cómo leer este documento

- **Empieza por la tabla de un vistazo** (`Las tres nubes de un
  vistazo`): una fila por decisión — qué servicio, qué métricas, qué
  registros, qué alerta y cómo se avisa.
- **Lee la sección de tu nube** (Azure, AWS o GCP): cada una explica
  su modelo en tres puntos y luego muestra el ciclo completo con
  comandos — crear el canal de aviso, crear la alerta de CPU, listar
  las alertas y consultar métricas y registros.
- **Cierra con la línea base** (`La misma línea base en las tres
  nubes`): seis reglas que valen igual en Azure, AWS y GCP. Si
  vienes de otra nube, esa sección es el puente.
- **Los valores entre `< >` son marcadores**: sustitúyelos por tus
  nombres reales (grupo de recursos, máquina virtual, instancia,
  región, correo). Nada de lo que aparece entre `< >` es un valor real.

## Términos clave

Los términos se usan en todo el documento con el mismo significado.
Si un término te suena distinto en tu nube, la tabla de un vistazo
muestra su equivalente en cada una.

| Término | Qué significa aquí |
| ------- | ------------------ |
| **Métrica** | Un valor numérico medido en el tiempo: porcentaje de CPU, memoria usada, disco libre, peticiones por segundo. Las métricas de plataforma las recoge la nube sin instalar nada. |
| **Dimensión** | El atributo que identifica de qué recurso es una métrica: nombre de la máquina virtual, identificador de instancia, región. Es lo que permite filtrar una métrica por recurso. |
| **Regla de alerta** | La definición de cuándo avisar: qué métrica, qué umbral, durante cuánto tiempo (ventana de evaluación) y con qué severidad. |
| **Ventana de evaluación** | El tiempo durante el que la métrica debe mantenerse por encima del umbral para que se dispare la alerta. Una ventana de 5 minutos ignora un pico aislado de 30 segundos. |
| **Periodo de evaluación** | Cada cuánto se revisa la métrica contra el umbral. En Azure se llama frecuencia de evaluación; en AWS, periodo; en GCP, periodo de alineación. |
| **Canal de aviso** | A dónde llega el aviso cuando se dispara una alerta: correo, SMS, webhook, sistema de tickets. En Azure se llama grupo de acción; en AWS, tema de SNS; en GCP, canal de notificación. |
| **Severidad** | La importancia de la alerta: crítica, error, advertencia o informativa. La severidad decide quién se despierta y quién lo ve al día siguiente. |
| **Registro** (*log*) | Una línea de texto con fecha y hora que describe un suceso: un error de aplicación, un inicio de sesión, un cambio de configuración. Los registros se consultan después del hecho, para investigar. |
| **Almacén de registros** | Donde se centralizan los registros de varios recursos para consultarlos juntos. En Azure es el área de trabajo de Log Analytics; en AWS, el grupo de registros de CloudWatch Logs; en GCP, el depósito de registros de Cloud Logging. |
| **Métrica basada en registros** | Una métrica que se construye contando líneas de registro que coinciden con un patrón (por ejemplo, cuántas veces apareció "ERROR" en la última hora). Convierte un error escrito en el registro en algo que puede disparar una alerta. |
| **Alerta por ausencia** | Una alerta que se dispara cuando dejan de llegar datos: la métrica no sube ni baja, simplemente desaparece. Es la que avisa cuando un agente se detuvo o un servicio dejó de informar. |
| **Panel** (*dashboard*) | Una vista con varias métricas juntas — CPU, memoria, disco, peticiones — para ver el estado de un sistema de un vistazo, sin abrir cada recurso. |
| **Retención** | Cuánto tiempo se guardan las métricas y los registros antes de eliminarse. Retener más cuesta más almacenamiento; retener menos puede dejarte sin los registros del incidente que necesitas investigar. |

## Las tres nubes de un vistazo

| Aspecto | Azure Monitor | Amazon CloudWatch | Google Cloud Monitoring |
| ------- | ------------- | ----------------- | ----------------------- |
| Servicio | Azure Monitor, con métricas de plataforma, registros en Log Analytics y Application Insights para aplicaciones | Amazon CloudWatch, con métricas, alarmas, registros (CloudWatch Logs) y paneles | Google Cloud Monitoring, con series temporales, políticas de alerta, Cloud Logging y paneles |
| Métricas | Métricas de plataforma por recurso (por ejemplo, `Percentage CPU` en una máquina virtual), sin agente; métricas personalizadas con el agente de Azure Monitor | Métricas por espacio de nombres (por ejemplo, `AWS/EC2` con `CPUUtilization`), con dimensiones por recurso | Series temporales por tipo de recurso y tipo de métrica (por ejemplo, `compute.googleapis.com/instance/cpu/utilization` en `gce_instance`) |
| Registros | Área de trabajo de Log Analytics, con consultas en KQL; los registros de plataforma llegan con la configuración de diagnóstico | CloudWatch Logs: grupos y flujos de registros, filtros de métricas y consultas con Logs Insights | Cloud Logging: depósitos de registros con retención configurable, consultas en el explorador de registros y métricas basadas en registros |
| Alerta | Regla de alerta de métricas o de registros, con umbral, ventana y frecuencia de evaluación, y severidad | Alarma de CloudWatch, con umbral, periodo, periodos de evaluación y acciones (tema de SNS) | Política de alertas, con condición de umbral o de ausencia, duración, periodo de alineación y canales de notificación |
| Aviso | Grupo de acción: correo, SMS, webhook, llamada de voz o sistema de tickets | Tema de SNS: correo, SMS, función Lambda o cola, suscrito por quien debe recibir el aviso | Canal de notificación: correo, SMS, PagerDuty, Slack o webhook |
| Agente | Agente de Azure Monitor, para métricas y registros del sistema operativo invitado y de aplicaciones | Agente de CloudWatch (unificado), para métricas y registros del sistema operativo invitado | Agente de operaciones de Google Cloud, para métricas y registros del sistema operativo invitado |
| Disponibilidad | Comprobaciones de disponibilidad de Application Insights, que consultan un punto de conexión a intervalos regulares | Comprobación de estado de Route 53, que vigila un punto de conexión y puede disparar acciones | Comprobación de tiempo de actividad (*uptime check*), que consulta una URL o un puerto a intervalos regulares |
| Panel | Panel de Azure (Azure Dashboard) y libros de Azure Monitor | Panel de CloudWatch, con widgets de métricas, registros y alarmas | Panel de Cloud Monitoring, con widgets de series temporales y registros |
| Retención | Las métricas de plataforma se retienen 93 días; los registros, según la retención del área de trabajo (30 días por omisión, ampliable) | Las métricas se retienen 15 meses, con menos detalle al envejecer; los registros, según la retención del grupo (sin vencimiento por omisión, configurable) | Las métricas se retienen 24 meses; los registros, según la retención del depósito (30 días por omisión, ampliable) |

## Azure Monitor

Azure Monitor recoge las métricas de plataforma de cada recurso sin
instalar nada: la CPU, la memoria o el disco de una máquina virtual ya
están medidos. Los registros van a un área de trabajo de Log Analytics,
donde se consultan con KQL, el lenguaje de consultas de Azure. La
configuración de diagnóstico decide qué registros de plataforma se
envían al área de trabajo: sin ella, los registros de un recurso no
llegan a ningún sitio central. Las reglas de alerta comparan una métrica
o el resultado de una consulta contra un umbral durante una ventana de
evaluación; cuando se dispara, avisa al grupo de acción.

Tres controles distinguen el modelo:

- **Umbral con ventana, no con un pico:** la regla pide que la CPU
  supere el 80% de promedio durante 5 minutos, revisada cada minuto.
  Un pico aislado de 30 segundos no despierta a nadie; una CPU
  sostenida al 100% sí avisa, y avisa una sola vez por incidente.
- **Grupo de acción con destinatarios verificados:** el aviso llega a
  las direcciones del grupo de acción. Una dirección mal escrita o una
  suscripción sin confirmar es una alerta que se dispara y nadie ve:
  el grupo se verifica antes de poner la regla en producción.
- **Registros centralizados con consulta:** el área de trabajo reúne
  los registros de varios recursos y KQL permite preguntar qué pasó
  en las últimas horas, por máquina, por severidad o por mensaje. La
  alerta dice que algo pasó; el registro dice qué fue.

Los comandos siguientes cubren el ciclo completo en Azure, en orden:
crear el área de trabajo de registros, enviar a ella los registros de
plataforma de una máquina virtual, crear el grupo de acción y la regla
de alerta de CPU, listar las reglas y las alertas activas, y consultar
métricas y registros. Los comandos de alerta y de métricas son los
mismos del módulo 04 (`04-azure-monitor/monitor-alerts.sh`), donde
están verificados. La métrica `Percentage CPU` es el porcentaje de CPU
de la máquina virtual; el identificador de la máquina (`<id-vm>`) se
obtiene con `az vm show -g "<grupo-de-recursos>" -n "<vm>" --query id
-o tsv`.

```bash
# Crear el área de trabajo de Log Analytics (retención de 30 días por omisión)
az monitor log-analytics workspace create \
  -g "<grupo-de-recursos>" -n "<area-de-trabajo>" \
  --location "<region>" --output none

# Enviar los registros de plataforma de una máquina virtual al área de trabajo
az monitor diagnostic-settings create \
  --name "diagnostico-<vm>" \
  --resource "<id-vm>" \
  --workspace "<area-de-trabajo>" \
  --logs '[{"category":"Audit","enabled":true}]' \
  --metrics '[{"category":"AllMetrics","enabled":true}]'

# Crear el grupo de acción (a quién se avisa)
az monitor action-group create \
  -g "<grupo-de-recursos>" -n "ag-<vm>-cpu" \
  --short-name "<vm-corto>" \
  --email-receiver "equipo" "<correo>"

# Crear la regla de alerta: CPU promedio mayor a 80% durante 5 minutos, severidad 2
az monitor metrics alert create \
  -g "<grupo-de-recursos>" -n "alerta-cpu-<vm>" \
  --scopes "<id-vm>" \
  --condition "avg Percentage CPU > 80" \
  --window-size 5m \
  --evaluation-frequency 1m \
  --severity 2 \
  --action "ag-<vm>-cpu" \
  --description "CPU promedio mayor a 80% durante 5 minutos en <vm>"

# Reglas de alerta de métricas del grupo de recursos
az monitor metrics alert list -g "<grupo-de-recursos>" \
  --query "[].{Regla:name, Severidad:severity, Habilitada:enabled}" -o table

# Alertas activas recientes (registro de actividad del grupo de recursos)
az monitor activity-log list -g "<grupo-de-recursos>" --max-events 20 \
  --query "[].{Hora:eventTimestamp, Nivel:level, Estado:status.value, Descripcion:description}" -o table

# Promedio de CPU de una máquina virtual en las últimas 6 horas
az monitor metrics list \
  --resource "<id-vm>" \
  --metric "Percentage CPU" \
  --interval PT1H \
  --aggregation Average \
  --start-time "<fecha-hora-inicio-utc>" \
  --query "value[0].timeseries[0].data[].{Hora:timeStamp, CPU_promedio:average}" \
  -o table

# Consultar los registros: latidos por máquina en las últimas 6 horas (KQL)
az monitor log-analytics query \
  -w "<area-de-trabajo>" \
  --analytics-query "Heartbeat | summarize count() by Computer | sort by count_ desc" \
  --timespan PT6H
```

Después de ejecutar: comprueba que la regla quedó habilitada —
`az monitor metrics alert list` muestra el estado de cada regla — y
que el grupo de acción tiene los destinatarios correctos, porque un
grupo con una dirección mal escrita no avisa a nadie. La consulta KQL
devuelve una fila por máquina con su número de latidos: una máquina sin
filas en las últimas 6 horas no está enviando registros, y eso también
es un aviso — de que el agente se detuvo o la máquina está apagada. La
alerta de CPU es la misma del módulo 04, con el mismo umbral (80%),
ventana (5 minutos) y severidad (2): el Día 14 la recoge junto a la de
AWS y la de GCP, lado a lado.

## Amazon CloudWatch

CloudWatch organiza las métricas por espacio de nombres: cada servicio
de AWS publica sus métricas en el suyo (`AWS/EC2` para las instancias,
`AWS/RDS` para las bases de datos), y cada métrica lleva dimensiones
que identifican el recurso, como el identificador de instancia. Una
alarma compara una métrica contra un umbral durante un número de
periodos de evaluación; cuando se dispara, ejecuta sus acciones, que
normalmente son publicar en un tema de SNS al que están suscritos los
destinatarios. Los registros viven en CloudWatch Logs, en grupos y
flujos, y se consultan con filtros o con Logs Insights.

Tres puntos del modelo:

- **Periodos de evaluación contra el pico aislado:** la alarma pide
  que la CPU supere el 80% durante 1 periodo de 5 minutos. Un pico de
  un minuto no dispara la alarma; una CPU sostenida sí. El número de
  periodos se ajusta a la línea base real de cada instancia antes de
  poner la alarma en producción.
- **SNS como único canal de aviso:** la alarma no avisa directamente a
  un correo: publica en un tema de SNS y el tema entrega el mensaje a
  sus suscriptores. Cada suscripción de correo debe confirmarse
  (el destinatario recibe un mensaje de confirmación y debe aceptarlo)
  antes de que lleguen los avisos.
- **Filtros de métricas sobre registros:** un patrón en los registros
  (por ejemplo, la palabra `ERROR`) se convierte en una métrica que
  cuenta cuántas veces apareció, y esa métrica puede disparar una
  alarma igual que la CPU. Así un error escrito en el registro avisa
  sin que nadie tenga que leer los registros.

Los comandos siguientes cubren el ciclo completo en AWS, en orden:
crear el tema de SNS y suscribir el correo del equipo, crear la alarma
de CPU, listar las alarmas y las que están en estado de alarma,
consultar la métrica, listar los grupos de registros, crear un filtro
de métricas sobre errores y consultar los registros con Logs Insights.
Las horas de inicio y fin de las consultas van en formato ISO 8601 UTC
o en segundos de época (Unix); el ejemplo de Logs Insights usa segundos
de época. La suscripción de correo queda pendiente hasta que el
destinatario confirma el mensaje que recibe de SNS.

```bash
# Crear el tema de SNS para los avisos
aws sns create-topic --name "<tema>"

# Suscribir el correo del equipo al tema (requiere confirmación del destinatario)
aws sns subscribe --topic-arn "<arn-del-tema>" \
  --protocol email --notification-endpoint "<correo>"

# Crear la alarma: CPU promedio mayor a 80% durante 1 periodo de 5 minutos
aws cloudwatch put-metric-alarm \
  --alarm-name "alerta-cpu-<instancia>" \
  --namespace AWS/EC2 \
  --metric-name CPUUtilization \
  --dimensions Name=InstanceId,Value=<id-de-instancia> \
  --statistic Average --period 300 --threshold 80 \
  --comparison-operator GreaterThanThreshold \
  --evaluation-periods 1 \
  --alarm-actions "<arn-del-tema>" \
  --unit Percent

# Estado de la alarma
aws cloudwatch describe-alarms --alarm-names "alerta-cpu-<instancia>" \
  --query 'MetricAlarms[].{Alarma:AlarmName, Estado:StateValue, Umbral:Threshold}' \
  --output table

# Alarmas que están disparadas ahora mismo
aws cloudwatch describe-alarms --state-value ALARM \
  --query 'MetricAlarms[].{Alarma:AlarmName, Espacio:Namespace, Metrica:MetricName}' \
  --output table

# Promedio de CPU de una instancia en las últimas 6 horas (intervalos de 1 hora)
aws cloudwatch get-metric-statistics \
  --namespace AWS/EC2 --metric-name CPUUtilization \
  --dimensions Name=InstanceId,Value=<id-de-instancia> \
  --start-time "<fecha-hora-inicio-utc>" --end-time "<fecha-hora-fin-utc>" \
  --period 3600 --statistics Average \
  --query 'Datapoints[].{Hora:Timestamp, CPU_promedio:Average}' --output table

# Grupos de registros de CloudWatch Logs
aws logs describe-log-groups --log-group-name-prefix "/aws/ec2" \
  --query 'logGroups[].{Grupo:logGroupName, Retencion:retentionInDays}' \
  --output table

# Filtro de métricas: contar las líneas con ERROR en un grupo de registros
aws logs put-metric-filter \
  --log-group-name "<grupo-de-registros>" \
  --filter-name "errores-<aplicacion>" \
  --filter-pattern "ERROR" \
  --metric-transformations metricName="Errores<aplicacion>",metricNamespace="<espacio>",metricValue=1

# Últimas líneas con ERROR en un grupo de registros
aws logs filter-log-events --log-group-name "<grupo-de-registros>" \
  --filter-pattern "ERROR" --limit 20 \
  --query 'events[].{Hora:timestamp, Mensaje:message}' --output table

# Consulta con Logs Insights: los 20 errores más recientes
aws logs start-query --log-group-name "<grupo-de-registros>" \
  --start-time <inicio-epoca> --end-time <fin-epoca> \
  --query-string 'fields @timestamp, @message | filter @message like /ERROR/ | sort @timestamp desc | limit 20'

# Resultado de la consulta de Logs Insights
aws logs get-query-results --query-id "<id-de-consulta>"
```

Después de ejecutar: comprueba que la suscripción de SNS quedó
confirmada — una suscripción pendiente no entrega avisos — y que la
alarma está en estado `OK` y no en `INSUFFICIENT_DATA`, que es lo que
muestra cuando todavía no hay datos suficientes para evaluarla. El
filtro de métricas crea la métrica `Errores<aplicacion>` en el espacio
indicado; una alarma sobre esa métrica avisa cuando los errores
superan un umbral, igual que la alarma de CPU. La alarma de CPU es la
misma que en Azure y en GCP — 80% durante 5 minutos — con la única
diferencia del nombre de la métrica (`CPUUtilization` frente a
`Percentage CPU`) y del canal de aviso (SNS frente a grupo de acción):
el Día 14 las recoge lado a lado.

## Google Cloud Monitoring

Cloud Monitoring trabaja con series temporales: cada métrica tiene un
tipo de recurso (por ejemplo, `gce_instance`) y un tipo de métrica
(por ejemplo, `compute.googleapis.com/instance/cpu/utilization`), y
cada punto lleva etiquetas que identifican la instancia y la zona. Una
política de alertas define una o varias condiciones — de umbral o de
ausencia — con su duración y su periodo de alineación, y avisa a los
canales de notificación indicados. Los registros viven en Cloud
Logging, en depósitos con retención configurable, y una métrica basada
en registros convierte un patrón del registro en una métrica que puede
disparar una alerta.

Tres puntos del modelo:

- **Alerta por ausencia, no solo por umbral:** además de avisar cuando
  la CPU supera el 80%, una política puede avisar cuando dejan de
  llegar datos de una instancia durante 10 minutos. Es la alerta que
  cubre el caso que el umbral no ve: el agente detenido, la instancia
  apagada o la aplicación que dejó de informar.
- **Canales de notificación verificados antes de activar:** el canal de
  correo debe existir y estar verificado antes de asociarlo a la
  política. Una política con un canal que no entrega es una alerta que
  se dispara y nadie ve.
- **Métricas basadas en registros:** un patrón en Cloud Logging
  (por ejemplo, `severity>=ERROR`) se convierte en una métrica que
  cuenta las coincidencias, y esa métrica dispara una alerta igual que
  la CPU. Es el mismo mecanismo que el filtro de métricas de AWS, con
  otro nombre.

Los comandos siguientes cubren el ciclo completo en GCP, en orden:
crear el canal de notificación por correo, crear la política de alerta
de CPU desde un archivo JSON, listar las políticas y los canales,
consultar la serie temporal de CPU, crear una métrica basada en
registros, leer los registros recientes y crear una comprobación de
tiempo de actividad. La política se define en el archivo
`politica-alerta.json` (nombre, condición de umbral, duración,
periodo de alineación y canales); crea ese archivo antes de ejecutar el
comando que lo usa. La utilización de CPU de Compute Engine es una
fracción de 0 a 1, así que el umbral del 80% se escribe `0.8`. El
comando de políticas usa el componente alfa de `gcloud`: si no está
instalado, se añade con `gcloud components install alpha`.

```bash
# Crear el canal de notificación por correo
gcloud monitoring channels create \
  --display-name="Avisos de operaciones" \
  --type=email \
  --channel-labels=email_address="<correo>"

# Canales de notificación del proyecto
gcloud monitoring channels list \
  --format="table(displayName, type, enabled)"

# Crear la política de alerta de CPU desde un archivo JSON
gcloud alpha monitoring policies create \
  --policy-from-file=politica-alerta.json

# Políticas de alerta del proyecto
gcloud alpha monitoring policies list \
  --format="table(displayName, enabled)"

# Serie temporal de CPU de una instancia (utilización, fracción de 0 a 1)
gcloud monitoring time-series list \
  --filter='metric.type="compute.googleapis.com/instance/cpu/utilization" AND resource.labels.instance_id="<id-de-instancia>"' \
  --interval-start="<fecha-hora-inicio-utc>" \
  --interval-end="<fecha-hora-fin-utc>" \
  --format="table(metric.labels.instance_name, points.value.doubleValue)"

# Métrica basada en registros: contar los errores de una aplicación
gcloud logging metrics create "errores-<aplicacion>" \
  --description="Errores de <aplicacion> en Cloud Logging" \
  --log-filter='resource.type="gce_instance" AND severity>=ERROR AND textPayload:"<aplicacion>"'

# Últimos registros de error de una instancia
gcloud logging read 'resource.type="gce_instance" AND severity>=ERROR' \
  --limit=20 --format="table(timestamp, resource.labels.instance_id, textPayload)"

# Comprobación de tiempo de actividad de un servicio web (cada 60 segundos)
gcloud monitoring uptime-checks create https \
  --resource-type=uptime-url \
  --host="<dominio>" --path="/" --port=443 \
  --check-interval=60s --timeout=10s \
  --display-name="Disponibilidad de <servicio>"
```

El archivo `politica-alerta.json` define la política con su condición:
nombre, condición de umbral sobre la utilización de CPU de Compute
Engine, comparación mayor que `0.8`, duración de 300 segundos y periodo
de alineación de 60 segundos con promedio por serie, combinador `OR` y
los canales de notificación del proyecto.

```json
{
  "displayName": "CPU alta en instancia",
  "conditions": [
    {
      "displayName": "CPU mayor a 80%",
      "conditionThreshold": {
        "filter": "resource.type=\"gce_instance\" AND metric.type=\"compute.googleapis.com/instance/cpu/utilization\"",
        "comparison": "COMPARISON_GT",
        "thresholdValue": 0.8,
        "duration": "300s",
        "aggregations": [
          {
            "alignmentPeriod": "60s",
            "perSeriesAligner": "ALIGN_MEAN"
          }
        ]
      }
    }
  ],
  "combiner": "OR",
  "notificationChannels": [
    "projects/<id-del-proyecto>/notificationChannels/<id-del-canal>"
  ],
  "alertStrategy": {
    "autoClose": "1800s"
  }
}
```

El identificador del canal (`<id-del-canal>`) es el que devuelve
`gcloud monitoring channels create` al crear el canal; sustitúyelo en
el archivo antes de crear la política. La política se cierra sola a los
30 minutos (`autoClose` de 1800 segundos) si la condición deja de
cumplirse. La comprobación de tiempo de actividad avisa cuando el
servicio deja de responder, aunque la CPU de la instancia esté bien:
mide disponibilidad desde fuera, no desde dentro. La alerta de CPU es
la misma que en Azure y en AWS — 80% durante 5 minutos — con la única
diferencia del nombre de la métrica (utilización como fracción de 0 a
1) y del canal de aviso: el Día 14 las recoge lado a lado.

## La misma línea base en las tres nubes

El modelo es portable porque la línea base no depende de la consola. Es
la misma en Azure Monitor, en Amazon CloudWatch y en Google Cloud
Monitoring:

1. **Umbral con ventana, no con un pico:** cada alerta pide que la
   métrica se mantenga por encima del umbral durante una ventana de
   evaluación (5 minutos para la CPU, en las tres nubes). Un pico
   aislado no despierta a nadie; una condición sostenida sí avisa.
2. **Toda alerta tiene un destinatario verificado:** el canal de aviso
   — grupo de acción, tema de SNS o canal de notificación — existe y
   está verificado antes de activar la alerta. Una alerta sin
   destinatario verificado es una alerta que nadie ve.
3. **Toda alerta tiene un responsable:** cada regla, alarma o política
   indica quién la atiende y qué hace cuando llega. Una alerta que
   llega a un correo que nadie lee es igual que no tener alerta.
4. **Los registros quedan centralizados con retención definida:** los
   registros de los recursos van a un almacén central (Log Analytics,
   CloudWatch Logs o Cloud Logging) con una retención fijada por
   escrito, para que el incidente de la semana pasada se pueda
   investigar hoy.
5. **Alerta por ausencia además de por umbral:** además de avisar
   cuando algo sube demasiado, se avisa cuando dejan de llegar datos.
   El silencio también es un síntoma: un agente detenido o una
   instancia apagada no suben la CPU, pero hay que enterarse.
6. **Las alertas se revisan de forma periódica:** una vez al mes se
   revisan las reglas, las alarmas y las políticas — cuáles se
   dispararon, cuáles fueron ruido y cuáles llevan meses sin
   dispararse. Una alerta que siempre es ruido se ignora, y una alerta
   ignorada es peor que no tenerla: da la falsa sensación de estar
   cubierto.

Quien opera monitoreo con esta línea base en Azure la reconoce en AWS
y en GCP: solo cambian los nombres de los servicios.

## Qué se traslada y qué no

- **Se traslada:** el modelo — métrica con umbral y ventana, canal de
  aviso con destinatarios verificados, registros centralizados con
  consulta, métrica basada en registros para convertir errores en
  alertas, y revisión periódica de las alertas. También se traslada la
  forma de auditar: listar las reglas y las alertas activas, y revisar
  las que llevan tiempo sin dispararse.
- **No se traslada:** el nombre de cada servicio ni el lugar de cada
  ajuste. En Azure la alerta vive en Azure Monitor y el aviso en el
  grupo de acción; en AWS, la alarma en CloudWatch y el aviso en el
  tema de SNS; en GCP, la política en Cloud Monitoring y el aviso en
  el canal de notificación. Las consultas de registros también
  cambian de lenguaje: KQL en Azure, Logs Insights en AWS y el
  lenguaje de consulta de Cloud Logging en GCP.
- **La métrica de plataforma no es la métrica de aplicación:** en las
  tres nubes, la CPU, la memoria o el disco de la máquina se miden
  solos; lo que hace la aplicación — peticiones por segundo, errores
  por minuto, tiempo de respuesta — hay que medirlo aparte, con el
  agente o con la instrumentación de la aplicación. Una CPU baja no
  significa que la aplicación responda.

## Cuándo conviene cada modelo

- **Azure Monitor** es el centro cuando la operación ya vive en Azure:
  un solo servicio para las métricas de plataforma, los registros en
  Log Analytics y las alertas con grupos de acción, con KQL para
  investigar lo que pasó.
- **Amazon CloudWatch** es el centro cuando la operación abarca varios
  servicios de AWS: un solo servicio de métricas y alarmas para EC2,
  RDS, Lambda y el resto, con Logs Insights para consultar los
  registros y SNS como canal único de aviso.
- **Google Cloud Monitoring** es el centro cuando la operación usa
  Compute Engine, GKE o Cloud SQL y necesita políticas de alerta con
  condición de ausencia y comprobaciones de tiempo de actividad desde
  fuera, con los registros en Cloud Logging.

En la operación real, casi siempre hay más de una nube: lo que decide
no es qué servicio es mejor en abstracto, sino dónde viven los sistemas
que hay que vigilar. El monitoreo sigue a los sistemas.

## Licencias y costo

- **Azure Monitor:** las métricas de plataforma no se cobran. Se cobra
  la ingesta de registros en Log Analytics, por GB, y la retención por
  encima de los 30 días incluidos. Las reglas de alerta de métricas no
  llevan licencia por usuario.
- **AWS CloudWatch:** se cobra por métrica, por alarma y por GB de
  registros ingeridos y retenidos en CloudWatch Logs. La capa gratuita
  incluye un número de alarmas y de GB de registros al mes; a partir de
  ahí, el gasto crece con la cantidad de métricas y con el volumen de
  registros.
- **GCP Cloud Monitoring:** se cobra por MB de métricas ingeridas por
  encima de la cantidad incluida, y Cloud Logging por GB de registros
  ingeridos, con una cantidad gratuita al mes. La retención de los
  depósitos de registros por encima del plazo incluido también se cobra.

En los tres casos, el gasto no está en el servicio de monitoreo: está
en cuánto se registra y durante cuánto tiempo se guarda. Por eso la
retención se decide con la necesidad de investigación y con el
presupuesto, no por comodidad. Un registro que nadie consulta y se
guarda un año es gasto sin valor; un registro que se borra a los 7 días
y se necesita a los 30 es una investigación imposible. Las cantidades
de la capa gratuita cambian con el tiempo: revísalas en la página de
precios de cada nube antes de fijar la retención.

## Seguridad y control de cambios

- Los comandos de esta comparativa solo leen, crean alertas o consultan
  métricas y registros: no modifican ni borran ningún recurso
  monitoreado. Cualquier cambio en una regla, una alarma o una política
  se hace con un cambio aprobado, después de revisar el informe.
- Sin credenciales, claves ni tokens en este documento. Los comandos
  usan la sesión de `az login`, `aws configure sso` o `gcloud auth
  login`; no guardan secretos.
- Valida cada comando en un entorno no productivo antes de ejecutarlo
  en producción, y revísalo con el proceso de control de cambios que
  aplique en tu organización.
- Los registros pueden contener datos sensibles — direcciones IP,
  nombres de usuario, mensajes de error con datos de clientes. La
  retención y el acceso al almacén de registros se revisan con el mismo
  cuidado que el acceso a los sistemas que generan esos registros.
- El Día 14 (`comparativas/monitoreo/alerta-cpu-tres-nubes.md`)
  recoge la misma alerta de CPU en las tres nubes, lado a lado, como
  referencia rápida.

## Alcance de este documento

Esta comparativa está verificada contra la documentación pública de
cada nube. Los comandos de Azure son los mismos del módulo 04 de este
repositorio, donde están verificados; los de AWS y GCP siguen la
documentación pública de CloudWatch y de Cloud Monitoring. No se
ejecutó contra una suscripción real en esta corrida: las herramientas
`az`, `aws` y `gcloud` no están instaladas en esta máquina, igual que
en los días anteriores de la serie. Por eso no hay capturas ni salidas
de comandos reales: se describe lo que devuelve cada comando, no un
resultado concreto. La primera ejecución real se hace en un entorno no
productivo, siguiendo los pasos de arriba.
