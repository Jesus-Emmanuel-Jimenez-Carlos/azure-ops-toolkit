# Red virtual segura en Azure con el módulo Az de PowerShell: VNet con
# subredes segmentadas, grupos de seguridad de red (NSG) con mínimo
# privilegio, Azure Bastion para el acceso administrativo sin exponer
# RDP/SSH a internet y, opcionalmente, una puerta de enlace VPN de punto a
# sitio (P2S) con autenticación por certificado.
#
# Uso:
#   .\vnet-segura.ps1 -Action Deploy [-ResourceGroup rg-red-segura]
#                     [-Location mexicocentral] [-Vnet vnet-corporativa]
#                     [-WithVpn] [-RootCertPath .\certs-p2s\p2s-root.cer]
#   .\vnet-segura.ps1 -Action Show [-ResourceGroup rg-red-segura]
#   .\vnet-segura.ps1 -Action Destroy [-ResourceGroup rg-red-segura] [-Yes]
#
# Topología por defecto (todo parametrizable):
#   VNet 10.10.0.0/16
#     snet-app            10.10.1.0/24  Aplicaciones (NSG: 443 desde internet,
#                                        22/3389 solo desde Bastion)
#     snet-datos          10.10.2.0/24  Datos (NSG: 1433 solo desde snet-app,
#                                        sin salida directa a internet)
#     AzureBastionSubnet  10.10.3.0/26  Azure Bastion (SKU Standard)
#     GatewaySubnet       10.10.4.0/24  Puerta de enlace VPN P2S (opcional)
#   Pool de clientes VPN: 172.16.0.0/24 (IKEv2 + OpenVPN, certificado)
#
# Requiere sesión: Connect-AzAccount. Permisos: colaborador (o equivalente)
# en la suscripción o en el grupo de recursos.
#
# Costo: Bastion Standard y la puerta de enlace VpnGw1 cobran por hora
# mientras existen. Cuando la red ya no se necesite, -Action Destroy
# elimina el grupo de recursos completo con un solo comando. La alerta de
# presupuesto del módulo 07-finops-costos cubre este gasto.
#
# La VPN P2S usa un certificado raíz que se genera en local (por ejemplo
# con openssl, ver README) y solo se sube el certificado público a Azure.
# La clave privada nunca sale de la máquina local ni se guarda en el
# repositorio.

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Deploy', 'Show', 'Destroy')]
    [string]$Action,

    [string]$ResourceGroup = 'rg-red-segura',

    [string]$Location = 'mexicocentral',

    [string]$Vnet = 'vnet-corporativa',

    [switch]$WithVpn,

    [string]$RootCertPath = '.\certs-p2s\p2s-root.cer',

    [switch]$Yes
)

# Regla de NSG. Los parámetros siguen el orden de New-AzNetworkSecurityRuleConfig.
function New-NsgRuleConfig {
    param(
        [string]$Name,
        [int]$Priority,
        [string]$Direction,
        [string]$Access,
        [string]$Protocol,
        [string[]]$SourcePortRange,
        [string[]]$DestinationPortRange,
        [string[]]$SourceAddressPrefix,
        [string[]]$DestinationAddressPrefix
    )
    New-AzNetworkSecurityRuleConfig -Name $Name -Priority $Priority `
        -Direction $Direction -Access $Access -Protocol $Protocol `
        -SourcePortRange $SourcePortRange -DestinationPortRange $DestinationPortRange `
        -SourceAddressPrefix $SourceAddressPrefix -DestinationAddressPrefix $DestinationAddressPrefix
}

# NSG de aplicaciones: 443 abierto a internet, 22/3389 solo desde Bastion.
function New-NsgApp {
    $rules = @(
        (New-NsgRuleConfig -Name 'Allow-HTTPS-Internet' -Priority 100 -Direction Inbound `
            -Access Allow -Protocol Tcp -SourcePortRange '*' -DestinationPortRange 443 `
            -SourceAddressPrefix 'Internet' -DestinationAddressPrefix '*'),
        (New-NsgRuleConfig -Name 'Allow-SSH-RDP-Bastion' -Priority 110 -Direction Inbound `
            -Access Allow -Protocol Tcp -SourcePortRange '*' -DestinationPortRange 22, 3389 `
            -SourceAddressPrefix '10.10.3.0/26' -DestinationAddressPrefix '*')
    )
    New-AzNetworkSecurityGroup -ResourceGroupName $ResourceGroup -Location $Location `
        -Name 'nsg-app' -SecurityRules $rules
}

# NSG de datos: SQL solo desde la subred de aplicaciones y sin salida
# directa a internet.
function New-NsgDatos {
    $rules = @(
        (New-NsgRuleConfig -Name 'Allow-SQL-App' -Priority 100 -Direction Inbound `
            -Access Allow -Protocol Tcp -SourcePortRange '*' -DestinationPortRange 1433 `
            -SourceAddressPrefix '10.10.1.0/24' -DestinationAddressPrefix '*'),
        (New-NsgRuleConfig -Name 'Deny-Internet-Outbound' -Priority 100 -Direction Outbound `
            -Access Deny -Protocol '*' -SourcePortRange '*' -DestinationPortRange '*' `
            -SourceAddressPrefix '*' -DestinationAddressPrefix 'Internet')
    )
    New-AzNetworkSecurityGroup -ResourceGroupName $ResourceGroup -Location $Location `
        -Name 'nsg-datos' -SecurityRules $rules
}

# NSG de Bastion: 443 desde internet (lo exige el servicio) y las reglas de
# plataforma que Azure Bastion necesita para funcionar: 443 desde
# GatewayManager, 8080/5701 desde la red virtual, salida 443 a AzureCloud y
# salida 22/3389 solo a las subredes de trabajo. Sin estas reglas de
# plataforma, Bastion deja de responder.
function New-NsgBastion {
    $rules = @(
        (New-NsgRuleConfig -Name 'Allow-Bastion-HTTPS' -Priority 100 -Direction Inbound `
            -Access Allow -Protocol Tcp -SourcePortRange '*' -DestinationPortRange 443 `
            -SourceAddressPrefix 'Internet' -DestinationAddressPrefix '*'),
        (New-NsgRuleConfig -Name 'Allow-GatewayManager' -Priority 110 -Direction Inbound `
            -Access Allow -Protocol Tcp -SourcePortRange '*' -DestinationPortRange 443 `
            -SourceAddressPrefix 'GatewayManager' -DestinationAddressPrefix '*'),
        (New-NsgRuleConfig -Name 'Allow-Bastion-DataPlane' -Priority 120 -Direction Inbound `
            -Access Allow -Protocol Tcp -SourcePortRange '*' -DestinationPortRange 8080, 5701 `
            -SourceAddressPrefix 'VirtualNetwork' -DestinationAddressPrefix '*'),
        (New-NsgRuleConfig -Name 'Allow-Bastion-AzureCloud' -Priority 100 -Direction Outbound `
            -Access Allow -Protocol Tcp -SourcePortRange '*' -DestinationPortRange 443 `
            -SourceAddressPrefix '*' -DestinationAddressPrefix 'AzureCloud'),
        (New-NsgRuleConfig -Name 'Allow-Bastion-Outbound' -Priority 110 -Direction Outbound `
            -Access Allow -Protocol Tcp -SourcePortRange '*' -DestinationPortRange 22, 3389 `
            -SourceAddressPrefix '*' -DestinationAddressPrefix '10.10.1.0/24', '10.10.2.0/24')
    )
    New-AzNetworkSecurityGroup -ResourceGroupName $ResourceGroup -Location $Location `
        -Name 'nsg-bastion' -SecurityRules $rules
}

function New-VnetSegura {
    New-AzResourceGroup -Name $ResourceGroup -Location $Location -Force | Out-Null

    $nsgApp = New-NsgApp
    $nsgDatos = New-NsgDatos
    $nsgBastion = New-NsgBastion

    $subnetApp = New-AzVirtualNetworkSubnetConfig -Name 'snet-app' `
        -AddressPrefix '10.10.1.0/24' -NetworkSecurityGroup $nsgApp
    $subnetDatos = New-AzVirtualNetworkSubnetConfig -Name 'snet-datos' `
        -AddressPrefix '10.10.2.0/24' -NetworkSecurityGroup $nsgDatos
    $subnetBastion = New-AzVirtualNetworkSubnetConfig -Name 'AzureBastionSubnet' `
        -AddressPrefix '10.10.3.0/26' -NetworkSecurityGroup $nsgBastion
    $subnetGateway = New-AzVirtualNetworkSubnetConfig -Name 'GatewaySubnet' `
        -AddressPrefix '10.10.4.0/24'

    $vnetObject = New-AzVirtualNetwork -ResourceGroupName $ResourceGroup -Location $Location `
        -Name $Vnet -AddressPrefix '10.10.0.0/16' `
        -Subnet $subnetApp, $subnetDatos, $subnetBastion, $subnetGateway

    $pipBastion = New-AzPublicIpAddress -ResourceGroupName $ResourceGroup -Location $Location `
        -Name 'pip-bastion' -Sku Standard -AllocationMethod Static
    New-AzBastion -ResourceGroupName $ResourceGroup -Name 'bastion' `
        -PublicIpAddress $pipBastion -VirtualNetwork $vnetObject -Sku Standard | Out-Null

    if ($WithVpn) {
        if (-not (Test-Path -Path $RootCertPath)) {
            throw "No existe el certificado raíz en $RootCertPath. Genera uno con openssl (ver README) o indica su ruta con -RootCertPath."
        }
        $certBytes = [System.IO.File]::ReadAllBytes($RootCertPath)
        $certData = [System.Convert]::ToBase64String($certBytes)
        $rootCert = New-AzVpnClientRootCertificate -Name 'P2S-Root' -PublicCertData $certData

        $pipVpn = New-AzPublicIpAddress -ResourceGroupName $ResourceGroup -Location $Location `
            -Name 'pip-vpn' -Sku Standard -AllocationMethod Static
        $gatewaySubnet = Get-AzVirtualNetworkSubnetConfig -Name 'GatewaySubnet' -VirtualNetwork $vnetObject
        $gwIpConfig = New-AzVirtualNetworkGatewayIpConfig -Name 'gw-ipconfig' `
            -Subnet $gatewaySubnet -PublicIpAddress $pipVpn
        New-AzVirtualNetworkGateway -ResourceGroupName $ResourceGroup -Location $Location `
            -Name 'vgw-p2s' -IpConfigurations $gwIpConfig -GatewayType Vpn -VpnType RouteBased `
            -GatewaySku VpnGw1 -VpnClientAddressPool '172.16.0.0/24' `
            -VpnClientProtocol @('IkeV2', 'OpenVPN') -VpnAuthenticationType Certificate `
            -VpnClientRootCertificates $rootCert | Out-Null
    }

    Write-Output "Red virtual $Vnet creada en el grupo $ResourceGroup ($Location)."
    Write-Output "Comprueba la topología con: .\vnet-segura.ps1 -Action Show -ResourceGroup $ResourceGroup"
}

# Muestra VNet y subredes, NSG con sus reglas, Bastion y puerta de enlace.
function Show-VnetSegura {
    Write-Output '== Red virtual =='
    Get-AzVirtualNetwork -ResourceGroupName $ResourceGroup -Name $Vnet `
        | Select-Object Name, @{ Name = 'AddressPrefix'; Expression = { $_.AddressSpace.AddressPrefixes -join ', ' } },
            @{ Name = 'Subnets'; Expression = { ($_.Subnets | ForEach-Object { "$($_.Name) $($_.AddressPrefix)" }) -join '; ' } } `
        | Format-Table -AutoSize
    Write-Output ''
    Write-Output '== Grupos de seguridad de red =='
    Get-AzNetworkSecurityGroup -ResourceGroupName $ResourceGroup `
        | ForEach-Object {
            $_.SecurityRules | Select-Object @{ Name = 'NSG'; Expression = { $_.Name } },
                Name, Priority, Direction, Access, Protocol, DestinationPortRange, SourceAddressPrefix
        } | Format-Table -AutoSize
    Write-Output ''
    Write-Output '== Bastion =='
    Get-AzBastion -ResourceGroupName $ResourceGroup `
        | Select-Object Name, Sku, DnsName | Format-Table -AutoSize
    Write-Output ''
    Write-Output '== Puerta de enlace VPN =='
    Get-AzVirtualNetworkGateway -ResourceGroupName $ResourceGroup `
        | Select-Object Name, GatewayType, VpnType,
            @{ Name = 'Sku'; Expression = { $_.Sku.Name } },
            @{ Name = 'ClientPool'; Expression = { $_.VpnClientConfiguration.VpnClientAddressPool.AddressPrefixes -join ', ' } } `
        | Format-Table -AutoSize
}

function Remove-VnetSegura {
    if (-not $Yes) {
        Write-Error 'Esto eliminará el grupo de recursos $ResourceGroup con TODO su contenido (VNet, NSG, Bastion y puerta de enlace VPN). Confirma con -Yes.'
        return
    }
    Remove-AzResourceGroup -Name $ResourceGroup -Force -AsJob | Out-Null
    Write-Output "Eliminación del grupo $ResourceGroup iniciada."
}

switch ($Action) {
    'Deploy'  { New-VnetSegura }
    'Show'    { Show-VnetSegura }
    'Destroy' { Remove-VnetSegura }
}
