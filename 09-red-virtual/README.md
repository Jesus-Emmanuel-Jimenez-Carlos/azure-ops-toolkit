# 09 — Red virtual segura: VNet, subredes, NSG, VPN punto a sitio y Bastion

Despliegue de una red virtual en Azure con segmentación por subredes,
grupos de seguridad de red (NSG) con mínimo privilegio, acceso
administrativo por Azure Bastion sin exponer RDP ni SSH a internet y, de
forma opcional, una puerta de enlace VPN de punto a sitio (P2S) con
autenticación por certificado. La red completa se destruye con un solo
comando.

## Problema que resuelve

Una red plana, con una sola subred y el puerto 3389 o 22 abierto a
internet, deja cada máquina expuesta por igual: quien entra a una, llega a
todas. Esta topología separa aplicaciones de datos, cierra la salida
directa a internet de la subred de datos, quita los puertos de
administración del exterior y deja un solo punto de entrada administrado
(Bastion) y un acceso remoto cifrado (VPN P2S).

## Diagrama

```text
                          Internet
                             │
                             │ 443 (HTTPS)
                             ▼
                 ┌───────────────────────┐
                 │   Azure Bastion       │  Acceso administrativo por
                 │   (SKU Standard)      │  navegador, sin IP pública
                 │   AzureBastionSubnet  │  en las VM. 22/3389 solo
                 │   10.10.3.0/26        │  desde aquí.
                 └───────────┬───────────┘
                             │
   ┌─────────────────────────▼─────────────────────────────────┐
   │ VNet vnet-corporativa  10.10.0.0/16                        │
   │                                                             │
   │  snet-app 10.10.1.0/24        snet-datos 10.10.2.0/24      │
   │  ┌──────────────────┐         ┌──────────────────┐         │
   │  │ VM de aplicación │         │ Datos            │         │
   │  │ NSG nsg-app:     │  1433   │ NSG nsg-datos:   │         │
   │  │  443 ← Internet  │────────▶│  1433 ← snet-app │         │
   │  │  22/3389 ←       │         │  Sin salida a    │         │
   │  │    Bastion       │         │  internet        │         │
   │  └──────────────────┘         └──────────────────┘         │
   │                                                             │
   │  GatewaySubnet 10.10.4.0/24                                 │
   │  ┌──────────────────┐                                       │
   │  │ Puerta de enlace │◀── VPN P2S (IKEv2 + OpenVPN)          │
   │  │ VPN VpnGw1       │    Pool de clientes 172.16.0.0/24    │
   │  │ (opcional)       │    Certificado, sin contraseñas      │
   │  └──────────────────┘                                       │
   └─────────────────────────────────────────────────────────────┘
```

## Archivos

| Archivo | Descripción |
| ------- | ----------- |
| `vnet-segura.sh` | Despliegue, consulta y destrucción con Azure CLI. |
| `vnet-segura.ps1` | Lo mismo con el módulo Az de PowerShell. |

## Reglas de los NSG

| NSG | Regla | Prioridad | Dirección | Origen → destino |
| --- | ----- | --------- | --------- | ---------------- |
| `nsg-app` | Allow-HTTPS-Internet | 100 | Entrada | Internet → 443 |
| `nsg-app` | Allow-SSH-RDP-Bastion | 110 | Entrada | 10.10.3.0/26 → 22, 3389 |
| `nsg-datos` | Allow-SQL-App | 100 | Entrada | 10.10.1.0/24 → 1433 |
| `nsg-datos` | Deny-Internet-Outbound | 100 | Salida | Cualquiera → Internet (denegado) |
| `nsg-bastion` | Allow-Bastion-HTTPS | 100 | Entrada | Internet → 443 |
| `nsg-bastion` | Allow-GatewayManager | 110 | Entrada | GatewayManager → 443 |
| `nsg-bastion` | Allow-Bastion-DataPlane | 120 | Entrada | VirtualNetwork → 8080, 5701 |
| `nsg-bastion` | Allow-Bastion-AzureCloud | 100 | Salida | Cualquiera → AzureCloud:443 |
| `nsg-bastion` | Allow-Bastion-Outbound | 110 | Salida | Cualquiera → 10.10.1.0/24, 10.10.2.0/24:22, 3389 |

Las reglas de `nsg-bastion` con origen `GatewayManager`, `VirtualNetwork`
y destino `AzureCloud` son las que exige la plataforma de Azure Bastion:
sin ellas, Bastion deja de responder. El resto de reglas es la política de
mínimo privilegio de esta red. Todo lo demás queda denegado por la regla
implícita de denegación de cada NSG.

## Requisitos previos

- Permiso de colaborador (o equivalente) en la suscripción o en el grupo
  de recursos.
- Azure CLI (`vnet-segura.sh`) o PowerShell 7 con el módulo `Az`
  (`vnet-segura.ps1`).
- Sesión iniciada: `az login` o `Connect-AzAccount`.
- Para la VPN P2S, un certificado raíz. El script `.sh` lo genera con
  `openssl` en `./certs-p2s/`; el script `.ps1` recibe la ruta del
  certificado con `-RootCertPath`. Solo se sube a Azure el certificado
  público: la clave privada nunca sale de la máquina local ni se guarda en
  el repositorio. Para generarlo a mano:

```bash
mkdir -p certs-p2s
openssl req -x509 -newkey rsa:2048 -keyout certs-p2s/p2s-root.key \
    -out certs-p2s/p2s-root.cer -days 365 -nodes -subj "/CN=P2S-Root"
```

La carpeta `certs-p2s/` no se sube al repositorio.

## Uso

```bash
# Despliegue de la red completa (sin VPN)
./vnet-segura.sh deploy
./vnet-segura.sh deploy --resource-group rg-red-segura --location mexicocentral

# Despliegue con puerta de enlace VPN de punto a sitio
./vnet-segura.sh deploy --with-vpn

# Ver la topología creada
./vnet-segura.sh show

# Destruir la red completa (elimina el grupo de recursos)
./vnet-segura.sh destroy --yes
```

```powershell
# Despliegue de la red completa (sin VPN)
.\vnet-segura.ps1 -Action Deploy
.\vnet-segura.ps1 -Action Deploy -ResourceGroup rg-red-segura -Location mexicocentral

# Despliegue con puerta de enlace VPN de punto a sitio
.\vnet-segura.ps1 -Action Deploy -WithVpn -RootCertPath .\certs-p2s\p2s-root.cer

# Ver la topología creada
.\vnet-segura.ps1 -Action Show

# Destruir la red completa (elimina el grupo de recursos)
.\vnet-segura.ps1 -Action Destroy -Yes
```

## Salida esperada

- `deploy`: el grupo de recursos, la VNet con sus cuatro subredes, los tres
  NSG con sus reglas, la IP pública y el host Bastion; con `--with-vpn`,
  además la IP pública de la VPN y la puerta de enlace VpnGw1 con el pool
  de clientes 172.16.0.0/24. La creación de Bastion y de la puerta de
  enlace tarda varios minutos cada una: el despliegue completo toma del
  orden de 15 a 30 minutos.
- `show`: la VNet con sus subredes y prefijos, cada NSG con sus reglas,
  el host Bastion con su SKU y su DNS, y la puerta de enlace VPN con su
  SKU y su pool de clientes.
- `destroy`: confirmación de que la eliminación del grupo de recursos se
  inició; el borrado de Bastion y de la puerta de enlace tarda varios
  minutos.

## Seguridad y control de costos

- Ninguna VM de esta topología lleva IP pública: la administración entra
  por Bastion y el acceso remoto por la VPN P2S con certificado. Los
  puertos 22 y 3389 nunca quedan abiertos a internet.
- La subred de datos no tiene salida directa a internet: si un servicio de
  datos necesita salir (por ejemplo, a un repositorio de paquetes), se hace
  por un NAT Gateway o por un proxy explícito, no abriendo la salida.
- Bastion Standard y la puerta de enlace VpnGw1 cobran por hora mientras
  existen. Cuando la red ya no se necesite, `destroy` elimina el grupo de
  recursos completo con un solo comando. La alerta de presupuesto del
  módulo `07-finops-costos` cubre este gasto.
- `destroy` es destructivo: borra la VNet, los NSG, Bastion y la puerta de
  enlace. Antes de ejecutarlo, confirma que no haya recursos de otro
  trabajo en el mismo grupo.
- Los rangos 10.10.0.0/16 (VNet) y 172.16.0.0/24 (pool VPN) son valores por
  defecto: antes de desplegar en una suscripción con redes existentes,
  confirma que no se solapen con otra VNet ni con la red local que se
  conecte por VPN.
