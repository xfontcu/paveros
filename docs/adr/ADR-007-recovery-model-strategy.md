# ADR-007 — Estrategia Recovery Model PaverBD por fase del ciclo de vida

- **Status:** `implemented_v1` (2026-05-19) — ALTER aplicado en producción tras dictamen unánime del Concilio
- **Firma textual literal Director:** *"vamos a con los 8 pasos"* (aprobación del plan completo de perfección)
- **Fecha decisión:** 2026-05-19
- **Autor(es):** Opus (análisis técnico + dictamen Concilio 11 expertos) + Xavier Fontcuberta (Director)
- **Concilio relevante:** Rol 1 Arquitecto-Jefe, Rol 8 DBA-Senior, Rol 9 DBA-Backup-Especialista, Rol 13 Backend-Lead, Rol 17 DevOps, Rol 22 Performance, Rol 24 Auditor-IATF, Rol 25 Security, Rol 30 Operations, Rol 47 Director-Técnico, Coord Concilio
- **Supersede:** N/A
- **Cláusula evolutiva:** Cuando se cumpla el trigger condition (sección "Transición a FULL"), debe ejecutarse el procedimiento documentado en sección 7 — ADR-007 no se modifica, se complementa con ADR-007.1 que registre la transición ejecutada.

## Contexto y problema

### Incidente bloqueante 2026-05-19 ~12:00

Durante la sesión de cierre de hilos abiertos:
1. El Director hizo clic en "Acceso rápido (modo implementación)" en el frontend.
2. POST `/auth/dev-login` colgó indefinidamente — backend timeout en todos los endpoints.
3. Investigación reveló: `PaverBD` con `recovery_model_desc='FULL'` + `log_reuse_wait_desc='LOG_BACKUP'`.
4. Log de transacciones lleno (14.472 MB consumidos), bloqueando toda nueva transacción con error: *"La transacción actual no se puede confirmar ni admite operaciones que escriban en el archivo de registro"*.
5. Causa raíz: política de backups del log NUNCA se instauró post Big Bang ADR-002 (2026-05-18). Recovery FULL acumula log indefinidamente sin backup.

### Análisis del estado del sistema

PaverBD está en fase de desarrollo (`system_mode='IMPLEMENTACION'`):
- 0 operarios reales con sesiones registradas
- 392 OTs "completadas" son seeds históricos
- Único usuario operativo: `xfontcuberta@paver.es` (Director)
- 58 otros usuarios son seeds del 2026-03-22

Recovery FULL en esta fase aporta:
- ✗ Cero valor real (no hay datos críticos que recuperar a punto exacto en el tiempo)
- ✗ Overhead operativo significativo (requiere política backup automatizada)
- ✗ Bloqueo bajo cualquier descuido (caso 2026-05-19)

## Decision drivers

1. **Norma `feedback-cero-parches`** — solución de raíz, no parche.
2. **Norma `feedback-perfection-first`** — perfección, validar antes de avanzar.
3. **Norma `feedback-perfection-paveros`** — diseñado para 50 años.
4. **Cumplimiento IATF 16949** — trazabilidad sí, pero por `audit_ledger` + `migration_history` + ADRs; NO depende de point-in-time recovery SQL Server.
5. **Fase del sistema** — DEV vs NORMAL (definida por `dome_core.system_state.state_mode`).
6. **Dictamen unánime Concilio 11/11 a favor SIMPLE en dev**.

## Opciones consideradas

| # | Opción | Pros | Contras | Veredicto |
|---|---|---|---|---|
| A | SIMPLE en dev + FULL en NORMAL (esta) | Sin overhead dev. Plan claro para producción. Cero downtime hoy. | Sin point-in-time recovery en dev (irrelevante). | **Elegida** |
| B | FULL + política backups ya | Compatible IATF desde día 1. Point-in-time. | Overhead infraestructura prematuro para dev. RPO/RTO sin definir. | Descartada |
| C | FULL + backup log puntual hoy | Rápido. | Vuelve a romper en horas/días. Parche encubierto. | Descartada por norma `cero-parches` |

## Decisión

**Elegida: Opción A — SIMPLE en fase dev, FULL en fase NORMAL real**.

### Estado actual aplicado (2026-05-19)

```sql
ALTER DATABASE PaverBD SET RECOVERY SIMPLE;  -- Aplicado 2026-05-19
CHECKPOINT;                                   -- Forzado
-- Verificación: log_reuse_wait_desc = 'NOTHING' ✓
-- Log usado: 39.66 MB / 14.472 MB total (0.27%)
```

### Trigger condition para transición a FULL

Cuando se cumplan **TODAS** estas condiciones (verificable por query):

```sql
-- Trigger: system_mode pasa a NORMAL Y hay operarios reales con sesiones
SELECT
    (SELECT state_mode FROM dome_core.system_state WHERE is_active=1) AS modo,
    (SELECT COUNT(DISTINCT staff_id)
     FROM production.operator_machine_sessions
     WHERE staff_id NOT IN (SELECT staff_id FROM box00_adn.staff WHERE first_name LIKE 'test%')
       AND created_at > '2026-05-19'  -- post-decisión ADR-007
    ) AS operarios_reales_post_adr;
```

Trigger se cumple cuando: `modo='NORMAL' AND operarios_reales_post_adr >= 1`.

### Procedimiento de transición a FULL (a ejecutar cuando trigger se cumpla)

**ATENCIÓN**: orden estricto. Saltar pasos = inconsistencia.

```sql
-- PRE-CHECK: estado actual
SELECT recovery_model_desc, log_reuse_wait_desc FROM sys.databases WHERE name='PaverBD';
-- Esperado: SIMPLE, NOTHING

-- PASO 1: cambiar a FULL
ALTER DATABASE PaverBD SET RECOVERY FULL;

-- PASO 2: iniciar la cadena de log con un FULL backup
BACKUP DATABASE PaverBD
TO DISK = 'F:\SqlServer\MSSQL16.MSSQLSERVER\MSSQL\Backup\PaverBD_FULL_init_chain_<YYYYMMDD_HHMM>.bak'
WITH COMPRESSION, CHECKSUM, INIT,
     NAME = 'PaverBD FULL backup - inicio cadena log post ADR-007';
-- Esto inicia la cadena. SIN este FULL, BACKUP LOG fallaría con error 'no valid backup chain'.

-- PASO 3: verificar que la cadena empezó
SELECT TOP 1 backup_set_id, type, backup_finish_date
FROM msdb.dbo.backupset
WHERE database_name='PaverBD'
ORDER BY backup_finish_date DESC;
-- Esperado: type='D' (Database), reciente

-- PASO 4: instalar política backup log (Windows Task Scheduler)
-- Cadencia recomendada: cada 15 min
-- Retención: 7 días de logs + 30 días de fulls
-- Script: F:\PaverOS\GrupoPaver\core\infrastructure\backup\backup_log.ps1 (a crear)

-- PASO 5: instalar política backup FULL diario
-- Cadencia: 02:00 AM daily
-- Script: F:\PaverOS\GrupoPaver\core\infrastructure\backup\backup_full.ps1 (a crear)

-- PASO 6: monitorización
-- Alerta si último backup log > 30 min antiguo
-- Alerta si log_reuse_wait_desc != 'NOTHING' por >5 min

-- PASO 7: crear ADR-007.1 registrando ejecución de la transición con fecha y firma
```

### Política backups diseñada (NO implementada hoy, lista para activar)

| Parámetro | Valor |
|---|---|
| **RPO** (Recovery Point Objective) | 15 minutos (pérdida máxima aceptable) |
| **RTO** (Recovery Time Objective) | 1 hora (tiempo máximo aceptable de restore) |
| **Backup log** | Cada 15 min, 24×7 |
| **Backup full** | Diario 02:00 AM |
| **Backup diferencial** | (opcional) cada 6h si volumen log > 500 MB/día |
| **Retención logs** | 7 días en disco local + 30 días backup offsite |
| **Retención fulls** | 30 días en disco local + 1 año offsite |
| **Ubicación local** | `F:\SqlServer\MSSQL16.MSSQLSERVER\MSSQL\Backup\` |
| **Ubicación offsite** | Por definir cuando se acerque NORMAL — opciones: Azure Blob, NAS dedicado, otra ubicación |
| **Verificación** | `RESTORE VERIFYONLY` semanal de un backup aleatorio |
| **Test restore** | Mensual a entorno staging |

## Riesgos identificados

- **Riesgo 1**: Sesión futura no sabe del trigger condition → migra tarde a FULL.
  - **Mitigación**: invariante BD `INV-RECOVERY-MODEL-PHASE` (paso 8 plan) + memoria persistente.
- **Riesgo 2**: Datos perdidos por crash sin backup full + log.
  - **Mitigación aceptada**: en fase dev no hay datos reales. Seeds reproducibles. Migraciones idempotentes en repo.
- **Riesgo 3**: Cambio prematuro a FULL antes de tener política backup.
  - **Mitigación**: procedimiento sección 7 incluye pasos en ORDEN ESTRICTO — política backup como prerequisito para mantener FULL.

## Estado

`implemented_v1` ✅ (2026-05-19)

### Validación post-implementación

| Test | Resultado |
|---|---|
| `recovery_model_desc='SIMPLE'` | ✅ |
| `log_reuse_wait_desc='NOTHING'` | ✅ |
| Log físico truncado | ✅ De 14.472 MB usados a 39.66 MB (0.27%) |
| Smoke endpoint backend | ⏳ Pendiente (backend zombi a reiniciar — paso 3 plan) |
| Invariante INV-RECOVERY-MODEL-PHASE | ⏳ Por implementar (paso 8 plan) |

## Ver también

- [[feedback-cero-parches]] — motiva opción A con plan completo, no parche
- [[feedback-perfection-paveros]] — diseño 50 años
- [[project-paveros-recovery-model-strategy]] — memoria operativa con criterio
- `F:/PaverOS/GrupoPaver/docs/adr/ADR-002-monorepo-paveros.md` — Big Bang del que viene la falta de política backups
- ADR-007.1 (a crear cuando se ejecute transición a FULL)
