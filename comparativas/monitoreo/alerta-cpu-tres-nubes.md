# La misma alerta de CPU en las tres nubes

La misma alerta — CPU promedio por encima del 80% durante 5 minutos —
escrita en Azure, en AWS y en Google Cloud, lado a lado. La regla no
cambia: lo que cambia es el nombre del servicio, el nombre de la
métrica y el canal por el que llega el aviso. Quien opera monitoreo en
una nube reconoce la misma alerta en las otras dos: solo hay que saber
dónde va cada dato.

Es la referencia rápida de la comparativa de monitoreo del Día 13
(`comparativas/monitoreo/README.md`), donde está el ciclo completo de
monitoreo y alertas en cada nube — registros, consulta de métricas,
línea base de seis reglas y costo. Aquí va solo lo necesario para
crear la alerta, comprobarla y saber qué sustituir.

## En 30 segundos

Tres comandos crean la misma alerta en tres nubes: en Azure, una regla
de alerta de métricas sobre `Percentage CPU`; en AWS, una alarma de
CloudWatch sobre `CPUUtilization`; en GCP, una política de alertas
sobre la utilización de CPU de Compute Engine. En las tres, el umbral
es el 80% de CPU promedio y la ventana es de 5 minutos, y en las tres
el aviso llega a un canal con destinatarios verificados — grupo de
acción, tema de SNS o canal de notificación. Copia el bloque de tu
nube, sustituye los valores entre `< >` por los tuyos y comprueba
después que la alerta quedó activa y que el canal entrega.

## Cómo leer este documento

- **Empieza por la tabla** (`La alerta, lado a lado`): una fila por
  decisión — qué métrica, qué umbral, qué ventana y por dónde llega
  el aviso — en las tres nubes a la vez.
- **Copia el bloque de tu nube** (Azure, AWS o GCP): cada bloque trae
  tres pasos en orden — crear el canal de aviso, crear la alerta y
  comprobar que quedó activa — y una nota con lo que hay que revisar
  después.
- **Los valores entre `< >` son marcadores**: sustitúyelos por tus
  nombres reales (grupo de recursos, máquina virtual, instancia,
  región, correo). Nada de lo que aparece entre `< >` es un valor real.

## La alerta, lado a lado

| Aspecto | Azure Monitor | Amazon CloudWatch | Google Cloud Monitoring |
| ------- | ------------- | ----------------- | ----------------------- |
| Regla | Regla de alerta de métricas | Alarma de CloudWatch | Política de alertas |
| Métrica | `Percentage CPU` de la máquina virtual | `CPUUtilization` del espacio `AWS/EC2` | `compute.googleapis.com/instance/cpu/utilization` del recurso `gce_instance` |
| Umbral | Promedio mayor a 80% | Promedio mayor a 80 | Promedio mayor a 0.8 (la utilización se escribe como fracción de 0 a 1) |
| Ventana | 5 minutos (`--window-size 5m`) | 1 periodo de 5 minutos (`--period 300`, `--evaluation-periods 1`) | Duración de 300 segundos, con alineación cada 60 segundos |
| Revisión | Cada minuto (`--evaluation-frequency 1m`) | Cada periodo de 5 minutos | Cada 60 segundos |
| Severidad | 2 (la severidad decide quién se despierta) | CloudWatch no usa severidad: el estado es `OK`, `ALARM` o `INSUFFICIENT_DATA` | La política no lleva severidad: el aviso lo define la condición y el canal |
| Canal de aviso | Grupo de acción, con correo | Tema de SNS, con correo suscrito y confirmado | Canal de notificación, con correo |
| Recurso vigilado | Máquina virtual, por su identificador (`<id-vm>`) | Instancia EC2, por `InstanceId` (`<id-de-instancia>`) | Instancia de Compute Engine, por `instance_id` (`<id-de-instancia>`) |
| Sesión | `az login` | `aws configure sso` | `gcloud auth login` |

La ventana es la misma en las tres nubes aunque se escriba distinto:
en Azure es el tamaño de ventana de 5 minutos, en AWS es un periodo
de evaluación de 300 segundos y en GCP es una duración de 300
segundos. En los tres casos, un pico aislado de 30 segundos no dispara
la alerta; una CPU sostenida por encima del 80% durante 5 minutos, sí.

## Azure Monitor

La alerta es la misma del módulo 04 de este repositorio
(`04-azure-monitor/monitor-alerts.sh`, comando `setup`), con el mismo
umbral (80%), la misma ventana (5 minutos) y la misma severidad (2).
El identificador de la máquina (`<id-vm>`) se obtiene con
`az vm show -g "<grupo-de-recursos>" -n "<vm>" --query id -o tsv`.

```bash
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

# Comprobar: la regla quedó habilitada
az monitor metrics alert list -g "<grupo-de-recursos>" \
  --query "[].{Regla:name, Severidad:severity, Habilitada:enabled}" -o table
```

Después de ejecutar: comprueba que la regla aparece habilitada y que
el grupo de acción tiene la dirección correcta. Una dirección mal
escrita es una alerta que se dispara y nadie ve.

## Amazon CloudWatch

La alarma compara la métrica `CPUUtilization` de la instancia contra
el umbral 80 durante un periodo de evaluación de 300 segundos. La
alarma no avisa directamente a un correo: publica en un tema de SNS y
el tema entrega el mensaje a sus suscriptores. El ARN del tema
(`<arn-del-tema>`) es el que devuelve `aws sns create-topic` al crear
el tema.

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

# Comprobar: estado de la alarma
aws cloudwatch describe-alarms --alarm-names "alerta-cpu-<instancia>" \
  --query 'MetricAlarms[].{Alarma:AlarmName, Estado:StateValue, Umbral:Threshold}' \
  --output table
```

Después de ejecutar: comprueba que la suscripción de SNS quedó
confirmada — una suscripción pendiente no entrega avisos — y que la
alarma está en estado `OK`. El estado `INSUFFICIENT_DATA` significa
que todavía no hay datos suficientes para evaluarla, no que la alarma
esté rota: aparece en las instancias que acaban de crearse.

## Google Cloud Monitoring

La política se define en el archivo `politica-alerta.json` (nombre,
condición de umbral, duración, periodo de alineación y canales) y se
crea desde ese archivo. La utilización de CPU de Compute Engine es una
fracción de 0 a 1, así que el umbral del 80% se escribe `0.8`. El
comando de políticas usa el componente alfa de `gcloud`: si no está
instalado, se añade con `gcloud components install alpha`.

```bash
# Crear el canal de notificación por correo
gcloud monitoring channels create \
  --display-name="Avisos de operaciones" \
  --type=email \
  --channel-labels=email_address="<correo>"

# Crear la política de alerta de CPU desde un archivo JSON
gcloud alpha monitoring policies create \
  --policy-from-file=politica-alerta.json

# Comprobar: políticas de alerta del proyecto
gcloud alpha monitoring policies list \
  --format="table(displayName, enabled)"
```

El archivo `politica-alerta.json`, el mismo de la comparativa del Día
13, define la política con su condición:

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
cumplirse. Después de ejecutar: comprueba que la política aparece
habilitada en el listado y que el canal de notificación existe y está
verificado. Una política con un canal que no entrega es una alerta que
se dispara y nadie ve.

## Qué cambia y qué no

- **No cambia:** el umbral (80% de CPU promedio), la ventana (5
  minutos), la comprobación después de crear y la regla de fondo —
  toda alerta tiene un destinatario verificado antes de activarse.
- **Cambia el nombre de la métrica:** `Percentage CPU` en Azure,
  `CPUUtilization` en AWS y la utilización como fracción de 0 a 1 en
  GCP. Es el mismo dato — cuánto de la CPU está en uso — con tres
  nombres.
- **Cambia el nombre del canal de aviso:** grupo de acción en Azure,
  tema de SNS en AWS y canal de notificación en GCP. En los tres, el
  canal se crea antes que la alerta y se verifica antes de confiar en
  ella.
- **Cambia cómo se escribe el umbral:** 80 en Azure y en AWS, 0.8 en
  GCP. Es el mismo 80%, escrito como porcentaje en dos nubes y como
  fracción en la tercera.
- **La alerta forma parte del sistema, no de la consola:** cuando un
  servicio cambia de nube, su alerta cambia con él. Una alerta que se
  queda en la nube vieja vigila un recurso que ya no existe, y el
  recurso nuevo queda sin aviso. Por eso la misma alerta se escribe en
  las tres nubes: para que el traslado sea copiar la regla, no
  reescribirla desde cero.
- **La severidad solo existe en Azure:** en AWS y en GCP no hay
  severidad en la alarma o en la política; lo que decide quién se
  despierta es el canal al que avisa y el estado que muestra. Si una
  alerta debe despertar a alguien, el canal tiene que ser el del equipo
  de guardia, en cualquiera de las tres nubes.

## Antes de ejecutar

- Sustituye todos los valores entre `< >` por tus nombres reales.
  Nada de lo que aparece entre `< >` es un valor real.
- Los comandos usan la sesión de `az login`, `aws configure sso` o
  `gcloud auth login`; no guardan secretos ni llevan credenciales,
  claves ni tokens en este documento.
- Valida cada comando en un entorno no productivo antes de ejecutarlo
  en producción, y revísalo con el proceso de control de cambios que
  aplique en tu organización.
- En AWS, confirma la suscripción de SNS antes de dar la alarma por
  creada. En GCP, anota el identificador del canal que devuelve el
  comando de creación y ponlo en `politica-alerta.json` antes de crear
  la política.

## Alcance de este documento

Esta referencia está verificada contra la documentación pública de
cada nube y contra la comparativa del Día 13, de la que toma los tres
bloques sin cambiar ningún valor: mismo umbral, misma ventana y mismos
comandos. El comando de Azure es el mismo del módulo 04 de este
repositorio, donde está verificado. No se ejecutó contra una
suscripción real en esta corrida: las herramientas `az`, `aws` y
`gcloud` no están instaladas en esta máquina, igual que en los días
anteriores de la serie. Por eso no hay capturas ni salidas de comandos
reales: se describe lo que devuelve cada comando, no un resultado
concreto. La primera ejecución real se hace en un entorno no
productivo, siguiendo los pasos de arriba. Para el ciclo completo —
registros, consulta de métricas y la línea base de seis reglas —, la
comparativa del Día 13 (`comparativas/monitoreo/README.md`).
