# 05 — Storage y respaldos: cuentas, blobs y verificación de recuperación

Scripts para trabajar con Storage Accounts y verificar respaldos: creación de cuentas y contenedores, carga de blobs y revisión de puntos de recuperación con Azure Backup.

## Problema que resuelve

Un respaldo que nunca se verifica no es un respaldo: solo se sabe si funciona cuando se necesita restaurar. Estos scripts crean la infraestructura de almacenamiento, suben archivos y validan que existan puntos de recuperación válidos y trabajos de respaldo correctos.

## Archivos

| Archivo | Descripción |
| ------- | ----------- |
| `storage-backups.sh` | Cuentas, contenedores y blobs con Azure CLI, y alta de VMs en Azure Backup. |
| `verify-backups.ps1` | Verificación de puntos de recuperación y trabajos de respaldo con el módulo Az de PowerShell. |

## Requisitos previos

- Rol Colaborador sobre el grupo de recursos.
- Azure CLI (`storage-backups.sh`) o PowerShell 7 con los módulos `Az.Storage` y `Az.RecoveryServices` (`verify-backups.ps1`).
- Sesión iniciada: `az login` o `Connect-AzAccount`.

## Uso

```bash
# Crear la cuenta de almacenamiento, el contenedor y subir un archivo
./storage-backups.sh upload --resource-group rg-operaciones --account stalacen01 --container respaldos --file ./reporte-mensual.pdf

# Listar los blobs de un contenedor
./storage-backups.sh list-blobs --resource-group rg-operaciones --account stalacen01 --container respaldos

# Dar de alta una VM en Azure Backup con la directiva diaria por defecto
./storage-backups.sh enable-backup --resource-group rg-operaciones --vault rsv-operaciones --vm vm-web-01

# Ver los puntos de recuperación de una VM
./storage-backups.sh list-recovery-points --resource-group rg-operaciones --vault rsv-operaciones --vm vm-web-01
```

```powershell
# Verificación de respaldos de una VM: último punto de recuperación y últimos trabajos
.\verify-backups.ps1 -ResourceGroupName "rg-operaciones" -VaultName "rsv-operaciones" -VmName "vm-web-01"
```

## Salida esperada

- `upload`: confirmación de la subida con el nombre del blob y su tamaño.
- `list-recovery-points`: lista de puntos de recuperación con fecha y hora; el más reciente debe ser del último ciclo programado.
- `verify-backups.ps1`: estado del elemento protegido, fecha del último punto de recuperación y resultado de los últimos trabajos de respaldo (Completado / Fallido).

## Seguridad y control de cambios

- Los nombres de cuentas de almacenamiento son únicos en todo Azure: usa un nombre propio y no reutilices el del ejemplo.
- Activa la eliminación temporal (soft delete) en blobs y en el almacén de Recovery Services para protegerte de borrados accidentales.
- Un punto de recuperación antiguo no garantiza una restauración: haz restauraciones de comprobación periódicas en un entorno no productivo.
