-- =============================================================================
-- V424 — Cierre INV-DOC-100: MS_Description en 5 tablas + 58 columnas
-- =============================================================================
-- INV-DOC-100 (hardcoded en sp_check_all_invariants): cada tabla y columna user
-- debe tener extended property MS_Description. 63 violations detectadas hoy
-- (5 tablas + 58 columnas) — subió de 15 → 63 porque V411 + V419/420/421
-- crearon objetos nuevos sin docs.
--
-- Cero parches: añadir docs con descripciones precisas según propósito real.
-- Idempotente: sp_addextendedproperty falla si ya existe — usar sp_updateextendedproperty
-- envuelto en IF NOT EXISTS para idempotencia limpia.
--
-- Meta: 84/84 invariantes PASS (cierre simbólico sprint).
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;

USE PaverBD;

DECLARE @start datetime2 = SYSUTCDATETIME();
DECLARE @errcount INT = 0;
DECLARE @addcount INT = 0;
DECLARE @log NVARCHAR(MAX) = N'';

PRINT '════════════════════════════════════════════════════════════';
PRINT 'V424 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT '════════════════════════════════════════════════════════════';

-- Helper: añade MS_Description si no existe, evita error de duplicado
-- Wrapper inline (no proc nuevo - simplicidad)

DECLARE @schema SYSNAME, @table SYSNAME, @column SYSNAME, @desc NVARCHAR(2000);

-- ═══════════════════════════════════════════════════════════════════════════
-- 1. ai.ai_warmup_models — Modelos Ollama precargados al startup (ADR-012)
-- ═══════════════════════════════════════════════════════════════════════════
DECLARE @docs TABLE (sch SYSNAME, tbl SYSNAME, col SYSNAME NULL, descripcion NVARCHAR(2000));

INSERT @docs VALUES
-- ai.ai_warmup_models
('ai','ai_warmup_models',NULL,
 N'Registro de modelos Ollama precargados al startup del backend (ADR-012 ai_warmup worker). 8 modelos con prioridad 1-8 para llenar cache GPU y minimizar latencia de primer prompt.'),
('ai','ai_warmup_models','id',N'PK identidad incremental.'),
('ai','ai_warmup_models','model_name',N'Nombre exacto del modelo Ollama (ej: paverbd-experts:7b, qwen2.5-coder:7b). UNIQUE.'),
('ai','ai_warmup_models','priority',N'Orden de precarga 1-8 (1=primero, 8=último). Modelos críticos primero.'),
('ai','ai_warmup_models','warmup_prompt',N'Prompt de warmup específico — fuerza al modelo a cargar pesos y compilar gráfico de inferencia. NULL = warmup genérico.'),
('ai','ai_warmup_models','last_warmed_at',N'UTC del último warmup ejecutado por el worker.'),
('ai','ai_warmup_models','is_active',N'1=incluir en warmup actual; 0=desactivado temporalmente.'),
('ai','ai_warmup_models','created_at',N'UTC creación fila.'),

-- ai.embeddings
('ai','embeddings',NULL,
 N'Vector DB para PaverBD (V419, ADR-019). Embeddings de texto generados por paverbd-embedding:latest (768D). Usado para NL→SQL, similitud semántica de tickets/dies/proposals, recomendaciones.'),
('ai','embeddings','id',N'PK uniqueidentifier NEWSEQUENTIALID para minimizar fragmentación.'),
('ai','embeddings','source_table',N'Schema.tabla origen del texto embebido (ej: knowledge_entries, customer_claims).'),
('ai','embeddings','source_id',N'PK de la fila origen (varchar para soportar uniqueidentifier o bigint).'),
('ai','embeddings','source_field',N'Nombre de la columna origen del texto (ej: description, problem_statement).'),
('ai','embeddings','text_content',N'Texto original embebido (denormalizado para auditar drift de modelo). Permite re-generar si cambia el modelo.'),
('ai','embeddings','embedding_model',N'Identificador del modelo de embedding usado (default paverbd-embedding:latest).'),
('ai','embeddings','embedding_vector',N'Vector 768D serializado VARBINARY(MAX). SQL Server 2022 no tiene tipo vector nativo; FAISS/pgvector en futuro.'),
('ai','embeddings','embedding_dimensions',N'Dimensiones del vector (default 768). Permite múltiples modelos coexistiendo.'),
('ai','embeddings','created_at',N'UTC generación embedding.'),
('ai','embeddings','created_by',N'Usuario o servicio que generó el embedding (DEFAULT SUSER_SNAME()).'),

-- ai.index_drop_proposals
('ai','index_drop_proposals',NULL,
 N'Cola HITL (Human-In-The-Loop) de propuestas de DROP INDEX. Worker O-01 nocturno (PaverBD_AI_Index_Drop_Scanner) detecta índices sin uso y propone su eliminación. Director aprueba/rechaza. Concierne forense F2 (321 índices nunca usados, 1.652 MB).'),
('ai','index_drop_proposals','id',N'PK uniqueidentifier NEWSEQUENTIALID.'),
('ai','index_drop_proposals','schema_name',N'Schema del índice candidato a drop.'),
('ai','index_drop_proposals','table_name',N'Tabla del índice.'),
('ai','index_drop_proposals','index_name',N'Nombre del índice candidato.'),
('ai','index_drop_proposals','reason',N'Justificación que genera el worker (criterios DMV: 0 seeks+scans+lookups, user_updates>0).'),
('ai','index_drop_proposals','detected_at',N'UTC primera detección por el worker. UQ con schema+table+index_name garantiza no duplicar propuestas.'),
('ai','index_drop_proposals','bytes_saved',N'Bytes que se recuperan si se aplica el drop (suma de páginas asignadas al índice).'),
('ai','index_drop_proposals','user_updates_count',N'Coste write incurrido manteniendo el índice (lecturas DMV en momento de detección).'),
('ai','index_drop_proposals','approval_status',N'Estado HITL: pending (recién propuesto), approved (Director OK), rejected (Director NO), applied (drop ejecutado). CHECK constraint.'),
('ai','index_drop_proposals','approved_by',N'FK uniqueidentifier al staff que aprobó o rechazó (Director en práctica).'),
('ai','index_drop_proposals','approved_at',N'UTC aprobación o rechazo.'),
('ai','index_drop_proposals','applied_at',N'UTC de la aplicación efectiva (DROP INDEX ejecutado).'),

-- calc.engine_registry
('calc','engine_registry',NULL,
 N'Catálogo firmado por Concilio de los motores de cálculo unificados (ADR-019). UN motor por dominio: OEE, CHR, Cpk, etc. SCHEMABINDING + ITVF inline obligatorios. Reemplaza fórmulas divergentes en views/procs legacy.'),
('calc','engine_registry','id',N'PK uniqueidentifier NEWSEQUENTIALID.'),
('calc','engine_registry','motor_id',N'Identificador semántico del motor (ej: OEE, CHR, CPK). UNIQUE — solo 1 motor activo por dominio.'),
('calc','engine_registry','schema_name',N'Schema del objeto que implementa el motor (típicamente calc).'),
('calc','engine_registry','object_name',N'Nombre del objeto (ej: fn_oee_engine).'),
('calc','engine_registry','object_type',N'Tipo SQL: IF (inline TVF), TF (multi-statement TVF), FN (scalar UDF), V (vista), P (proc). CHECK constraint exige IF/TF/FN/V/P.'),
('calc','engine_registry','formula_resumen',N'Fórmula matemática resumen en lenguaje humano (ej: "OEE = A * P * Q, A=(planned-downtime)/planned, P=(ideal*output)/run_time, Q=good/total").'),
('calc','engine_registry','concilio_firma',N'Texto de firma del Concilio (45 expertos) validando la fórmula. Incluye referencias a forense, ADRs, estándares (IATF, GDPR).'),
('calc','engine_registry','owner_role',N'Rol responsable del motor (default Director). Cualquier cambio de fórmula requiere su firma.'),
('calc','engine_registry','last_audit_at',N'UTC última auditoría/re-firma. Trigger nightly puede actualizar.'),
('calc','engine_registry','invariant_code',N'FK lógico a business_invariants.code que vigila el motor (ej: INV-OEE-UNIQUE garantiza 1 solo motor OEE activo).'),
('calc','engine_registry','is_schemabound',N'1=el motor está creado WITH SCHEMABINDING (obligatorio para todos los motores nuevos).'),
('calc','engine_registry','is_inlineable',N'1=es inline TVF (IF) — performance óptima. 0=scalar/multi-stmt — degradado.'),
('calc','engine_registry','is_active',N'1=motor canónico activo. 0=motor histórico/deprecated. INV-X-UNIQUE controla.'),
('calc','engine_registry','deprecates_objects',N'JSON array con schema.tabla/view/proc legacy que el motor reemplaza. Útil para auditoría de migración.'),
('calc','engine_registry','created_at',N'UTC registro motor.'),

-- engineering.visi_full_import_log
('engineering','visi_full_import_log',NULL,
 N'Bitácora de cada ejecución del pipeline de importación VISI 2025.2 → PaverBD (V411). Captura métricas: componentes detectados, importados, imágenes capturadas, perímetros calculados, duración. Usada para validar throughput VISI y diagnosticar fallos.'),
('engineering','visi_full_import_log','id',N'PK uniqueidentifier de la ejecución.'),
('engineering','visi_full_import_log','die_id',N'FK al troquel (engineering.dies.id) importado en esta ejecución.'),
('engineering','visi_full_import_log','die_number',N'Código del troquel para auditoría sin join (denormalizado intencionalmente, ej: M-2395).'),
('engineering','visi_full_import_log','source_wkf_path',N'Ruta absoluta al fichero .wkf VISI procesado (input del pipeline).'),
('engineering','visi_full_import_log','components_detected',N'Número total de bodies detectados por VISIAssemblyManager.bodies (ej: 3455 en M-2395).'),
('engineering','visi_full_import_log','components_imported',N'Bodies efectivamente persistidos en engineering.die_components tras adapter.'),
('engineering','visi_full_import_log','images_captured',N'Fotos del 3D capturadas (1 por componente + 1 overview).'),
('engineering','visi_full_import_log','perimeters_calculated',N'Perímetros calculados (V411 añade columna perimeter_mm a die_components).'),
('engineering','visi_full_import_log','import_method',N'Mecanismo usado: COM_PYTHON (visi_bridge_v3.py), MACRO_VBA (hotkey VISI), MANUAL_CSV (fallback).'),
('engineering','visi_full_import_log','duration_seconds',N'Duración total de la ejecución (decimal para sub-segundo).'),
('engineering','visi_full_import_log','imported_by',N'FK al staff que disparó la importación (staff.id uniqueidentifier).'),
('engineering','visi_full_import_log','imported_at',N'UTC inicio de la ejecución.'),
('engineering','visi_full_import_log','company_id',N'FK box00_adn.companies — tenant de la ejecución. RLS aplica (V423 BLOCK predicates).'),
('engineering','visi_full_import_log','created_at',N'UTC creación fila (debería coincidir con imported_at).');

-- Loop: añadir cada extended property idempotente
DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT sch, tbl, col, descripcion FROM @docs;
OPEN c;
FETCH NEXT FROM c INTO @schema, @table, @column, @desc;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        DECLARE @level0type NVARCHAR(20) = N'SCHEMA',
                @level1type NVARCHAR(20) = N'TABLE',
                @level2type NVARCHAR(20) = NULL,
                @level2name NVARCHAR(128) = NULL;
        IF @column IS NOT NULL
        BEGIN
            SET @level2type = N'COLUMN';
            SET @level2name = @column;
        END

        DECLARE @major_id INT = OBJECT_ID(QUOTENAME(@schema)+'.'+QUOTENAME(@table));
        DECLARE @minor_id INT = 0;
        IF @column IS NOT NULL
            SELECT @minor_id = column_id FROM sys.columns
            WHERE object_id = @major_id AND name = @column;

        IF NOT EXISTS (
            SELECT 1 FROM sys.extended_properties
            WHERE major_id = @major_id AND minor_id = @minor_id AND name = N'MS_Description'
        )
        BEGIN
            EXEC sys.sp_addextendedproperty
                @name = N'MS_Description',
                @value = @desc,
                @level0type = N'SCHEMA', @level0name = @schema,
                @level1type = N'TABLE',  @level1name = @table,
                @level2type = @level2type, @level2name = @level2name;
            SET @addcount += 1;
        END
    END TRY
    BEGIN CATCH
        SET @errcount += 1;
        SET @log += N'doc[' + @schema + '.' + @table + ISNULL('.'+@column,'') + N']: ' + ERROR_MESSAGE() + NCHAR(10);
    END CATCH;
    FETCH NEXT FROM c INTO @schema, @table, @column, @desc;
END
CLOSE c; DEALLOCATE c;

PRINT '  [+] ' + CAST(@addcount AS VARCHAR(10)) + ' extended_properties añadidas';
IF @errcount > 0 PRINT '  [ERR] ' + CAST(@errcount AS VARCHAR(10)) + ' errores: ' + LEFT(@log, 500);

-- ─── REGISTRO migration_history ──────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '424')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, error_message)
    VALUES
        ('424', 'V424_ms_description_inv_doc_100.sql', 'sha256:pending',
         SUSER_SNAME(), SYSDATETIME(),
         CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
         NULLIF(@log, ''));
    PRINT '  [+] migration_history V424 registrado';
END
ELSE
BEGIN
    UPDATE dbo.migration_history
       SET success = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
           error_message = NULLIF(@log, ''),
           modified_at = SYSUTCDATETIME(), applied_at = SYSDATETIME()
     WHERE version = '424';
    PRINT '  [~] migration_history V424 actualizado';
END

PRINT '────────────────────────────────────────────────────────────';
DECLARE @elapsed_ms INT = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME());
PRINT 'V424 END    ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121)
     + ' (elapsed ' + CAST(@elapsed_ms AS VARCHAR(20)) + ' ms, added=' + CAST(@addcount AS VARCHAR(10)) + ', errors=' + CAST(@errcount AS VARCHAR(10)) + ')';
PRINT '════════════════════════════════════════════════════════════';

-- Verificación POST: count violations residuales INV-DOC-100
DECLARE @residual INT =
    (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id
     WHERE NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description')
       AND s.name NOT IN ('sys','INFORMATION_SCHEMA') AND t.is_ms_shipped=0)
  + (SELECT COUNT(*) FROM sys.tables t WHERE t.is_ms_shipped=0
      AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=t.object_id AND ep.minor_id=0 AND ep.name='MS_Description'));

SELECT 'V424_RESULT' AS k, @addcount AS added, @errcount AS errors,
       @residual AS doc_violations_residual,
       CASE WHEN @errcount = 0 AND @residual = 0 THEN 'PASS' ELSE 'FAIL' END AS verdict;
GO
