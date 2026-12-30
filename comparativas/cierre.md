# Cierre del portafolio: qué se operó en tres nubes y qué sigue

El 14 de diciembre de 2026 este portafolio tenía seis módulos de Azure y una
pregunta sin respuesta: qué pasa con el trabajo cuando cambia de nube. Dieciséis
días después, el 29 de diciembre de 2026, la respuesta está escrita: diez
módulos de Azure, cuatro comparativas en tres nubes, catorce archivos de código y
trece documentos que suman 3.941 líneas. Este documento cierra la serie: resume
lo que se operó, reúne las cifras que se repiten en todos los documentos y deja
por escrito qué sigue.

## En 30 segundos

- **Qué se hizo:** un proyecto por día, del 14 al 29 de diciembre de 2026 —
  16 días, 10 módulos de Azure y 4 comparativas multi-nube.
- **El modelo:** un concepto, tres nubes. Identidad, respaldos, monitoreo,
  costos y redes se operan igual en Azure, AWS y Google Cloud; solo cambian
  los nombres y los comandos.
- **Qué sigue:** la certificación AZ-104 (enero de 2027), ITIL Foundation
  (febrero de 2027), después AZ-305 y SC-300, y un módulo nuevo por semana.
- **Release v2.0:** esta serie completa, con la tabla comparativa maestra de
  costos y redes y este cierre.

## Cómo leer este documento

- La sección 1 es el índice de la serie: cada día, su fecha y su entregable,
  con enlace al archivo.
- La sección 2 resume los diez módulos de Azure del toolkit.
- La sección 3 resume las cuatro comparativas en tres nubes.
- La sección 4 reúne las cifras que se repiten en toda la serie: son las
  anclas que mantienen coherentes los dieciséis días.
- La sección 5 deja por escrito qué sigue después del cierre.

## Glosario

- **Entra ID:** el servicio de identidad y accesos de Microsoft Azure
  (antes Azure Active Directory).
- **IAM Identity Center:** el servicio de AWS para dar acceso a cuentas y
  aplicaciones con inicio de sesión único.
- **Cloud Identity:** el servicio de identidad de Google Cloud.
- **VNet / VPC:** la red virtual privada en Azure (VNet) y en AWS y Google
  Cloud (VPC, Virtual Private Cloud).
- **NSG:** grupo de seguridad de red de Azure; reglas que permiten o niegan
  tráfico hacia una subred o una máquina virtual.
- **Bastion:** servicio de Azure para conectarse a una máquina virtual por
  el portal, sin exponer su puerto de administración a internet.
- **Bicep / Terraform:** herramientas para declarar la infraestructura como
  código y crearla o destruirla con un comando.
- **RPO:** cuánto trabajo se puede perder si algo falla (Recovery Point
  Objective). **RTO:** cuánto tiempo se tarda en volver a operar (Recovery
  Time Objective).
- **FinOps:** la disciplina de ver, asignar y controlar el gasto en la nube.
- **MFA:** autenticación de dos factores (Multi-Factor Authentication).

## 1. Los 16 días

| Día | Fecha | Entregable | Concepto |
| --- | ----- | ---------- | -------- |
| 1 | 14 dic | [07-finops-costos](../07-finops-costos) | FinOps y costos: alertas de presupuesto, discos sin usar, máquinas virtuales sobredimensionadas |
| 2 | 15 dic | [07-finops-costos/discos-sin-usar.sh](../07-finops-costos/discos-sin-usar.sh) | Un comando para listar los discos no asociados que siguen cobrando |
| 3 | 16 dic | [08-entra-id-auditoria](../08-entra-id-auditoria) | Auditoría de accesos en Entra ID: usuarios inactivos, MFA, acceso condicional, revisión de roles |
| 4 | 17 dic | [08-entra-id-auditoria/apunte-revision-accesos.md](../08-entra-id-auditoria/apunte-revision-accesos.md) | Cómo leer un informe de accesos y qué retirar primero |
| 5 | 18 dic | [09-red-virtual](../09-red-virtual) | Red virtual segura: VNet, subredes, NSG, VPN de punto a sitio, Bastion |
| 6 | 19 dic | [09-red-virtual/nsg-base.sh](../09-red-virtual/nsg-base.sh) | Reglas NSG base para una máquina virtual expuesta |
| 7 | 20 dic | [10-iac](../10-iac) | Infraestructura como código: la red del Día 5 declarada en Bicep y en Terraform |
| 8 | 21 dic | [10-iac/apunte-por-que-iac.md](../10-iac/apunte-por-que-iac.md) | Por qué infraestructura como código y qué cambia frente a crear recursos a mano |
| 9 | 22 dic | [comparativas/identidad](identidad) | Identidad: Entra ID vs AWS IAM Identity Center vs GCP Cloud Identity |
| 10 | 23 dic | [comparativas/identidad/tabla-equivalencias.md](identidad/tabla-equivalencias.md) | Qué es equivalente a qué: usuario, grupo, rol, MFA, acceso condicional |
| 11 | 24 dic | [comparativas/respaldos](respaldos) | Respaldos: Azure Backup vs AWS Backup vs GCP Backup, con la restauración documentada |
| 12 | 25 dic | [comparativas/respaldos/apunte-restauracion.md](respaldos/apunte-restauracion.md) | Un respaldo que nunca se restauró es solo una promesa |
| 13 | 26 dic | [comparativas/monitoreo](monitoreo) | Monitoreo: Azure Monitor vs Amazon CloudWatch vs Google Cloud Monitoring |
| 14 | 27 dic | [comparativas/monitoreo/alerta-cpu-tres-nubes.md](monitoreo/alerta-cpu-tres-nubes.md) | La misma alerta de CPU en las tres nubes |
| 15 | 28 dic | [comparativas/costos-redes](costos-redes) | Costos y redes: Cost Management vs Cost Explorer vs Billing + VNet vs VPC vs VPC — la tabla comparativa maestra |
| 16 | 29 dic | Este documento | Cierre: qué se operó en tres nubes y qué sigue |

Los trece documentos de la serie suman 3.941 líneas y 33.365 palabras. Los
catorce archivos de código de la serie son ocho scripts de Bash y PowerShell
(módulos 07, 08 y 09), el despliegue en Bicep, los cuatro archivos de
Terraform (main.tf, variables.tf, outputs.tf y terraform.tfvars.example) y el
script de despliegue del módulo 10. Los módulos
01 a 06 ya existían antes de la serie y no se cuentan en esas cifras.

## 2. Qué se operó en Azure

El toolkit completo tiene diez módulos. Los seis primeros ya existían antes
del 14 de diciembre; los cuatro últimos son los de esta serie.

| Módulo | Qué resuelve |
| ------ | ------------ |
| [01-entra-id-access](../01-entra-id-access) | Gestión de usuarios, grupos y accesos en Entra ID: altas, bajas, asignación de roles y revisión de accesos. |
| [02-azure-vms](../02-azure-vms) | Altas, bajas y modificaciones de máquinas virtuales, y solución de incidencias comunes (estado, reinicio, redimensionado, diagnóstico de arranque). |
| [03-avd-ops](../03-avd-ops) | Administración de pools de Azure Virtual Desktop y sesiones: hosts de sesión, drenado, reinicios y conexiones activas. |
| [04-azure-monitor](../04-azure-monitor) | Alertas con Azure Monitor: reglas de alerta de CPU, grupos de acción, consulta de métricas y alertas activas. |
| [05-storage-backups](../05-storage-backups) | Storage Accounts y verificación de respaldos: cuentas, contenedores, blobs y puntos de recuperación con Azure Backup. |
| [06-patch-management](../06-patch-management) | Gestión de parches: evaluación y actualización de máquinas con Azure Update Manager, ventanas de mantenimiento y reporte de cumplimiento. |
| [07-finops-costos](../07-finops-costos) | FinOps y costos: alertas de presupuesto, discos sin usar que siguen cobrando y máquinas virtuales sobredimensionadas. |
| [08-entra-id-auditoria](../08-entra-id-auditoria) | Auditoría de accesos en Entra ID: usuarios inactivos, registro de MFA, acceso condicional y revisión de roles. |
| [09-red-virtual](../09-red-virtual) | Red virtual segura: VNet segmentada, subredes, NSG, VPN de punto a sitio y Bastion, con diagrama. |
| [10-iac](../10-iac) | Infraestructura como código: la red segura del módulo 09 declarada en Bicep y en Terraform, desplegada y destruida con un comando. |

La red del módulo 09 es la referencia de toda la serie: VNet 10.10.0.0/16,
subred de aplicación 10.10.1.0/24, subred de datos 10.10.2.0/24 y subred de
Azure Bastion 10.10.3.0/26. El módulo 10 la declara en código sin cambiar
nada de ella, y la comparativa de costos y redes del Día 15 la traslada a
AWS (10.20.0.0/16) y a GCP (subredes 10.30.1.0/24 y 10.30.2.0/24).

## 3. El mismo concepto en tres nubes

Cuatro comparativas cubren los conceptos que un ingeniero de infraestructura
encuentra en cualquier nube. Cada una toma el concepto que la serie ya operó
en Azure y lo aplica en AWS y en GCP.

| Comparativa | Azure | AWS | GCP | Documento |
| ----------- | ----- | --- | --- | --------- |
| Identidad | Entra ID | IAM Identity Center | Cloud Identity | [comparativas/identidad](identidad) |
| Respaldos | Azure Backup | AWS Backup | Backup and DR | [comparativas/respaldos](respaldos) |
| Monitoreo | Azure Monitor | Amazon CloudWatch | Cloud Monitoring | [comparativas/monitoreo](monitoreo) |
| Costos y redes | Cost Management + VNet | Cost Explorer y Budgets + VPC | Cloud Billing + VPC | [comparativas/costos-redes](costos-redes) |

Lo que se traslada de una nube a otra es el concepto, no el comando:

- **Identidad:** en las tres nubes hay usuarios, grupos y roles; lo que
  cambia es el nombre del servicio y dónde se configura. La federación no
  cierra dos huecos en ninguna de las tres: las identidades locales que no
  pasan por la federación (usuarios IAM con claves de acceso, cuentas de
  servicio con claves descargadas) y las sesiones ya emitidas, que siguen
  vivas hasta que caducan salvo que se revoquen expresamente.
- **Respaldos:** en las tres nubes el respaldo se verifica restaurándolo.
  La restauración documentada de la serie usa el mismo método en las tres:
  un archivo de control con su hash SHA-256, restauración a recursos nuevos
  en una ubicación aislada y comparación del hash. Un respaldo que nunca se
  restauró es solo una promesa.
- **Monitoreo:** la misma alerta en las tres nubes — CPU promedio por encima
  del 80% durante 5 minutos — con el mismo canal de aviso. Lo que cambia es
  cómo se escribe el umbral (80 en Azure y AWS, 0.8 en GCP) y dónde vive la
  alerta: la alerta pertenece al sistema, no a la consola.
- **Costos y redes:** el mismo presupuesto en las tres nubes (50 USD
  mensuales, aviso al 80% del gasto real y al 100% del pronosticado) y la
  misma red (aplicación con 443 desde internet, datos con 1433 solo desde la
  aplicación, salida por NAT). El gasto se ve por proyecto y por etiqueta; la
  red se segmenta por propósito.

## 4. Las cifras que se repiten en toda la serie

Estas son las anclas de coherencia de los dieciséis días. Cada documento de
la serie usa las mismas, y este cierre las reúne para que cualquier
contradicción futura se detecte contra esta tabla.

| Cifra | Valor | Dónde se usa |
| ----- | ----- | ------------ |
| Presupuesto de ejemplo | 50 USD mensuales, aviso al 80% del gasto real y al 100% del pronosticado | Días 1 y 15 |
| Alerta de CPU | Promedio por encima del 80% durante 5 minutos | Días 13, 14 y 15 |
| Red de Azure | VNet 10.10.0.0/16; aplicación 10.10.1.0/24; datos 10.10.2.0/24; Bastion 10.10.3.0/26 | Días 5, 7 y 15 |
| Red de AWS | VPC 10.20.0.0/16 | Día 15 |
| Red de GCP | Subredes 10.30.1.0/24 y 10.30.2.0/24 | Día 15 |
| Puertos de la red de ejemplo | Aplicación 443 desde internet; datos 1433 solo desde la aplicación; salida por NAT | Días 5, 7 y 15 |
| Usuarios inactivos | Sin actividad en 90 días | Día 3 |
| Retención mínima del ejemplo de restauración | 7 días; el archivo a recuperar tenía 21 días | Días 11 y 12 |
| Verificación de la restauración | Archivo de control con hash SHA-256, restauración a recursos nuevos, comparación del hash | Días 11 y 12 |
| Revisión de accesos | Al menos trimestral, y después de cada cambio | Día 12 |
| Reglas de la línea base de alertas | Seis reglas | Días 13 y 15 |

Las cifras de este documento son las de la serie y las del CV del autor:
más de 9 años de experiencia en infraestructura y redes; certificaciones
Microsoft AZ-900, AI-900, DP-900, MS-900 y SC-900; AZ-104 en preparación.
Ninguna otra cifra de persona, salario o cliente aparece en este documento.

## 5. Qué sigue

El cierre de la serie no es el cierre del portafolio. Esto es lo que sigue,
en orden:

1. **AZ-104 (enero de 2027).** La certificación que la serie prepara: los
   módulos 07 a 10 y las cuatro comparativas cubren sus dominios de
   gobernanza y costos, identidades, redes virtuales, monitoreo y respaldo.
   Examen previsto para el 29 de enero de 2027.
2. **ITIL Foundation (febrero de 2027).** La gestión de servicios que ordena
   el trabajo de los módulos: control de cambios, gestión de incidencias y
   mejora continua. Examen previsto para el 26 de febrero de 2027.
3. **AZ-305 (después de AZ-104).** Diseño de soluciones de infraestructura en
   Azure: el paso siguiente al AZ-104, del operar al diseñar.
4. **SC-300 (después de AZ-104).** Administración de identidades y accesos:
   el paso siguiente al trabajo de Entra ID de los módulos 01 y 08 y de la
   comparativa de identidad.
5. **Un módulo nuevo por semana.** El ritmo de mantenimiento del portafolio:
   alternando un módulo nuevo de Azure y una comparativa multi-nube. Los
   próximos módulos sugeridos son: Azure Policy y cumplimiento; Key Vault y
   rotación de secretos; Azure Firewall y DNS privado; AVD avanzado
   (FSLogix, escalado automático); y la migración de un servidor local a una
   máquina virtual de Azure, con los costos de antes y después.
6. **Cada certificación nueva se refleja en el perfil, en el CV y en un
   módulo del portafolio,** no solo en una línea.

## 6. Notas de la release v2.0

La release v2.0 del toolkit marca el cierre de esta serie. Contiene todo lo
de la v1.0 (módulos 01 a 07, del 14 de diciembre de 2026) más lo construido
del 15 al 29 de diciembre:

- Módulo 08 — auditoría de accesos en Entra ID, con su apunte de revisión
  de accesos.
- Módulo 09 — red virtual segura, con las reglas NSG base.
- Módulo 10 — infraestructura como código en Bicep y en Terraform.
- Comparativa de identidad en tres nubes, con la tabla de equivalencias.
- Comparativa de respaldos en tres nubes, con la restauración documentada
  y el apunte sobre restauración.
- Comparativa de monitoreo en tres nubes, con la misma alerta de CPU en las
  tres.
- Comparativa maestra de costos y redes en tres nubes.
- Este cierre.

## 7. Seguridad y control de cambios

- No hay credenciales, secretos ni datos reales en este documento ni en
  ninguno de la serie. Las contraseñas temporales se solicitan de forma
  interactiva y nunca se escriben en los scripts.
- Los scripts usan la sesión de `az login` o `Connect-AzAccount`; no
  guardan tokens ni claves.
- Valida cada script en un entorno no productivo antes de ejecutarlo en
  producción, y revísalo con el proceso de control de cambios que aplique
  en tu organización.
- Aplica el principio de mínimo privilegio: usa cuentas con solo los
  permisos necesarios para cada tarea.
- Los recursos que crean estos scripts generan costo en Azure, AWS y GCP.
  Revisa y elimina los recursos que ya no necesites al terminar.

## 8. Alcance de este documento

Este documento es el índice y el cierre de una serie documentada, no un
informe de ejecución. Los scripts y comandos de la serie están documentados
con sus pasos y su salida esperada, pero no se ejecutaron contra una
suscripción real: las herramientas de línea de comandos de las tres nubes no
están instaladas en la máquina donde se escribió la serie. La primera
ejecución real de cada módulo y de cada comparativa se hace en un entorno no
productivo, con la alerta de presupuesto activa desde el primer día.

## Licencia

MIT — úsalo y adáptalo libremente, citando al autor.
