# Comparativa — Costos y redes en tres nubes: Cost Management, Cost Explorer y Billing + VNet, VPC y VPC

La factura de la nube y la red que la sostiene son las dos cosas que
deciden si una migración funciona. El gasto sin control crece en
silencio: un disco sin uso, una máquina sobredimensionada, un servicio
que nadie revisa. Y una red plana, con una sola subred y todo abierto,
deja cada máquina expuesta por igual. Las tres nubes responden a las
mismas preguntas — cuánto cuesta, quién lo paga, qué puede hablar con
qué y por dónde sale a internet — con servicios distintos que comparten
la misma estructura: un servicio que mide el gasto y avisa antes de
pasarse del presupuesto, y una red segmentada donde cada subred tiene
un propósito, un filtro de tráfico y una única salida controlada. Esta
comparativa reúne las dos en una tabla maestra, con los comandos que
permiten comprobar cada modelo en cada nube.

Forma parte de la Fase 2 del portafolio: los mismos conceptos —
costos y redes — aplicados en las tres nubes. El módulo 07 de este
repositorio (`07-finops-costos/`) cubre los presupuestos, los discos
sin usar y las máquinas sobredimensionadas en Azure; el módulo 09
(`09-red-virtual/`) cubre la red virtual segura con sus NSG, Bastion y
VPN. Aquí el foco es el modelo de cada nube y cómo se traslada de una
a otra. La comparativa de monitoreo del Día 13
(`comparativas/monitoreo/`) ya remite a este documento: una alerta de
costo que nadie ve es igual que no tenerla, y una red sin registros de
flujo no deja investigar lo que pasó.

## En 30 segundos

Esta comparativa explica cómo se gobierna el gasto y cómo se segmenta
la red en Azure, AWS y Google Cloud, con los comandos de cada nube. El
modelo es el mismo en las tres: el gasto se consulta agrupado por
servicio, proyecto o etiqueta; un presupuesto avisa al 80% del gasto
real y al 100% del pronosticado; la red se divide en una subred de
aplicación y una de datos; solo la aplicación recibe tráfico de
internet; los datos no salen a internet salvo por una puerta de enlace
administrada; y el tráfico entre redes pasa por un emparejamiento
explícito. Incluye el ciclo completo en cada nube — consultar el gasto,
crear el presupuesto, exportar los costos, crear la red con sus
subredes y filtros, dar salida por NAT y emparejar dos redes — y una
línea base de seis reglas que valen igual en las tres. Está pensada
para quien opera infraestructura y necesita trasladar su gobierno de
costos y su red de una nube a otra sin reescribirlos.

## Cómo leer este documento

- **Empieza por la tabla maestra** (`La tabla comparativa maestra`):
  dos tablas, una de costos y una de redes, con una fila por decisión
  — qué servicio, qué presupuesto, qué aviso, qué red, qué filtro y
  cómo se sale a internet.
- **Lee la sección de tu nube** (Azure, AWS o GCP): cada una explica
  su modelo de costos y su modelo de red en tres puntos y luego muestra
  el ciclo completo con comandos — consultar el gasto, crear el
  presupuesto, crear la red con sus subredes y filtros, dar salida por
  NAT y emparejar dos redes.
- **Cierra con la línea base** (`La misma línea base en las tres
  nubes`): seis reglas que valen igual en Azure, AWS y GCP. Si
  vienes de otra nube, esa sección es el puente.
- **Los valores entre `< >` son marcadores**: sustitúyelos por tus
  nombres reales (grupo de recursos, suscripción, cuenta, proyecto,
  región, correo). Nada de lo que aparece entre `< >` es un valor real.
- **Los importes de ejemplo son 50 USD**: el mismo presupuesto
  mensual en las tres nubes, con aviso al 80% del gasto real y al 100%
  del pronosticado. Es el mismo ejemplo del módulo 07, aplicado a las
  tres nubes para que la comparación sea directa.

## Términos clave

Los términos se usan en todo el documento con el mismo significado.
Si un término te suena distinto en tu nube, la tabla maestra muestra
su equivalente en cada una.

| Término | Qué significa aquí |
| ------- | ------------------ |
| **Gasto real** | Lo que ya se consumió y se facturó en el periodo. Es lo que se ve en la factura. |
| **Gasto pronosticado** | Lo que se espera gastar al final del periodo si el ritmo actual se mantiene. Es el aviso temprano: permite actuar antes de pasarse del presupuesto. |
| **Gasto amortizado** | El gasto repartido en el tiempo: una reserva de tres años no aparece como un pico el día de la compra, sino repartida en los 36 meses. Es la vista que muestra si el ritmo mensual es sano. |
| **Presupuesto** | Un límite mensual con avisos: cuando el gasto real o el pronosticado supera un porcentaje del límite, llega un aviso a quien se indicó. Un presupuesto solo avisa: no detiene el gasto ni apaga recursos. |
| **Exportación de costos** | El gasto detallado, guardado de forma programada en un archivo o en una tabla, para consultarlo con tus propias herramientas y guardarlo más tiempo del que la consola lo conserva. |
| **Etiqueta** | Una marca de texto en un recurso (`Proyecto=Operaciones`, `Ambiente=Produccion`) que permite agrupar el gasto por equipo, proyecto o ambiente. Sin etiquetas, el gasto solo se puede ver por servicio o por cuenta. |
| **Detección de anomalías** | Un aviso cuando un servicio cuesta de repente mucho más de lo habitual, aunque el total del mes siga por debajo del presupuesto. Detecta el pico, no el total. |
| **Red virtual** | La red aislada donde viven los recursos de la nube: máquinas virtuales, bases de datos, puertas de enlace. En Azure se llama VNet; en AWS y GCP, VPC. |
| **Subred** | Una parte de la red virtual con su propio rango de direcciones. Segmentar es dividir la red en subredes con propósitos distintos: aplicación, datos, administración. |
| **Filtro de tráfico** | Las reglas que deciden qué tráfico entra o sale de una subred o de una máquina: qué puerto, desde dónde y hacia dónde. En Azure es el NSG; en AWS, el grupo de seguridad y la NACL; en GCP, la regla de firewall. |
| **Tabla de rutas** | Las reglas que deciden a dónde va el tráfico que sale de una subred: a internet, a otra red por emparejamiento, o a la puerta de enlace NAT. |
| **Puerta de enlace de internet** | El componente que conecta una red con internet para el tráfico de entrada y salida. Solo las subredes con ruta hacia ella reciben tráfico de internet. |
| **NAT** | La puerta de enlace que da salida a internet a las máquinas sin IP pública: salen a internet, pero internet no puede entrar a ellas. En Azure es NAT Gateway; en AWS, NAT Gateway; en GCP, Cloud NAT. |
| **Emparejamiento** | La conexión privada entre dos redes virtuales, en la misma nube o en otra región, sin pasar por internet. En Azure, emparejamiento de VNet; en AWS, emparejamiento de VPC; en GCP, emparejamiento de VPC. |
| **Zona DNS privada** | La resolución de nombres dentro de la red virtual, para que los servicios se encuentren por nombre sin exponer nada a internet. |
| **Registro de flujo** | El registro de qué tráfico pasó por una subred o una máquina, permitido o denegado. Es lo que permite investigar un incidente de red después del hecho. |

## La tabla comparativa maestra

### Costos de un vistazo

| Aspecto | Azure Cost Management | AWS Cost Explorer y Budgets | GCP Cloud Billing |
| ------- | --------------------- | --------------------------- | ----------------- |
| Servicio | Cost Management, con análisis de costos, presupuestos y exportaciones programadas | Cost Explorer para el análisis y AWS Budgets para los presupuestos y avisos | Cloud Billing, con informes de facturación, presupuestos y exportación a BigQuery |
| Análisis del gasto | Análisis de costos: gasto del mes por grupo de recursos, servicio o etiqueta | Cost Explorer: gasto por servicio, etiqueta, cuenta vinculada o categoría de costo | Informes de facturación: gasto por proyecto, servicio o etiqueta |
| Presupuesto | Presupuesto de consumo: mensual, para toda la suscripción o para un grupo de recursos | Presupuesto de costo: mensual, para toda la cuenta o filtrado por servicio, etiqueta o región | Presupuesto de facturación: mensual, para toda la cuenta o filtrado por proyecto, servicio o etiqueta |
| Aviso | Correo al superar el 80% del gasto real y el 100% del pronosticado | Correo o SNS al superar el umbral real o pronosticado que se configure | Correo a los administradores de facturación o mensaje a Pub/Sub al superar el umbral |
| Pronóstico | Costo pronosticado en el análisis y en el aviso del presupuesto | Pronóstico de costo por servicio o por cuenta | Presupuesto con base en gasto pronosticado |
| Exportación | Exportación programada a una cuenta de almacenamiento, diaria o mensual | Informe de costo y uso (CUR) a un depósito de S3 | Exportación de facturación a BigQuery, con consulta en SQL |
| Detección de anomalías | Alertas de costo y recomendaciones de Azure Advisor sobre gasto inusual | Cost Anomaly Detection: un monitor aprende el gasto normal por servicio y una suscripción avisa por correo | Sin detección de anomalías integrada: el presupuesto y la exportación cubren el aviso |
| Asignación por equipo | Etiquetas en los recursos, con reglas de asignación de costos | Etiquetas de asignación de costos y categorías de costo | Etiquetas en los recursos y proyectos por equipo |
| Compromiso de gasto | Reservas y planes de ahorro de Azure | Reserved Instances y Savings Plans | Compromisos de uso (CUD) |
| Qué hace el presupuesto | Solo avisa: no detiene el gasto ni apaga recursos | Solo avisa: no detiene el gasto ni apaga recursos | Solo avisa, salvo el presupuesto con límite de gasto, que pausa el uso de un servicio en un proyecto |

### Redes de un vistazo

| Aspecto | Azure VNet | AWS VPC | GCP VPC |
| ------- | ---------- | ------- | ------- |
| Red | VNet: una red por región, con su propio espacio de direcciones | VPC: una red por región, con su propio bloque CIDR | VPC: una red global, con subredes por región |
| Subred | Subred por VNet, con su rango y su NSG | Subred por zona de disponibilidad, con su tabla de rutas | Subred por región, con su rango y sus reglas de firewall |
| Rango del ejemplo | `10.10.0.0/16` (la red del módulo 09) | `10.20.0.0/16` | Subredes `10.30.1.0/24` y `10.30.2.0/24` |
| Filtro de tráfico | NSG: con estado, aplicado a la subred o a la tarjeta de red, con prioridad por regla | Grupo de seguridad: con estado, aplicado a la instancia; NACL: sin estado, aplicado a la subred | Reglas de firewall: con estado, aplicadas por etiqueta o por cuenta de servicio |
| Tabla de rutas | Tabla de rutas con rutas definidas por el usuario, asociada a la subred | Tabla de rutas por subred, con una ruta por destino | Rutas de la VPC, aplicadas por etiqueta o por instancia |
| Salida a internet | NAT Gateway en la subred de aplicación; la subred de datos no tiene salida directa | NAT Gateway en la subred pública, con ruta `0.0.0.0/0` desde la subred privada | Cloud NAT sobre un router, para las subredes que se indiquen |
| Entrada desde internet | IP pública, Bastion para administración o puerta de enlace VPN | Puerta de enlace de internet y grupo de seguridad | IP externa, túnel IAP para administración o VPN |
| Conexión entre redes | Emparejamiento de VNet, con acceso entre redes permitido por regla | Emparejamiento de VPC, con rutas en ambas tablas | Emparejamiento de VPC, con intercambio de rutas |
| DNS privado | Zona DNS privada vinculada a la VNet | Route 53 con zona alojada privada | Cloud DNS con zona privada |
| Registro de tráfico | Registros de flujo de NSG, hacia Log Analytics o Storage | Registros de flujo de VPC, hacia CloudWatch Logs o S3 | Registros de flujo de VPC, hacia Cloud Logging |

## La misma red en las tres nubes

La topología es la misma en Azure, AWS y GCP; solo cambian los
rangos y los nombres. Es la red del módulo 09, trasladada a las tres
nubes:

```text
                          Internet
                             │
                             │ 443 (HTTPS)
                             ▼
                 ┌───────────────────────┐
                 │   Subred de aplicación│  Recibe tráfico de internet
                 │   10.x.1.0/24         │  por el puerto 443.
                 │   Filtro: 443 ←       │  Administración solo por
                 │   Internet            │  Bastion / IAP / VPN.
                 └───────────┬───────────┘
                             │
                             │ 1433 (base de datos)
                             ▼
                 ┌───────────────────────┐
                 │   Subred de datos     │  Sin IP pública.
                 │   10.x.2.0/24         │  Sin salida directa a
                 │   Filtro: 1433 ←      │  internet: sale por NAT.
                 │   subred de aplicación│
                 └───────────────────────┘
```

- **Azure:** `10.10.0.0/16`, la VNet del módulo 09, con `snet-app`
  `10.10.1.0/24`, `snet-datos` `10.10.2.0/24` y `AzureBastionSubnet`
  `10.10.3.0/26`.
- **AWS:** `10.20.0.0/16`, con `snet-app` `10.20.1.0/24` (pública) y
  `snet-datos` `10.20.2.0/24` (privada, con salida por NAT Gateway).
- **GCP:** subredes `10.30.1.0/24` (aplicación) y `10.30.2.0/24`
  (datos) en la misma región, con salida por Cloud NAT.

Los tres rangos son distintos a propósito: si las tres redes se
emparejan o se conectan entre sí algún día, sus rangos no se solapan.

## Costos — Azure Cost Management

Cost Management es el servicio de Azure para ver, presupuestar y
exportar el gasto de la suscripción. El análisis de costos muestra el
gasto del mes agrupado por grupo de recursos, servicio o etiqueta; el
presupuesto avisa por correo cuando el gasto real o el pronosticado
supera un porcentaje del límite; y la exportación programada guarda el
detalle del gasto en una cuenta de almacenamiento para consultarlo con
tus propias herramientas. Los datos de costo llegan con horas de
retraso: la alerta es un aviso temprano, no un corte en tiempo real.

Tres puntos del modelo:

- **El presupuesto solo avisa:** un presupuesto no detiene el gasto
  ni apaga recursos. Si hace falta una acción automática al superar el
  umbral, se enlaza el aviso a un grupo de acción con un runbook. El
  aviso llega al correo que se indicó al crear el presupuesto.
- **Real y pronosticado, los dos:** el aviso al 80% del gasto real
  dice cuánto se gastó; el aviso al 100% del pronosticado dice a dónde
  va el mes si el ritmo se mantiene. El segundo es el que permite
  actuar antes de que llegue la factura.
- **El gasto se agrupa por etiqueta:** sin etiquetas, el gasto solo se
  puede ver por servicio o por grupo de recursos. Con etiquetas por
  proyecto o por equipo, el gasto se reparte entre quienes lo generan,
  y cada equipo ve lo suyo.

Los comandos siguientes cubren el ciclo completo en Azure, en orden:
consultar el gasto del mes por servicio y el pronóstico, listar y ver
un presupuesto, y crear la exportación programada. El presupuesto se
crea con el script del módulo 07
(`07-finops-costos/cost-alerts.sh budget-create`), donde está
verificado: mensual, 50 USD, con aviso al 80% del gasto real y al 100%
del pronosticado. La consulta de costos usa el comando
`az costmanagement query`, con el alcance de la suscripción y la
agrupación por servicio; si la versión instalada de Azure CLI no
ofrece ese subcomando, la misma consulta se hace con `az rest` contra
la API de consulta de Cost Management, con el mismo cuerpo JSON.

```bash
# Gasto del mes en curso, agrupado por servicio
az costmanagement query \
  --type ActualCost --timeframe MonthToDate \
  --scope "/subscriptions/<id-de-suscripcion>" \
  --dataset-aggregation '{"totalCost":{"name":"PreTaxCost","function":"Sum"}}' \
  --dataset-grouping name=ServiceName type=Dimension

# Gasto del mes en curso, agrupado por etiqueta de proyecto
az costmanagement query \
  --type ActualCost --timeframe MonthToDate \
  --scope "/subscriptions/<id-de-suscripcion>" \
  --dataset-aggregation '{"totalCost":{"name":"PreTaxCost","function":"Sum"}}' \
  --dataset-grouping name=Proyecto type=TagKey

# Pronóstico de costo para el mes en curso
az costmanagement forecast \
  --type ActualCost --timeframe MonthToDate \
  --scope "/subscriptions/<id-de-suscripcion>" \
  --dataset-aggregation '{"totalCost":{"name":"PreTaxCost","function":"Sum"}}'

# Crear el presupuesto mensual de 50 USD con aviso al 80% real y al 100% pronosticado
./cost-alerts.sh budget-create --budget-name presupuesto-mensual \
  --amount 50 --email "<correo>"

# Ver el gasto actual de un presupuesto
./cost-alerts.sh budget-show --budget-name presupuesto-mensual

# Listar los presupuestos de la suscripción
az consumption budget list \
  --query "[].{Nombre:name, Monto:amount, Periodo:timeGrain}" -o table

# Exportación programada del gasto a una cuenta de almacenamiento (diaria)
az costmanagement export create \
  --name exportacion-mensual --type ActualCost \
  --scope "/subscriptions/<id-de-suscripcion>" \
  --storage-account-id "/subscriptions/<id-de-suscripcion>/resourceGroups/<grupo-de-recursos>/providers/Microsoft.Storage/storageAccounts/<cuenta-de-almacenamiento>" \
  --storage-container costos --storage-directory mensual \
  --timeframe MonthToDate --recurrence Daily
```

Después de ejecutar: comprueba que el presupuesto quedó creado con
`az consumption budget list` y que el correo del aviso es el del
equipo que debe actuar, porque un aviso que llega a un correo que
nadie lee es igual que no tener presupuesto. La exportación guarda el
detalle del gasto en la cuenta de almacenamiento indicada; revisa que
el contenedor exista antes de crearla. El presupuesto del ejemplo es
el mismo del módulo 07: 50 USD, 80% real, 100% pronosticado.

## Costos — AWS Cost Explorer y Budgets

En AWS el gasto se analiza en Cost Explorer y se presupuesta en AWS
Budgets, dos servicios que trabajan juntos. Cost Explorer muestra el
gasto por servicio, etiqueta, cuenta vinculada o categoría de costo, y
pronostica el gasto del mes; AWS Budgets crea el presupuesto mensual
con avisos por correo o por SNS cuando el gasto real o el pronosticado
supera un umbral. Cost Anomaly Detection añade un tercer control: un
monitor que aprende el gasto normal de cada servicio y avisa cuando un
servicio cuesta de repente mucho más de lo habitual, aunque el total
del mes siga por debajo del presupuesto.

Tres puntos del modelo:

- **El análisis y el presupuesto son servicios distintos:** Cost
  Explorer responde "¿en qué se gastó?"; AWS Budgets responde "¿nos
  estamos pasando?". El presupuesto se crea con dos archivos JSON: uno
  con el límite y el periodo, y otro con los avisos y sus
  destinatarios.
- **La anomalía se detecta por servicio, no por total:** un servicio
  que pasa de costar 5 a costar 50 en un día es una anomalía aunque el
  total del mes siga dentro del presupuesto. El monitor dimensional por
  servicio aprende el gasto normal de cada servicio y avisa por correo
  con un resumen diario cuando el impacto supera el umbral.
- **El gasto se agrupa por etiqueta y por categoría:** las etiquetas
  de asignación de costos reparten el gasto por proyecto o por equipo;
  las categorías de costo agrupan servicios y etiquetas en grupos con
  nombre, como "Producción" o "Desarrollo", para ver el gasto por
  grupo sin tocar cada recurso.

Los comandos siguientes cubren el ciclo completo en AWS, en orden:
consultar el gasto del mes por servicio y el pronóstico, crear el
presupuesto mensual de 50 USD desde los archivos JSON, listar los
presupuestos y crear el monitor de anomalías por servicio. Cost
Explorer debe estar activado en la cuenta antes de usar su API: se
activa una vez en la consola de facturación. El presupuesto se define
en dos archivos JSON, `presupuesto.json` (nombre, límite de 50 USD,
periodo mensual, tipo COST) y `avisos.json` (aviso al 80% del gasto
real y al 100% del pronosticado, por correo); crea esos dos archivos
antes de ejecutar el comando que los usa.

```bash
# Gasto del mes en curso, agrupado por servicio
aws ce get-cost-and-usage \
  --time-period Start="<primer-dia-del-mes>",End="<ultimo-dia-del-mes>" \
  --granularity MONTHLY \
  --metrics UnblendedCost \
  --group-by Type=DIMENSION,Key=SERVICE

# Gasto del mes en curso, agrupado por etiqueta de proyecto
aws ce get-cost-and-usage \
  --time-period Start="<primer-dia-del-mes>",End="<ultimo-dia-del-mes>" \
  --granularity MONTHLY \
  --metrics UnblendedCost \
  --group-by Type=TAG,Key=Proyecto

# Pronóstico de costo para el mes en curso
aws ce get-cost-forecast \
  --time-period Start="<hoy>",End="<fin-de-mes>" \
  --granularity MONTHLY \
  --metric UNBLENDED_COST

# Crear el presupuesto mensual de 50 USD (archivos JSON: presupuesto.json y avisos.json)
aws budgets create-budget \
  --account-id "<id-de-cuenta>" \
  --budget file://presupuesto.json \
  --notifications-with-subscribers file://avisos.json

# Listar los presupuestos de la cuenta
aws budgets describe-budgets --account-id "<id-de-cuenta>" \
  --query 'Budgets[].{Nombre:BudgetName, Limite:BudgetLimit.Amount, Tipo:BudgetType}' \
  --output table

# Monitor de anomalías por servicio (aprende el gasto normal de cada servicio)
aws ce create-anomaly-monitor --anomaly-monitor \
  '{"MonitorName":"servicios","MonitorType":"DIMENSIONAL","MonitorDimension":"SERVICE"}'

# Monitores de anomalías de la cuenta
aws ce get-anomaly-monitors \
  --query 'AnomalyMonitors[].[MonitorName,MonitorType,MonitorDimension]' \
  --output table
```

El archivo `presupuesto.json` define el presupuesto con su límite:
nombre, límite de 50 USD, periodo mensual y tipo COST. El archivo
`avisos.json` define los avisos: al 80% del gasto real y al 100% del
pronosticado, por correo.

```json
{
  "BudgetName": "presupuesto-mensual",
  "BudgetLimit": { "Amount": "50", "Unit": "USD" },
  "TimeUnit": "MONTHLY",
  "BudgetType": "COST"
}
```

```json
[
  {
    "Notification": {
      "NotificationType": "ACTUAL",
      "ComparisonOperator": "GREATER_THAN",
      "Threshold": 80,
      "ThresholdType": "PERCENTAGE"
    },
    "Subscribers": [
      { "SubscriptionType": "EMAIL", "Address": "<correo>" }
    ]
  },
  {
    "Notification": {
      "NotificationType": "FORECASTED",
      "ComparisonOperator": "GREATER_THAN",
      "Threshold": 100,
      "ThresholdType": "PERCENTAGE"
    },
    "Subscribers": [
      { "SubscriptionType": "EMAIL", "Address": "<correo>" }
    ]
  }
]
```

Después de ejecutar: comprueba que el presupuesto quedó creado con
`aws budgets describe-budgets` y que el correo de los avisos es el del
equipo que debe actuar. El monitor de anomalías devuelve su ARN al
crearlo: guárdalo, porque la suscripción que avisa por correo se crea
sobre ese ARN. Un monitor nuevo tarda hasta un día en empezar a
detectar, y un servicio que se acaba de empezar a usar necesita
historial antes de que sus anomalías se detecten. El presupuesto del
ejemplo es el mismo que en Azure y en GCP: 50 USD, 80% real, 100%
pronosticado.

## Costos — GCP Cloud Billing

En Google Cloud el gasto vive en la cuenta de facturación, no en el
proyecto: un presupuesto se crea sobre la cuenta y se filtra por
proyecto, servicio o etiqueta. Cloud Billing muestra el gasto en sus
informes, el presupuesto avisa por correo a los administradores de
facturación o por Pub/Sub cuando el gasto real o el pronosticado supera
un umbral, y la exportación de facturación guarda el detalle del gasto
en BigQuery para consultarlo con SQL. Desde octubre de 2026 existe
además el presupuesto con límite de gasto: pausa el uso de un servicio
en un proyecto durante el resto del mes cuando se supera el importe.
Es la única de las tres nubes donde un presupuesto puede detener el
gasto, y solo para un servicio en un proyecto, no para toda la cuenta.

Tres puntos del modelo:

- **El presupuesto vive en la cuenta de facturación:** el presupuesto
  se crea con el identificador de la cuenta, y el filtro decide si
  cubre toda la cuenta, un proyecto, un servicio o una etiqueta. Sin
  filtro, cubre toda la cuenta.
- **El aviso llega por correo o por Pub/Sub:** por omisión, el aviso
  llega a los administradores de facturación. Para que llegue a un
  canal de operaciones o dispare una acción automática, se asocia un
  tema de Pub/Sub al presupuesto.
- **La exportación es la memoria del gasto:** la consola conserva el
  detalle un tiempo limitado; la exportación a BigQuery lo guarda con
  la retención que se fije en el conjunto de datos, y permite consultar
  el gasto por servicio, proyecto o etiqueta con SQL, como cualquier
  otra tabla.

Los comandos siguientes cubren el ciclo completo en GCP, en orden:
listar las cuentas de facturación y comprobar que el proyecto tiene
facturación activada, crear el presupuesto mensual de 50 USD para un
proyecto, listar los presupuestos y consultar el gasto exportado en
BigQuery. La API de presupuestos debe estar activada en el proyecto
antes de crear el primero: `gcloud services enable
billingbudgets.googleapis.com`. La exportación a BigQuery se configura
en la consola de facturación (Facturación → Exportación de
facturación), indicando el proyecto y el conjunto de datos; a partir
de ahí, cada día llega una tabla nueva con el detalle del gasto.

```bash
# Cuentas de facturación
gcloud billing accounts list

# Comprobar que un proyecto tiene facturación activada
gcloud billing projects describe "<id-del-proyecto>"

# Activar la API de presupuestos en el proyecto
gcloud services enable billingbudgets.googleapis.com --project="<id-del-proyecto>"

# Crear el presupuesto mensual de 50 USD para un proyecto, con aviso al 50%, al 90% y al 100% pronosticado
gcloud billing budgets create \
  --billing-account="<id-de-cuenta-de-facturacion>" \
  --display-name="presupuesto-mensual" \
  --budget-amount=50USD \
  --filter-projects="projects/<id-del-proyecto>" \
  --calendar-period=month \
  --threshold-rule=percent=0.5 \
  --threshold-rule=percent=0.9 \
  --threshold-rule=percent=1.0,basis=forecasted-spend

# Listar los presupuestos de la cuenta
gcloud billing budgets list --billing-account="<id-de-cuenta-de-facturacion>"

# Gasto del mes en curso por servicio, desde la exportación a BigQuery
bq query --use_legacy_sql=false \
  "SELECT service.description AS servicio, SUM(cost) AS gasto
   FROM \`<proyecto>.<conjunto-de-datos>.gcp_billing_export_v1_<id-de-cuenta-de-facturacion>\`
   WHERE DATE(_PARTITIONTIME) >= DATE_TRUNC(CURRENT_DATE(), MONTH)
   GROUP BY servicio ORDER BY gasto DESC"
```

Después de ejecutar: comprueba que el presupuesto quedó creado con
`gcloud billing budgets list` y que el filtro de proyecto es el
correcto, porque un presupuesto sin filtro cubre toda la cuenta. El
aviso al 50% es el control de mitad de mes; el aviso al 100% del
pronosticado es el que permite actuar antes de que llegue la factura.
La consulta de BigQuery usa la tabla de exportación estándar, cuyo
nombre termina con el identificador de la cuenta de facturación; si la
exportación aún no tiene datos, la tabla aparece vacía hasta el día
siguiente. El presupuesto del ejemplo es el mismo que en Azure y en
AWS: 50 USD, con aviso al 90% real y al 100% pronosticado (y un aviso
adicional al 50% como control de mitad de mes).

## Redes — Azure VNet

La red virtual de Azure es la del módulo 09 de este repositorio: una
VNet `10.10.0.0/16` con cuatro subredes, tres NSG, Bastion para la
administración sin exponer RDP ni SSH a internet, y una puerta de
enlace VPN opcional. El NSG es el filtro de tráfico: se aplica a la
subred o a la tarjeta de red, con reglas de prioridad que permiten o
deniegan por puerto, origen y destino. La subred de datos no tiene
salida directa a internet: si un servicio de datos necesita salir, lo
hace por un NAT Gateway o por un proxy explícito, no abriendo la
salida.

Tres puntos del modelo:

- **La segmentación es por subred, no por máquina:** cada subred
  tiene su propósito y su NSG. La subred de aplicación recibe 443 de
  internet; la de datos solo recibe 1433 desde la subred de aplicación
  y no sale a internet. Quien entra a la aplicación no llega a los
  datos por otro camino.
- **Bastion es el único punto de administración:** las máquinas no
  llevan IP pública y los puertos 22 y 3389 nunca quedan abiertos a
  internet. La administración entra por Bastion, por el navegador, y
  el NSG solo permite 22 y 3389 desde la subred de Bastion.
- **El emparejamiento conecta redes sin internet:** dos VNet se
  emparejan y el tráfico entre ellas viaja por la red privada de
  Azure. Cada emparejamiento se crea en los dos sentidos y permite el
  acceso entre redes por regla.

Los comandos siguientes cubren el ciclo completo en Azure, en orden:
desplegar la red completa con el script del módulo 09, ver la
topología, crear una regla de NSG, emparejar dos VNet y listar los
emparejamientos. El despliegue completo, con Bastion y la puerta de
enlace VPN, está en `09-red-virtual/vnet-segura.sh`, donde está
verificado. La creación de Bastion y de la puerta de enlace tarda
varios minutos cada una: el despliegue completo toma del orden de 15
a 30 minutos.

```bash
# Desplegar la red completa del módulo 09 (VNet 10.10.0.0/16, 4 subredes, 3 NSG, Bastion)
./vnet-segura.sh deploy

# Ver la topología creada
./vnet-segura.sh show

# Crear la VNet con su primera subred (el despliegue completo está en el script del módulo 09)
az network vnet create --resource-group "<grupo-de-recursos>" --name vnet-corporativa \
  --address-prefix 10.10.0.0/16 \
  --subnet-name snet-app --subnet-prefix 10.10.1.0/24 -o none

# Añadir la subred de datos con su NSG
az network vnet subnet create --resource-group "<grupo-de-recursos>" --vnet-name vnet-corporativa \
  --name snet-datos --address-prefix 10.10.2.0/24 \
  --network-security-group nsg-datos -o none

# Regla del NSG de datos: permitir 1433 solo desde la subred de aplicación
az network nsg rule create --resource-group "<grupo-de-recursos>" --nsg-name nsg-datos \
  --name Allow-SQL-App --priority 100 --direction Inbound --access Allow \
  --protocol Tcp --source-address-prefixes 10.10.1.0/24 \
  --source-port-ranges '*' --destination-port-ranges 1433

# Reglas del NSG de datos: denegar la salida a internet
az network nsg rule create --resource-group "<grupo-de-recursos>" --nsg-name nsg-datos \
  --name Deny-Internet-Outbound --priority 100 --direction Outbound --access Deny \
  --protocol '*' --source-address-prefixes '*' \
  --destination-address-prefixes Internet --destination-port-ranges '*'

# Emparejar dos VNet (se crea en los dos sentidos)
az network vnet peering create --resource-group "<grupo-de-recursos>" \
  --name emparejamiento-a-b --vnet-name vnet-corporativa \
  --remote-vnet "<id-de-la-otra-vnet>" --allow-vnet-access

# Listar las VNet y sus subredes
az network vnet list --resource-group "<grupo-de-recursos>" \
  --query "[].{Red:name, Espacio:addressSpace.addressPrefixes[0], Subredes:subnets[].name}" -o table

# Listar los emparejamientos de una VNet
az network vnet peering list --resource-group "<grupo-de-recursos>" --vnet-name vnet-corporativa \
  --query "[].{Nombre:name, Estado:peeringState, Acceso:allowVirtualNetworkAccess}" -o table
```

Después de ejecutar: comprueba que cada subred lleva su NSG y que
ninguna máquina de la subred de datos tiene IP pública. El emparejamiento
solo funciona cuando existe en los dos sentidos: crear un lado sin el
otro deja la conexión en estado iniciado, no conectada. La red completa
se destruye con un solo comando del módulo 09
(`./vnet-segura.sh destroy --yes`), que elimina el grupo de recursos
entero: antes de ejecutarlo, confirma que no haya recursos de otro
trabajo en el mismo grupo.

## Redes — AWS VPC

La VPC de AWS es una red por región, con su propio bloque CIDR. Cada
subred vive en una zona de disponibilidad, lleva su propia tabla de
rutas, y el tráfico se filtra en dos capas: el grupo de seguridad,
con estado y aplicado a la instancia, y la NACL, sin estado y aplicada
a la subred. La subred pública tiene ruta a la puerta de enlace de
internet; la privada no: su salida a internet pasa por un NAT Gateway
que vive en la subred pública. Una instancia sin IP pública en la
subred privada sale a internet por el NAT Gateway, pero internet no
puede entrar a ella.

Tres puntos del modelo:

- **La tabla de rutas decide qué es público y qué es privado:** una
  subred es pública porque su tabla de rutas tiene una ruta
  `0.0.0.0/0` hacia la puerta de enlace de internet; una subred es
  privada porque su ruta `0.0.0.0/0` apunta al NAT Gateway. La
  diferencia no está en el nombre de la subred, sino en su tabla de
  rutas.
- **Dos capas de filtro, con funciones distintas:** el grupo de
  seguridad permite por puerto y por origen, con estado (la respuesta
  vuelve sola); la NACL filtra por número de regla y sin estado (la
  respuesta necesita su propia regla). El grupo de seguridad es el
  control diario; la NACL es la segunda capa para la subred entera.
- **El NAT Gateway cobra por hora y por GB:** vive en la subred
  pública, con una IP elástica, y cada subred privada que sale a
  internet lo usa. Un NAT Gateway por zona de disponibilidad evita que
  un fallo de zona deje sin salida a las subredes privadas.

Los comandos siguientes cubren el ciclo completo en AWS, en orden:
crear la VPC y sus dos subredes, la puerta de enlace de internet y el
NAT Gateway, las tablas de rutas, los grupos de seguridad y el
emparejamiento con otra VPC. Los identificadores que devuelve cada
comando (VPC, subred, puerta de enlace, tabla de rutas, grupo de
seguridad) se usan en los comandos siguientes: guárdalos al crear cada
recurso.

```bash
# Crear la VPC 10.20.0.0/16
aws ec2 create-vpc --cidr-block 10.20.0.0/16 \
  --tag-specifications 'ResourceType=vpc,Tags=[{Key=Name,Value=vpc-operaciones}]' \
  --query 'Vpc.{Id:VpcId, Rango:CidrBlock}' --output table

# Subred de aplicación (pública) en la primera zona de disponibilidad
aws ec2 create-subnet --vpc-id "<id-de-vpc>" --cidr-block 10.20.1.0/24 \
  --availability-zone "<zona-a>" \
  --tag-specifications 'ResourceType=subnet,Tags=[{Key=Name,Value=snet-app}]' \
  --query 'Subnet.{Id:SubnetId, Rango:CidrBlock}' --output table

# Subred de datos (privada) en la primera zona de disponibilidad
aws ec2 create-subnet --vpc-id "<id-de-vpc>" --cidr-block 10.20.2.0/24 \
  --availability-zone "<zona-a>" \
  --tag-specifications 'ResourceType=subnet,Tags=[{Key=Name,Value=snet-datos}]' \
  --query 'Subnet.{Id:SubnetId, Rango:CidrBlock}' --output table

# Puerta de enlace de internet y su asociación a la VPC
aws ec2 create-internet-gateway \
  --query 'InternetGateway.{Id:InternetGatewayId}' --output table
aws ec2 attach-internet-gateway --vpc-id "<id-de-vpc>" \
  --internet-gateway-id "<id-de-puerta-de-enlace>"

# IP elástica y NAT Gateway en la subred de aplicación
aws ec2 allocate-address --domain vpc \
  --query '{Id:AllocationId, IP:PublicIp}' --output table
aws ec2 create-nat-gateway --subnet-id "<id-de-snet-app>" \
  --allocation-id "<id-de-ip-elastica>" \
  --query 'NatGateway.{Id:NatGatewayId, Estado:State}' --output table

# Tabla de rutas de la subred de aplicación: 0.0.0.0/0 hacia la puerta de enlace de internet
aws ec2 create-route-table --vpc-id "<id-de-vpc>" \
  --query 'RouteTable.{Id:RouteTableId}' --output table
aws ec2 create-route --route-table-id "<id-de-tabla-app>" \
  --destination-cidr-block 0.0.0.0/0 --gateway-id "<id-de-puerta-de-enlace>"
aws ec2 associate-route-table --subnet-id "<id-de-snet-app>" \
  --route-table-id "<id-de-tabla-app>"

# Tabla de rutas de la subred de datos: 0.0.0.0/0 hacia el NAT Gateway
aws ec2 create-route-table --vpc-id "<id-de-vpc>" \
  --query 'RouteTable.{Id:RouteTableId}' --output table
aws ec2 create-route --route-table-id "<id-de-tabla-datos>" \
  --destination-cidr-block 0.0.0.0/0 --nat-gateway-id "<id-de-nat-gateway>"
aws ec2 associate-route-table --subnet-id "<id-de-snet-datos>" \
  --route-table-id "<id-de-tabla-datos>"

# Grupo de seguridad de aplicación: permitir 443 desde internet
aws ec2 create-security-group --group-name sg-app --description "Aplicacion: 443 desde internet" \
  --vpc-id "<id-de-vpc>" --query '{Id:GroupId}' --output table
aws ec2 authorize-security-group-ingress --group-id "<id-de-sg-app>" \
  --protocol tcp --port 443 --cidr 0.0.0.0/0

# Grupo de seguridad de datos: permitir 1433 solo desde el grupo de aplicación
aws ec2 create-security-group --group-name sg-datos --description "Datos: 1433 solo desde la aplicacion" \
  --vpc-id "<id-de-vpc>" --query '{Id:GroupId}' --output table
aws ec2 authorize-security-group-ingress --group-id "<id-de-sg-datos>" \
  --protocol tcp --port 1433 --source-group "<id-de-sg-app>"

# Emparejar con otra VPC (se acepta en la cuenta de la otra VPC)
aws ec2 create-vpc-peering-connection --vpc-id "<id-de-vpc>" \
  --peer-vpc-id "<id-de-la-otra-vpc>" \
  --query 'VpcPeeringConnection.{Id:VpcPeeringConnectionId, Estado:Status.Code}' --output table

# Listar las VPC y sus subredes
aws ec2 describe-vpcs \
  --query 'Vpcs[].{Id:VpcId, Rango:CidrBlock}' --output table
aws ec2 describe-subnets --filters Name=vpc-id,Values="<id-de-vpc>" \
  --query 'Subnets[].{Subred:SubnetId, Rango:CidrBlock, Zona:AvailabilityZone}' --output table
```

Después de ejecutar: comprueba que la subred de datos no tiene ruta a
la puerta de enlace de internet, sino al NAT Gateway, y que ninguna
instancia de la subred de datos tiene IP pública. El emparejamiento
queda en estado pendiente hasta que la otra VPC lo acepta, y después
hay que añadir la ruta hacia la otra VPC en las dos tablas de rutas:
sin esa ruta, el emparejamiento existe pero el tráfico no viaja. El
NAT Gateway tarda unos minutos en quedar disponible: espera a que su
estado sea `available` antes de crear la ruta que lo usa.

## Redes — GCP VPC

La VPC de Google Cloud es global: una sola red abarca todas las
regiones, y cada subred vive en una región con su propio rango. Las
reglas de firewall son de red, no de subred: se aplican por etiqueta o
por cuenta de servicio, con prioridad, y son con estado. Por omisión,
el tráfico de entrada está denegado y el de salida permitido; para
cerrar la salida de la subred de datos hace falta una regla de salida
que la deniegue, igual que la regla de salida del NSG de Azure. La
salida a internet de las máquinas sin IP externa la da Cloud NAT,
sobre un router de la misma región.

Tres puntos del modelo:

- **Una red global, subredes regionales:** la misma VPC tiene
  subredes en varias regiones, y el tráfico entre regiones de la misma
  VPC no sale de la red de Google. Una subred solo existe en su región:
  una máquina en otra región necesita otra subred, aunque sea de la
  misma VPC.
- **El firewall se aplica por etiqueta, no por subred:** una regla
  con destino `app` se aplica a las máquinas con esa etiqueta, vivan
  en la subred que vivan. Para que una regla cubra una subred entera,
  la etiqueta debe estar en todas sus máquinas: la etiqueta es el
  mecanismo, la subred es la organización.
- **Cloud NAT es solo salida:** da internet a las máquinas sin IP
  externa, pero no acepta conexiones de entrada. Para administrar una
  máquina sin IP externa se usa el túnel de IAP, que entra por la
  consola de Google, no por internet abierto.

Los comandos siguientes cubren el ciclo completo en GCP, en orden:
crear la VPC en modo personalizado con sus dos subredes, las reglas de
firewall, el router con Cloud NAT y el emparejamiento con otra VPC. El
modo personalizado es el que se usa siempre: el modo automático crea
una subred en cada región, y una red que crece sola no es una red
segmentada.

```bash
# Crear la VPC en modo personalizado (sin subredes automáticas)
gcloud compute networks create vpc-operaciones --subnet-mode=custom

# Subred de aplicación 10.30.1.0/24 y subred de datos 10.30.2.0/24
gcloud compute networks subnets create snet-app \
  --network=vpc-operaciones --region="<region>" --range=10.30.1.0/24 \
  --enable-private-ip-google-access --enable-flow-logs
gcloud compute networks subnets create snet-datos \
  --network=vpc-operaciones --region="<region>" --range=10.30.2.0/24 \
  --enable-private-ip-google-access --enable-flow-logs

# Regla de firewall: permitir 443 desde internet a las máquinas con etiqueta app
gcloud compute firewall-rules create permitir-https-app \
  --network=vpc-operaciones --direction=INGRESS --priority=1000 \
  --action=ALLOW --rules=tcp:443 --source-ranges=0.0.0.0/0 --target-tags=app

# Regla de firewall: permitir 1433 a las máquinas con etiqueta datos, solo desde la subred de aplicación
gcloud compute firewall-rules create permitir-sql-app \
  --network=vpc-operaciones --direction=INGRESS --priority=1000 \
  --action=ALLOW --rules=tcp:1433 --source-ranges=10.30.1.0/24 --target-tags=datos

# Regla de firewall: permitir el tráfico interno entre las subredes de la VPC
gcloud compute firewall-rules create permitir-interno \
  --network=vpc-operaciones --direction=INGRESS --priority=1000 \
  --action=ALLOW --rules=all --source-ranges=10.30.0.0/16

# Regla de firewall: denegar la salida a internet de las máquinas con etiqueta datos
gcloud compute firewall-rules create denegar-salida-datos \
  --network=vpc-operaciones --direction=EGRESS --priority=900 \
  --action=DENY --rules=all --destination-ranges=0.0.0.0/0 --target-tags=datos

# Router y Cloud NAT para la salida a internet de las máquinas sin IP externa
gcloud compute routers create router-operaciones \
  --network=vpc-operaciones --region="<region>"
gcloud compute routers nats create nat-operaciones \
  --router=router-operaciones --region="<region>" \
  --nat-all-subnet-ip-ranges --auto-allocate-nat-external-ips --enable-logging

# Emparejar con otra VPC
gcloud compute networks peerings create emparejamiento-a-b \
  --network=vpc-operaciones --peer-network="<otra-vpc>"

# Listar las redes, las subredes y las reglas de firewall
gcloud compute networks list --format="table(name, autoCreateSubnetworks)"
gcloud compute networks subnets list --network=vpc-operaciones \
  --format="table(name, region, ipCidrRange)"
gcloud compute firewall-rules list --filter="network:vpc-operaciones" \
  --format="table(name, direction, priority, disabled)"
```

Después de ejecutar: comprueba que las máquinas de la subred de datos
llevan la etiqueta `datos` y no tienen IP externa, porque la regla de
denegación de salida se aplica por etiqueta, no por subred: una máquina
sin la etiqueta queda fuera de la regla. El emparejamiento de GCP
intercambia las rutas automáticamente, pero cada red debe aceptar el
emparejamiento de la otra: hasta que las dos lo aceptan, el tráfico no
viaja. El registro de flujo de las subredes quedó activado al crearlas
(`--enable-flow-logs`): es lo que permite investigar el tráfico
después del hecho.

## La misma línea base en las tres nubes

El modelo es portable porque la línea base no depende de la consola.
Es la misma en Azure, AWS y GCP, para costos y para redes:

1. **Todo gasto tiene un presupuesto con aviso antes de pasarse:**
   el presupuesto es mensual, con aviso al 80% del gasto real y al
   100% del pronosticado. Un presupuesto sin aviso es una factura que
   se conoce cuando llega.
2. **Todo gasto se puede repartir por equipo:** cada recurso lleva su
   etiqueta de proyecto o de equipo, y el gasto se consulta agrupado
   por esa etiqueta. Un gasto que no se puede repartir no tiene
   responsable.
3. **Toda anomalía de gasto tiene quien la vea:** además del
   presupuesto, hay un control que avisa cuando un servicio cuesta de
   repente mucho más de lo habitual, aunque el total del mes siga
   dentro del presupuesto. Un pico que nadie ve es un gasto que se
   repite al mes siguiente.
4. **Toda red está segmentada por propósito:** una subred de
   aplicación y una de datos, como mínimo. Solo la aplicación recibe
   tráfico de internet; los datos solo reciben tráfico desde la
   aplicación y no salen a internet salvo por NAT. Una red plana es
   una red donde quien entra a una máquina llega a todas.
5. **Ninguna máquina de datos lleva IP pública ni puerto de
   administración abierto a internet:** la administración entra por
   Bastion, por el túnel de IAP o por VPN. Un puerto 22 o 3389 abierto
   a internet es una puerta que se vigila sola.
6. **Toda red deja registro de su tráfico:** los registros de flujo
   quedan activados en las subredes, para que el incidente de la
   semana pasada se pueda investigar hoy. Una red sin registros no
   deja saber qué pasó, solo que algo pasó.

Quien opera costos y redes con esta línea base en Azure la reconoce en
AWS y en GCP: solo cambian los nombres de los servicios.

## Qué se traslada y qué no

- **Se traslada:** el modelo — presupuesto mensual con aviso al 80%
  real y al 100% pronosticado, gasto agrupado por etiqueta, exportación
  del detalle para guardarlo y consultarlo, red segmentada en aplicación
  y datos, filtro de tráfico por puerto y origen, salida a internet solo
  por NAT, y emparejamiento explícito entre redes. También se traslada
  la forma de auditar: listar los presupuestos y el gasto por servicio,
  y listar las redes con sus subredes y sus reglas.
- **No se traslada:** el nombre de cada servicio ni el lugar de cada
  ajuste. En Azure el presupuesto vive en Cost Management y la red en
  la VNet con sus NSG; en AWS, el presupuesto en AWS Budgets y la red
  en la VPC con sus grupos de seguridad y sus tablas de rutas; en GCP,
  el presupuesto en Cloud Billing y la red en la VPC global con sus
  reglas de firewall por etiqueta.
- **La subred no es lo mismo en las tres nubes:** en Azure y en AWS
  la subred vive en una región (y en AWS, además, en una zona de
  disponibilidad); en GCP la VPC es global y la subred vive en una
  región. Un diseño que pone una subred por región en GCP no se copia
  igual en AWS, donde cada subred necesita su zona de disponibilidad.
- **El presupuesto no detiene el gasto, salvo en un caso:** en Azure y
  en AWS el presupuesto solo avisa. En GCP el presupuesto con límite
  de gasto pausa el uso de un servicio en un proyecto, y solo de ese
  servicio en ese proyecto. Ningún presupuesto de los tres apaga
  recursos ni detiene toda la cuenta.

## Cuándo conviene cada modelo

- **Azure Cost Management y VNet** son el centro cuando la operación
  ya vive en Azure: un solo servicio para el análisis, el presupuesto y
  la exportación del gasto, y una red con NSG, Bastion y VPN en el
  mismo grupo de recursos, con los módulos 07 y 09 de este repositorio
  como base.
- **AWS Cost Explorer, Budgets y VPC** son el centro cuando la
  operación abarca varios servicios de AWS: un solo análisis de gasto
  para EC2, RDS, Lambda y el resto, con detección de anomalías por
  servicio, y una VPC con dos capas de filtro y tablas de rutas por
  subred.
- **GCP Cloud Billing y VPC** son el centro cuando la operación usa
  Compute Engine, GKE o Cloud SQL y necesita una red global con
  subredes por región, reglas de firewall por etiqueta y la exportación
  del gasto a BigQuery para consultarlo con SQL.

En la operación real, casi siempre hay más de una nube: lo que decide
no es qué servicio es mejor en abstracto, sino dónde viven los sistemas
que hay que gobernar y qué factura hay que explicar. El gobierno de
costos y la red siguen a los sistemas.

## Licencias y costo

- **Azure:** Cost Management no se cobra aparte: el análisis, los
  presupuestos y las alertas forman parte de la suscripción. La
  exportación guarda el gasto en una cuenta de almacenamiento, y ese
  almacenamiento sí se cobra por GB. La VNet y los NSG no se cobran;
  Bastion, la puerta de enlace VPN y el NAT Gateway se cobran por hora
  mientras existen, y el NAT Gateway además por GB procesado.
- **AWS:** la consola de Cost Explorer no se cobra; su API se cobra
  por solicitud. AWS Budgets se cobra por presupuesto y por día.
  Cost Anomaly Detection no se cobra aparte. La VPC, la puerta de
  enlace de internet y los grupos de seguridad no se cobran; el NAT
  Gateway se cobra por hora mientras existe y por GB procesado, y la
  IP elástica que no está asociada a un recurso en uso también se
  cobra.
- **GCP:** los presupuestos de Cloud Billing no se cobran; la
  exportación a BigQuery no se cobra, pero el almacenamiento y las
  consultas en BigQuery sí. La VPC y las reglas de firewall no se
  cobran; Cloud NAT se cobra por hora mientras existe y por GB
  procesado.

En los tres casos, el gasto no está en el servicio de gobierno: está
en cuánto se retiene, en cuántos recursos se dejan encendidos y en
cuánto tráfico sale por la puerta de enlace NAT. Por eso el
presupuesto se fija con el gasto real del mes anterior y no con una
cifra redonda, y la retención de la exportación se decide con la
necesidad de consulta y con el presupuesto. Las cantidades de la capa
gratuita y los precios cambian con el tiempo: revísalos en la página
de precios de cada nube antes de fijar el presupuesto. Cada recurso
creado para comprobar esta comparativa se elimina al terminar: un
recurso de comprobación olvidado sigue cobrando.

## Seguridad y control de cambios

- Los comandos de esta comparativa solo leen, crean presupuestos o
  crean redes: no modifican ni borran ningún recurso existente. El
  NAT Gateway y la puerta de enlace VPN se crean para dar salida a la
  red nueva; si la red ya no se necesita, se destruyen con los comandos
  de limpieza de cada nube. Cualquier cambio en un presupuesto, en una
  regla de firewall o en una tabla de rutas se hace con un cambio
  aprobado, después de revisar el informe.
- Sin credenciales, claves ni tokens en este documento. Los comandos
  usan la sesión de `az login`, `aws configure sso` o `gcloud auth
  login`; no guardan secretos.
- Valida cada comando en un entorno no productivo antes de ejecutarlo
  en producción, y revísalo con el proceso de control de cambios que
  aplique en tu organización.
- Los registros de flujo y la exportación de costos pueden contener
  datos sensibles — direcciones IP, nombres de recursos, patrones de
  uso. La retención y el acceso a esos registros se revisan con el
  mismo cuidado que el acceso a los sistemas que los generan.
- El módulo 07 (`07-finops-costos/`) cubre los presupuestos y el
  control de gasto en Azure, y el módulo 09 (`09-red-virtual/`) la red
  virtual segura: ambos con sus scripts verificados. La comparativa de
  monitoreo del Día 13 (`comparativas/monitoreo/`) cubre las alertas
  que avisan cuando algo de esto falla.

## Alcance de este documento

Esta comparativa está verificada contra la documentación pública de
cada nube. Los comandos de Azure son los mismos de los módulos 07 y
09 de este repositorio, donde están verificados; los de AWS y GCP
siguen la documentación pública de Cost Explorer, AWS Budgets, Cloud
Billing, VPC y Cloud NAT. No se ejecutó contra una suscripción real en
esta corrida: las herramientas `az`, `aws` y `gcloud` no están
instaladas en esta máquina, igual que en los días anteriores de la
serie. Por eso no hay capturas ni salidas de comandos reales: se
describe lo que devuelve cada comando, no un resultado concreto. La
primera ejecución real se hace en un entorno no productivo, siguiendo
los pasos de arriba.

El cierre de la serie, el Día 16 (`comparativas/cierre.md`), resume
qué se operó en las tres nubes y qué sigue.
