# ADR-006 — Recovery de `maintenance.stock_reservations`

- **Status:** `implemented_v1` (2026-05-19) — V381 aplicada con éxito a PaverBD (5 FKs, 3 índices, 4 CHECK, 18 columnas, registrada en `dbo.migration_history`, idempotencia validada, smoke endpoint OK)
- **Firma textual literal Director:** *"si lo apruebo"*
- **Fecha decisión:** 2026-05-19
- **Autor(es):** Opus (análisis bug + diseño esquema + dictamen Concilio) + Xavier Fontcuberta (Director, aprobación)
- **Concilio relevante:** Rol 1 Arquitecto, Rol 8 DBA-Senior, Rol 24 Auditor-IATF, Rol 27 Mantenimiento, Rol 47 Backend-Lead
- **Supersede:** N/A (rescate de migración V038 nunca implementada físicamente)
- **Cláusula evolutiva:** Director reserva derecho a extender vía ADR-006.x si surgen nuevos requisitos (p.ej. reservas parciales por instancia específica, expiración automática vía worker).

## Contexto y problema

### Bug funcional descubierto 2026-05-19

Durante la verificación de migraciones del CLAUDE.md (hilo #5 de la sesión de cierre de hilos abiertos), se detectó que:

1. **CLAUDE.md V038** documenta la creación de `Tabla maintenance.stock_reservations (5 FKs)` el 29/03/2026.
2. **BD real**: tabla NO existe (`INFORMATION_SCHEMA.TABLES` confirma).
3. **Migración V038 SQL**: NO existe archivo físico. Las migraciones físicas en `F:/PaverOS/database/migrations/` empiezan en V050.
4. **Código vivo**: `F:/PaverOS/backend/app/api/routes/work_orders.py:846` ejecuta `UPDATE maintenance.stock_reservations` dentro del endpoint `POST /work-orders/{wo_id}/complete`.
5. **Impacto**: cualquier OT real que un operario intente completar → **500 Internal Server Error** (tabla no existe → rollback de transacción → OT no se completa).
6. **Por qué no se ha detectado antes**: las 392 OTs "completadas" en BD son seeds históricos (2024-03 → 2026-03-11), todas con `completed_at` fijado por seed. Ningún operario real ha intentado completar una OT nunca.

### Evidencia rastreada

- `F:/PaverOS/archive/paverbd-pre-paveros/root-sql/FASE_3_4_5_CONSOLIDATED_MIGRATIONS.sql:101-103` declara un índice sobre `maintenance.stock_reservations(item_id, status) INCLUDE (quantity_reserved)`, asumiendo la existencia de la tabla. La definición `CREATE TABLE` original NO está en ningún archivo del repositorio.
- Funcionalmente, el código asume las columnas: `work_order_id`, `status`, `consumed_at`.

## Decision drivers

1. **Obligación IATF 16949 §7.5.3** — trazabilidad de uso de recambios en mantenimiento de troqueles.
2. **Norma `feedback-cero-parches`** (Director 2026-05-19) — solución de raíz, no parche superficial.
3. **Norma `feedback-perfection-first`** — dejar perfecto el hilo antes de avanzar.
4. **Compatibilidad backend** — el código en `work_orders.py:846` debe seguir funcionando sin reescritura.
5. **Multi-empresa** — la BD soporta 3 empresas (Pàver, Relem, Fontime); reservas deben respetar `company_id` (RLS).
6. **Auditoría** — toda mutación debe ser trazable (`created_by`, `modified_by`, `reserved_by` explícito).
7. **Ciclo de vida claro** — estados `active → consumed | cancelled | expired`.

## Opciones consideradas

| # | Opción | Pros | Contras | Veredicto |
|---|---|---|---|---|
| A | Crear tabla con migración V381 + ADR-006 (esta) | Solución de raíz. Endpoint funciona. Auditoría completa. | Mayor coste inicial (diseño + ADR + migración). | **Elegida** |
| B | Eliminar bloque del código `work_orders.py:844-849` | Rápido. | Pierde funcionalidad declarada en CLAUDE.md V038. Regresión semántica. Parche encubierto. | Descartada |
| C | Tabla mínima (3 cols, sin FKs) | Rápido. Compatible con código actual. | Sin FKs → integridad referencial rota. Sin auditoría → no IATF. **Parche encubierto**. | Descartada |

## Decisión

**Elegida: Opción A — crear tabla `maintenance.stock_reservations` con migración formal V381**

Razón corta: cualquier solución que no recree la tabla con las 5 FKs declaradas en CLAUDE.md V038 es un parche. Norma `feedback-cero-parches` lo prohíbe.

## Esquema definitivo

```sql
CREATE TABLE maintenance.stock_reservations (
    id                     UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_stock_reservations_id DEFAULT NEWSEQUENTIALID(),
    work_order_id          UNIQUEIDENTIFIER NOT NULL,
    component_def_id       UNIQUEIDENTIFIER NOT NULL,
    component_instance_id  UNIQUEIDENTIFIER NULL,
    company_id             UNIQUEIDENTIFIER NOT NULL,
    quantity_reserved      DECIMAL(18,4) NOT NULL,
    status                 VARCHAR(20) NOT NULL
                           CONSTRAINT DF_stock_reservations_status DEFAULT 'active',
    reserved_at            DATETIME2 NOT NULL
                           CONSTRAINT DF_stock_reservations_reserved_at DEFAULT SYSDATETIME(),
    consumed_at            DATETIME2 NULL,
    cancelled_at           DATETIME2 NULL,
    expires_at             DATETIME2 NULL,
    reserved_by            UNIQUEIDENTIFIER NOT NULL,
    notes                  NVARCHAR(500) NULL,
    -- Auditoria estandar
    created_at             DATETIME2 NOT NULL
                           CONSTRAINT DF_stock_reservations_created_at DEFAULT SYSDATETIME(),
    created_by             UNIQUEIDENTIFIER NOT NULL,
    modified_at            DATETIME2 NULL,
    modified_by            UNIQUEIDENTIFIER NULL,
    is_active              BIT NOT NULL
                           CONSTRAINT DF_stock_reservations_is_active DEFAULT 1,

    CONSTRAINT PK_stock_reservations PRIMARY KEY CLUSTERED (id),

    CONSTRAINT FK_stock_reservations_work_order
        FOREIGN KEY (work_order_id) REFERENCES maintenance.work_orders(id),
    CONSTRAINT FK_stock_reservations_component_def
        FOREIGN KEY (component_def_id) REFERENCES engineering.die_components(id),
    CONSTRAINT FK_stock_reservations_component_instance
        FOREIGN KEY (component_instance_id) REFERENCES engineering.component_instances(id),
    CONSTRAINT FK_stock_reservations_company
        FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
    CONSTRAINT FK_stock_reservations_reserved_by
        FOREIGN KEY (reserved_by) REFERENCES dome_iam.users(id),

    CONSTRAINT CK_stock_reservations_quantity_positive
        CHECK (quantity_reserved > 0),
    CONSTRAINT CK_stock_reservations_status_valid
        CHECK (status IN ('active','consumed','cancelled','expired')),
    CONSTRAINT CK_stock_reservations_consumed_consistency
        CHECK ( (status = 'consumed' AND consumed_at IS NOT NULL)
             OR (status <> 'consumed' AND consumed_at IS NULL) ),
    CONSTRAINT CK_stock_reservations_cancelled_consistency
        CHECK ( (status = 'cancelled' AND cancelled_at IS NOT NULL)
             OR (status <> 'cancelled' AND cancelled_at IS NULL) )
);
```

### Índices (3)

```sql
CREATE NONCLUSTERED INDEX IX_stock_reservations_work_order_status
    ON maintenance.stock_reservations(work_order_id, status)
    INCLUDE (component_def_id, quantity_reserved);

CREATE NONCLUSTERED INDEX IX_stock_reservations_component_def_active
    ON maintenance.stock_reservations(component_def_id)
    INCLUDE (quantity_reserved, reserved_at)
    WHERE status = 'active';

CREATE NONCLUSTERED INDEX IX_stock_reservations_company_status
    ON maintenance.stock_reservations(company_id, status)
    INCLUDE (reserved_at);
```

## Compatibilidad backend

`work_orders.py:846`:
```sql
UPDATE maintenance.stock_reservations
SET status = 'consumed', consumed_at = SYSDATETIME()
WHERE work_order_id = ? AND status = 'active'
```

✓ El esquema cumple: tabla existe, columnas `work_order_id`, `status`, `consumed_at` presentes, status admite 'active' y 'consumed', el CHECK garantiza `consumed_at NOT NULL` cuando status='consumed'.

## Tests de validación

Tras aplicar V381, validar:

1. **Existencia**: `SELECT COUNT(*) FROM sys.tables WHERE name='stock_reservations' AND schema_id=SCHEMA_ID('maintenance')` = 1
2. **5 FKs activas**: `SELECT COUNT(*) FROM sys.foreign_keys WHERE parent_object_id=OBJECT_ID('maintenance.stock_reservations')` = 5
3. **3 índices**: `SELECT COUNT(*) FROM sys.indexes WHERE object_id=OBJECT_ID('maintenance.stock_reservations') AND name LIKE 'IX_%'` = 3
4. **4 CHECK constraints**: `SELECT COUNT(*) FROM sys.check_constraints WHERE parent_object_id=OBJECT_ID('maintenance.stock_reservations')` = 4
5. **Idempotencia**: re-ejecutar V381 NO debe fallar (CREATE IF NOT EXISTS pattern)
6. **Registro tracking**: `SELECT * FROM dbo.migration_history WHERE script_name LIKE 'V381%'` debe devolver 1 fila con `success=1`
7. **Smoke endpoint**: re-arrancar backend (no necesario) y verificar que `/docs` muestra el endpoint `/work-orders/{wo_id}/complete` sin error de import

## Riesgos identificados y mitigaciones

- **Riesgo 1**: que las FKs apunten a la tabla incorrecta (p.ej. staff vs users). **Mitigación**: verificado en barrido — convención PaverBD usa `dome_iam.users(id)` para `reserved_by` (autoría de acción), `box00_adn.staff(id)` solo cuando es referencia a empleado físico.
- **Riesgo 2**: que las tablas FK destino no existan (ya verificadas: `work_orders`, `die_components`, `component_instances`, `companies`, `users` confirmadas).
- **Riesgo 3**: que el `NEWSEQUENTIALID()` cause locks en alta concurrencia. **Mitigación**: 3 índices y PK CLUSTERED secuencial → patrón estándar PaverBD.
- **Riesgo 4**: regresión en invariantes existentes. **Mitigación**: tabla NUEVA, no modifica tablas existentes → 0 impacto en invariantes.

## Implementación

- **Migración**: `F:/PaverOS/database/migrations/V381_stock_reservations_recovery.sql`
- **Patrón**: idempotente (`IF NOT EXISTS`), atómico (`SET XACT_ABORT ON` + `BEGIN TRY/CATCH`), mensajes en castellano
- **Registro**: añadir entry en `dbo.migration_history` al final

## Estado

`approved` → tras aplicar V381 exitosamente y validar tests → **`implemented_v1` ✅ (2026-05-19 11:39:37)**.

### Validación post-implementación (2026-05-19)

| Test | Resultado |
|---|---|
| Tabla creada | ✅ `maintenance.stock_reservations` |
| 5 FKs activas | ✅ |
| 3 índices IX_ | ✅ (incluyendo filtered `WHERE status='active'`) |
| 4 CHECK constraints | ✅ |
| 18 columnas | ✅ |
| Idempotencia | ✅ Re-ejecución da SKIP en todos los objetos |
| Registro `dbo.migration_history` | ✅ V381 success=1, applied_at=2026-05-19 11:39:37.906 |
| Smoke endpoint UPDATE | ✅ Query exacta de `work_orders.py:846` ejecuta sin error (no-op con UUID inexistente) |

## Ver también

- [[feedback-cero-parches]] — norma que motiva opción A
- [[feedback-perfection-first]] — dejar perfecto el hilo
- [[paveros-equivale-paverbd-constitutional]] — migraciones aditivas sobre `PaverBD`
- ADR-004 — formato de referencia para este ADR
- `F:/PaverOS/backend/app/api/routes/work_orders.py:757` — endpoint complete_work_order desbloqueado por V381
