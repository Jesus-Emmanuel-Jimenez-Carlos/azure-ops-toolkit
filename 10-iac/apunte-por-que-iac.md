# Apunte: por qué infraestructura como código y qué cambia frente a crear recursos a mano

Apunte del Módulo 10 del
[Azure Ops Toolkit](https://github.com/Jesus-Emmanuel-Jimenez-Carlos/azure-ops-toolkit)
(`10-iac/`). Acompaña a la red segura del Módulo 09, declarada como código
en `main.bicep` y en `main.tf`, con el envoltorio `deploy.sh`. Todo lo que
sigue se refiere a esa red: VNet `vnet-corporativa` 10.10.0.0/16, cuatro
subredes, tres NSG, Bastion Standard y puerta de enlace VPN de punto a
sitio opcional.

## El problema de crear recursos a mano

Crear una red en la consola, recurso por recurso, funciona la primera vez.
El problema aparece después, cuando hay que cambiarla, repetirla o
explicarla:

- **Cada despliegue queda distinto.** Una subred con otro prefijo, una
  regla con otra prioridad, un Bastion con otro SKU. Dos redes que debían
  ser iguales no lo son, y la diferencia se descubre cuando algo falla.
- **No hay un documento que diga cómo quedó la red.** La configuración
  vive en la consola y en la memoria de quien la creó. Si esa persona no
  está, el cambio se reconstruye a partir de capturas y de lo que cada
  quien recuerda.
- **Un cambio no se puede revisar antes de hacerlo.** En la consola, el
  cambio se ejecuta y luego se comprueba. Si estaba mal, ya está aplicado.
- **No se puede aprobar un cambio sobre algo concreto.** Un comité de
  cambios (CAB) no aprueba una lista de pasos manuales que cada quien
  ejecuta a su manera; aprueba un cambio definido, revisable y repetible.
- **Destruir es tan manual como crear.** Borrar recurso por recurso deja
  restos: una IP pública olvidada, un grupo de recursos a medias. Y lo que
  queda, sigue cobrando.

Nada de esto es un error de la consola: la consola sirve para explorar y
para atender una incidencia. El problema es usarla como el lugar donde
vive la infraestructura.

## Qué cambia cuando la red está escrita en un archivo

Con la red declarada en `main.bicep` o en `main.tf`, el archivo es la
fuente de verdad. Todo lo demás — la revisión, la aprobación, el
despliegue y la destrucción — se hace sobre ese archivo.

| Aspecto | Crear a mano | Con el archivo como fuente de verdad |
| ------- | ------------ | ----------------------------------- |
| Cómo se crea | Recurso por recurso en la consola | Un comando: `./deploy.sh deploy` |
| Cómo se repite | Volver a hacer los mismos pasos, con el mismo riesgo de variación | El mismo archivo, el mismo resultado |
| Cómo se revisa antes de aplicar | No se puede: se ejecuta y luego se comprueba | `az deployment group what-if` (Bicep) o `terraform plan` muestran qué se crea, qué cambia y qué se destruye, antes de tocar nada |
| Cómo se aprueba un cambio | Sobre una lista de pasos manuales | Sobre la diferencia del archivo (el diff): se ve exactamente qué cambia |
| Cómo se sabe qué existe | Preguntando en la consola, recurso por recurso | Leyendo el archivo y comparándolo con lo desplegado |
| Cómo se destruye | Recurso por recurso, con riesgo de dejar restos | Un comando: `./deploy.sh destroy --yes` elimina el grupo de recursos completo (Bicep) o ejecuta `terraform destroy` |
| Quién puede cambiarla | Quien tenga acceso a la consola | Quien tenga acceso al repositorio, con revisión del cambio |
| Rastro de auditoría | El historial de actividad de la consola | El historial del repositorio: cada cambio tiene autor, fecha y motivo |

## La revisión antes de aplicar: `what-if` y `plan`

Es el cambio de trabajo más importante. Antes de desplegar o de modificar
la red, el motor muestra el plan:

```bash
# Bicep: qué cambiaría este despliegue, sin aplicarlo
az deployment group what-if --resource-group rg-red-segura \
  --template-file main.bicep

# Terraform: el mismo plan, con el otro motor
terraform plan
```

Si el plan muestra una subred con un prefijo distinto al esperado, o una
regla que no debería tocarse, el cambio no se aplica: se corrige el
archivo y se vuelve a revisar el plan. Con la consola, ese mismo error se
descubriría después de aplicado, con la red ya modificada.

## La aprobación de un cambio (CAB) sobre el archivo

Un cambio de control se aprueba sobre algo concreto. Con IaC, lo que se
aprueba es la diferencia del archivo:

1. Se edita `main.bicep` o `main.tf` (por ejemplo, añadir una regla al
   NSG de aplicaciones o cambiar el SKU de la puerta de enlace).
2. Se genera el plan (`what-if` o `terraform plan`) y se adjunta a la
   solicitud de cambio.
3. Quien aprueba ve exactamente qué recursos se crean, cuáles cambian y
   cuáles se destruyen. No aprueba una descripción del cambio: aprueba el
   cambio mismo.
4. Aprobado el cambio, se aplica con el mismo comando de siempre:
   `./deploy.sh deploy`.

Si el cambio se rechaza, el archivo no se toca y la red sigue como está.
Si se aplica y algo sale mal, el archivo anterior sigue en el historial
del repositorio y la red se puede volver a su estado anterior aplicando
esa versión.

## Detectar desviaciones (drift)

Una red creada a mano y una red creada por código se desvían igual: alguien
hace un ajuste rápido en la consola y la realidad deja de coincidir con lo
documentado. La diferencia es que con IaC la desviación se detecta: el
plan (`what-if` o `terraform plan`) compara el archivo con lo que existe
en Azure y muestra las diferencias. Sin archivo, no hay nada contra qué
comparar, y la desviación solo se descubre cuando causa un problema.

La regla de trabajo es una sola: los cambios se hacen en el archivo, no
en la consola. Un ajuste en la consola que no se refleja en el archivo es
una desviación que el siguiente plan va a señalar.

## Un archivo, varios entornos

El mismo archivo despliega la misma red en otro grupo de recursos o en
otra región, cambiando solo los parámetros:

```bash
# La misma red, en otro grupo de recursos y otra región
./deploy.sh deploy --resource-group rg-red-segura-qa --location mexicocentral

# La misma red, con la puerta de enlace VPN
./deploy.sh deploy --with-vpn

# La misma red, con el otro motor
./deploy.sh deploy --engine terraform
```

Los nombres, prefijos, reglas y SKU son los mismos en todos los casos:
son los del archivo, no los que cada quien escribió en la consola ese
día. Esa es la base para tener un entorno de pruebas igual al de
producción, en lugar de dos redes que solo se parecen.

## El estado: dónde queda registrado lo desplegado

Cada motor guarda su propio registro de lo que desplegó:

- **Bicep:** Azure guarda el historial de despliegues del grupo de
  recursos. Cada despliegue queda registrado con su plantilla y sus
  parámetros.
- **Terraform:** el estado (`terraform.tfstate`) registra qué recursos
  existen y con qué valores. Por eso `destroy` usa el estado local: no
  se borra el grupo de recursos a mano si se desplegó con Terraform, o
  el estado quedará desactualizado.

El estado no se versiona en el repositorio (`.gitignore` lo excluye, junto
con `terraform.tfvars` y `certs-p2s/`). Lo que se versiona es el archivo
que describe la red; el estado es el registro de una ejecución concreta.

## Costos: destruir es parte del despliegue

Bastion Standard y la puerta de enlace VpnGw1 cobran por hora mientras
existen. Con la red creada a mano, el borrado manual deja restos que
siguen cobrando. Con IaC, la destrucción es parte del mismo trabajo:

```bash
# Destruye la red completa con un solo comando (exige --yes)
./deploy.sh destroy --yes
```

La alerta de presupuesto del Módulo 07 (`07-finops-costos/`) cubre el
gasto mientras la red existe. La regla es la misma que en el Módulo 09:
cuando la red ya no se necesite, se destruye por completo, no se deja
encendida.

## Qué IaC no hace

- **No corrige un mal diseño.** Si la segmentación es incorrecta o las
  reglas del NSG están mal pensadas, el código las despliega igual de mal
  que la consola. El archivo hace repetible el diseño; no lo mejora.
- **No sustituye la revisión.** El plan hay que leerlo. Aplicar un
  `terraform apply` sin revisar el `plan` es lo mismo que hacer el cambio
  a mano sin comprobarlo.
- **No guarda secretos.** Las plantillas no llevan credenciales, claves
  ni tokens. El certificado raíz de la VPN P2S se pasa como parámetro y
  solo en su forma pública; la clave privada queda en `./certs-p2s/` y no
  se versiona. `terraform.tfvars` tampoco se versiona.
- **No elimina la necesidad de saber redes.** Hay que entender subredes,
  NSG, Bastion y VPN para escribir el archivo y para leer el plan. IaC
  cambia dónde se escribe la red, no qué hay que saber para diseñarla.

## El flujo de trabajo, en una frase

Se edita el archivo, se revisa el plan, se aprueba el cambio sobre el
diff, se aplica con un comando y se destruye con un comando cuando ya no
se necesita. La consola queda para explorar y para atender incidencias;
la infraestructura vive en el repositorio.
