# PaverOS — Database

Esta carpeta es el **hogar único de toda operación de base de datos** en PaverOS. Contiene migraciones, invariantes, datos semilla, herramientas SSMS y la política de backups.

## Principio fundamental

**Una sola base de datos operativa**: `PaverBD` en SQL Server localhost (PAVER-TEC-6). Cualquier otro entorno (STAGING) se materializa **efímeramente on-demand** mediante el pipeline definido en [ADR-001](../docs/adr/ADR-001-bd-unica-staging-efimero.md).

## Estructura

| Carpeta | Contiene | Política |
|---------|----------|----------|
| `migrations/` | Archivos `V###_descripcion.sql` numerados secuencialmente | Inmutables tras aplicarse. Saltos numéricos permitidos (V377 reservada, V379 reservada). |
| `invariants/` | Documentación de cada `INV-###` activo en `business_invariants` | Cada migración que añade un invariante crea su `INV-###.md` aquí. |
| `seeds/` | Datos semilla idempotentes (departamentos canónicos, máquinas base, etc.) | Solo datos que existen en cualquier deploy. NO datos de prueba. |
| `tools/` | Scripts PowerShell del pipeline de despliegue (`deploy.ps1`) y utilitarios SSMS | Idempotentes. Sin estado. |
| `backups/` | Política, scripts y log de retención. **NO contiene .bak físicos** (esos van fuera del repo). | Solo configuración y log. |

## Reglas no negociables

1. **SSMS puro.** Toda operación administrativa (migrar, verificar, auditar) se hace por `sqlcmd` o SSMS GUI. No por ORM, no por scripts ad-hoc en Python. El backend usa pyodbc para servir endpoints en runtime; eso no es operación administrativa.

2. **Cada migración pasa por el pipeline de 5 pasos** definido en ADR-001:
   ```
   git push → STAGING efímero → validación → gate humano → apply PROD + MVR
   ```

3. **Cada migración crea un MVR** (Migration Validation Record) en `notary_validations` con hash SHA-256, firma WebAuthn y resultado de invariantes.

4. **`sqlcmd -I` siempre.** El flag `-I` (QUOTED_IDENTIFIER ON) es obligatorio al aplicar migraciones que crean SPs, triggers, vistas o funciones. Su ausencia causó la regresión V358 (2026-05-12).

5. **`SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; GO`** antes de cada `CREATE OR ALTER PROCEDURE/TRIGGER/VIEW/FUNCTION` dentro de cada migración.

6. **Idempotencia robusta.** Cada V### empieza con `IF EXISTS (SELECT 1 FROM migration_history WHERE version='###') SET NOEXEC ON; GO`. Cada paso individual con `IF NOT EXISTS`. Termina con `SET NOEXEC OFF; GO`.

7. **Invariantes 100% verdes.** Tras cada migración aplicada, `sp_check_all_invariants` debe devolver `Total=N, Passed=N, Failed=0`. Si alguno falla, la migración no se considera completada y se abre incidente.

## Estado actual (2026-05-13)

- **Última migración aplicada en PaverBD:** V380 (`compat_view_cam_programs_pew`)
- **Invariantes activos:** 60 / 60 pasando
- **Migraciones pendientes de aplicar:** V377 (cleanup test companies softdelete) — diseñada y archivada, no aplicada
- **STAGING actual:** existe a nivel V380 — será eliminada cuando se implemente el pipeline efímero (ADR-001 Fase 5)

## Cómo aplicar una migración (proceso actual, pre-pipeline)

Hasta que el pipeline ADR-001 esté implementado (Fases 1-4), las migraciones se aplican manualmente:

```powershell
# 1. Backup COPY_ONLY de PROD
sqlcmd -S localhost -E -d master -Q "BACKUP DATABASE PaverBD TO DISK='F:\SqlServer\...\PaverBD_PRE_V###_YYYYMMDD_HHMMSS.bak' WITH COPY_ONLY, COMPRESSION, INIT"

# 2. Aplicar en STAGING (con -I obligatorio)
sqlcmd -I -S localhost -E -d PaverBD_STAGING -i F:\PaverOS\GrupoPaver\core\database\migrations\V###_descripcion.sql

# 3. Verificar invariantes en STAGING
sqlcmd -I -S localhost -E -d PaverBD_STAGING -Q "EXEC dbo.sp_check_all_invariants"

# 4. Si STAGING OK → aplicar en PROD
sqlcmd -I -S localhost -E -d PaverBD -i F:\PaverOS\GrupoPaver\core\database\migrations\V###_descripcion.sql

# 5. Verificar invariantes en PROD
sqlcmd -I -S localhost -E -d PaverBD -Q "EXEC dbo.sp_check_all_invariants"

# 6. Inscribir evidencia en notary_validations (manual, sustituido por MVR automatizado en futuro)
```

Una vez implementado el pipeline ADR-001 (Fases 1-4), este proceso se sustituye por `deploy.ps1 --migration V###`.
