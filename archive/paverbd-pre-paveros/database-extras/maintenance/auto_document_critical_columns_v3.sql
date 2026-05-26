-- Auto-doc V3 — 3ra ronda. Target: pasar del 47% al 65%+
SET NOCOUNT ON;
USE PaverBD;
GO

PRINT '=== Auto-doc V3 ===';
DECLARE @descriptions TABLE (col_name SYSNAME, description NVARCHAR(2000));
INSERT INTO @descriptions VALUES
    -- Workflow timestamps
    ('closed_at',               N'Timestamp UTC de cierre del registro. NULL = abierto'),
    ('acknowledged_at',         N'Timestamp UTC de acknowledge (alertas, notificaciones)'),
    ('acknowledged_by',         N'FK al user que hizo acknowledge'),
    ('reviewed_at',             N'Timestamp UTC de revisión'),
    ('reviewed_by',             N'FK al user que revisó'),
    ('opened_at',               N'Timestamp UTC de apertura del registro'),
    ('assigned_at',             N'Timestamp UTC de asignación'),
    ('executed_at',             N'Timestamp UTC de ejecución efectiva'),
    ('executed_by',             N'FK al user que ejecutó'),
    ('archived_at',             N'Timestamp UTC de archivado'),
    ('detected_at',             N'Timestamp UTC en que se detectó el evento/anomalía'),
    ('metric_datetime',         N'Timestamp UTC de la métrica capturada'),
    ('issued_at',               N'Timestamp UTC de emisión'),
    ('received_at',             N'Timestamp UTC de recepción'),
    ('shipped_at',              N'Timestamp UTC de envío'),
    ('delivered_at',            N'Timestamp UTC de entrega'),
    ('signed_at',               N'Timestamp UTC de firma'),
    ('signed_by',               N'FK al user que firmó'),

    -- Refs FK
    ('template_id',             N'FK a una tabla de plantillas (workflow_templates, meeting_templates, etc.)'),
    ('template_name',           N'Nombre de la plantilla aplicada'),
    ('config_id',               N'FK a una tabla de configuración'),
    ('meeting_id',              N'FK a knowledge.meetings'),
    ('research_project_id',     N'FK a rdi.research_projects'),
    ('component_instance_id',   N'FK a engineering.component_instances (pieza física)'),
    ('delivery_note_id',        N'FK a commercial.delivery_notes o logistics.shipment_orders'),
    ('phase_type_id',           N'FK a master.manufacturing_phase_types (catálogo fases producción)'),
    ('approval_id',             N'FK a workflow_approvals'),
    ('parent_id',               N'FK auto-referencial al registro padre en jerarquía'),
    ('child_id',                N'FK auto-referencial al registro hijo en jerarquía'),

    -- Métricas medidas
    ('measured_value',          N'Valor medido (ej: dimensión, peso). Unidad en columna unit si existe'),
    ('nominal_value',           N'Valor nominal/teórico/objetivo (vs measured_value)'),
    ('overall_score',           N'Score global 0-100 (auditoría, evaluación, calidad)'),
    ('test_name',               N'Nombre identificativo del test'),
    ('weight_kg',               N'Peso en kilogramos'),
    ('file_size_bytes',         N'Tamaño del fichero en bytes'),
    ('duration_minutes',        N'Duración en minutos (cálculo entre started_at y ended_at o manual)'),
    ('estimated_hours',         N'Horas estimadas de trabajo (planificación)'),
    ('lead_time_days',          N'Tiempo de entrega en días (proveedor → cliente)'),
    ('sequence_order',          N'Orden secuencial en proceso (1=primero, N=último)'),

    -- Flags / status
    ('enabled',                 N'Flag activación funcional. 1=enabled, 0=disabled (distinto de is_active=soft-delete)'),
    ('is_critical',             N'Flag de criticidad. 1=crítico (escalación inmediata), 0=normal'),
    ('is_required',             N'Flag de obligatoriedad. 1=mandatory, 0=optional'),
    ('is_default',              N'Flag de valor por defecto en colección. 1=default, 0=alternativa'),
    ('is_published',            N'Flag de publicación. 1=visible público, 0=draft/borrador'),
    ('is_locked',               N'Flag de bloqueo. 1=no se puede modificar, 0=editable'),
    ('is_archived',             N'Flag de archivado. 1=archived (no aparece en UI activa), 0=actual'),
    ('is_approved',             N'Flag de aprobación. 1=approved L4+, 0=pendiente o rechazado'),

    -- Operations
    ('operation',               N'Operación realizada (INSERT|UPDATE|DELETE|SELECT). Audit trail'),
    ('operation_type',          N'Tipo de operación (business operation, no SQL). CHECK constraint'),
    ('incident_type',           N'Tipo de incidente. CHECK constraint con valores válidos'),
    ('revision',                N'Número de revisión (R0, R1...). Inmutable post-publicación'),

    -- Other
    ('timestamp',               N'Timestamp UTC genérico del evento. Variante histórica (created_at preferido)'),
    ('value',                   N'Valor del registro. Tipo varía según columna acompañante'),
    ('key_name',                N'Nombre identificativo de la clave en una tabla key-value'),
    ('key_value',               N'Valor asociado a la clave (suele ser texto/JSON)'),
    ('label',                   N'Etiqueta legible para UI'),
    ('color',                   N'Color hex (#RRGGBB) para UI'),
    ('icon',                    N'Nombre/key del icono Lucide React o similar'),
    ('language',                N'Código idioma ISO 639-1 (ca|es|en|pt)'),
    ('currency',                N'Código moneda ISO 4217 (EUR|USD)'),
    ('currency_code',           N'Código moneda ISO 4217'),
    ('country_code',            N'Código país ISO 3166-1 alpha-2'),
    ('phone',                   N'Teléfono. Encriptado AES-256 si PII'),
    ('email',                   N'Email. Encriptado/masked en vistas según rol'),
    ('url',                     N'URL completa http(s)'),
    ('json_payload',            N'Payload JSON estructurado. Validar JSON en CHECK constraint si crítico'),
    ('metadata',                N'Metadatos adicionales (JSON o texto)'),
    ('tags',                    N'Tags separados por coma o JSON array. Búsqueda full-text');

DECLARE @docs_added INT = 0;
DECLARE @col_name SYSNAME, @desc NVARCHAR(2000);
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT col_name, description FROM @descriptions;
OPEN cur;
FETCH NEXT FROM cur INTO @col_name, @desc;
WHILE @@FETCH_STATUS = 0
BEGIN
    DECLARE @sch SYSNAME, @tbl SYSNAME;
    DECLARE sub CURSOR LOCAL FAST_FORWARD FOR
        SELECT s.name, t.name FROM sys.columns c
        JOIN sys.tables t ON c.object_id = t.object_id
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE c.name = @col_name
          AND s.name NOT IN ('sys','INFORMATION_SCHEMA')
          AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description');
    OPEN sub;
    FETCH NEXT FROM sub INTO @sch, @tbl;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY EXEC dbo.sp_document_column @schema=@sch, @table=@tbl, @column=@col_name, @description=@desc; SET @docs_added=@docs_added+1; END TRY BEGIN CATCH END CATCH
        FETCH NEXT FROM sub INTO @sch, @tbl;
    END
    CLOSE sub; DEALLOCATE sub;
    FETCH NEXT FROM cur INTO @col_name, @desc;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'Docs V3: ' + CAST(@docs_added AS VARCHAR);
SELECT SUM(CASE WHEN description IS NOT NULL THEN 1 ELSE 0 END) AS documentadas, COUNT(*) AS total, CAST(100.0*SUM(CASE WHEN description IS NOT NULL THEN 1 ELSE 0 END)/COUNT(*) AS DECIMAL(5,1)) AS pct FROM dbo.v_data_dictionary;
GO
