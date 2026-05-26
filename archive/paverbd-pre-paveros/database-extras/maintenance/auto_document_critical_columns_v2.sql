-- Auto-documentación V2 — ampliación de patrones (subir cobertura de 38.8% a >70%)
-- Cierre estructural (no parche): añade descripciones reales por convención de nombre.

SET NOCOUNT ON;
USE PaverBD;
GO

PRINT '=== Auto-doc V2: nuevos patrones ===';
GO

DECLARE @descriptions TABLE (col_name SYSNAME, description NVARCHAR(2000));
INSERT INTO @descriptions VALUES
    -- Texto libre / metadatos
    ('notes',                   N'Notas libres del operador/responsable. Sin formato estructurado. Visible en UI'),
    ('description',             N'Descripción libre del registro (no estructurada). Indexable full-text si tiene FTS'),
    ('title',                   N'Título corto del registro (típicamente <100 chars). Usado en UIs de listado'),
    ('name',                    N'Nombre legible del registro. Usado en UIs y reportes'),
    ('reason',                  N'Motivo/razón explícita. Acompaña a campos de estado/status para trazabilidad'),
    ('comment',                 N'Comentario adicional libre, opcional'),
    ('comments',                N'Comentarios adicionales acumulativos (JSON o multiline)'),
    ('details',                 N'Detalles adicionales del registro (texto libre o JSON)'),

    -- Categorías / tipos
    ('category',                N'Categoría del registro. Valores definidos por CHECK constraint o lista en código'),
    ('subcategory',             N'Subcategoría. Hierarchical bajo category'),
    ('type',                    N'Tipo del registro. Valores definidos por CHECK constraint'),
    ('event_type',              N'Tipo de evento. CHECK constraint con valores válidos por tabla'),
    ('event_category',          N'Categoría del evento. Filtro principal en logs/auditoría'),
    ('entity_type',             N'Tipo de entidad referenciada en relación polimórfica (junto a entity_id)'),
    ('entity_id',               N'ID de la entidad polimórfica (interpretado según entity_type)'),
    ('source_type',             N'Tipo del origen del registro (manual, import, api, scheduled)'),
    ('source',                  N'Origen del registro. Texto libre o referencia a sistema externo'),
    ('action_type',             N'Tipo de acción ejecutada. CHECK constraint por tabla'),
    ('task_type',               N'Tipo de tarea de mantenimiento/calidad (preventiva, correctiva, predictiva)'),
    ('rule_name',               N'Nombre identificativo de la regla (negocio/validación)'),
    ('result',                  N'Resultado del proceso (OK | FAILED | PARTIAL | etc.). CHECK constraint'),

    -- Cantidades específicas
    ('total_cost_eur',          N'Coste total acumulado en euros (suma de subcomponentes)'),
    ('total_amount_eur',        N'Importe total en euros'),
    ('estimated_minutes',       N'Tiempo estimado en minutos (planning). Compara con actual_minutes'),
    ('actual_minutes',          N'Tiempo real medido en minutos'),
    ('quality_score',           N'Score de calidad 0-100. Definición varía por contexto (control plan, supplier...)'),

    -- Workflow / fechas extendidas
    ('expiry_date',             N'Fecha de caducidad (certificados, calibraciones, EPIs). DATE, NULL = sin caducar'),
    ('expires_at',              N'Timestamp UTC de expiración. Para sesiones/tokens/challenges'),
    ('resolved_at',             N'Timestamp UTC de resolución del problema. NULL = pendiente'),
    ('verified_at',             N'Timestamp UTC de verificación'),
    ('validated_at',            N'Timestamp UTC de validación'),
    ('performed_at',            N'Timestamp UTC en que se realizó la acción (medición, inspección, ejecución)'),
    ('observed_at',             N'Timestamp UTC del evento observado (real, distinto de created_at = registro)'),
    ('triggered_at',            N'Timestamp UTC en que se disparó el evento/alerta'),

    -- Refs FK adicionales
    ('product_id',              N'FK a commercial.products / engineering.products según contexto'),
    ('project_id',              N'FK a engineering.design_projects / commercial.commercial_projects'),
    ('of_id',                   N'FK a maintenance.manufacturing_orders. Variante corta de manufacturing_order_id'),
    ('order_id',                N'FK a una orden (work_order, client_order, manufacturing_order) según contexto'),
    ('responsible_id',          N'FK a box00_adn.staff. Responsable de la entidad'),
    ('validated_by',            N'FK al user que validó (auth.users / box00_adn.staff)'),
    ('verified_by',             N'FK al user que verificó'),
    ('performed_by',            N'FK al user que ejecutó la acción'),
    ('press_line_id',           N'FK a engineering.press_lines. Línea de prensas física'),
    ('audit_id',                N'FK a compliance.audits o maintenance.audit_ledger según contexto'),
    ('metric_id',               N'FK al catálogo de métricas (telemetry.metric_definitions)'),
    ('assigned_to',             N'FK a box00_adn.staff. Persona asignada (NULL = pendiente asignar)'),

    -- Métricas
    ('metric_name',             N'Nombre identificativo de la métrica'),
    ('metric_value',            N'Valor numérico de la métrica'),
    ('unit',                    N'Unidad de medida (mm, kg, °C, etc.)'),

    -- Quality / risk
    ('risk_level',              N'Nivel de riesgo (low|medium|high|critical). CHECK constraint'),
    ('root_cause',              N'Causa raíz identificada (texto). Pilar del ACR'),
    ('corrective_action',       N'Acción correctiva aplicada o planificada'),

    -- Versión y orden
    ('version',                 N'Número de versión del registro. Incremento manual o por trigger'),
    ('sort_order',              N'Orden numérico para presentación en UI. ASC default'),

    -- Schema/system fields
    ('schema_name',             N'Nombre del schema SQL Server referenciado'),
    ('table_name',              N'Nombre de la tabla SQL Server referenciada'),

    -- Files
    ('file_path',               N'Ruta relativa del fichero respecto a STORAGE_ROOT. NO almacenar rutas absolutas'),
    ('material_grade',          N'Grado del material (DIN/AISI). Ej: D2, H13, SKD11'),

    -- Logging
    ('error_message',           N'Mensaje de error capturado (text). Visible en logs/UI admin'),

    -- Temporal tables (SQL Server System-Versioned)
    ('SysStartTime',            N'SQL Server System-Versioned: inicio del periodo de validez de esta versión'),
    ('SysEndTime',              N'SQL Server System-Versioned: fin del periodo de validez (9999-12-31 = current)'),
    ('sys_start_time',          N'SQL Server System-Versioned: inicio del periodo (variante snake_case)'),
    ('sys_end_time',            N'SQL Server System-Versioned: fin del periodo (variante snake_case)'),

    -- Otros
    ('created_date',            N'Fecha de creación (DATE, sin hora). Variante histórica de created_at'),
    ('modified_date',           N'Fecha de última modificación (DATE)');

DECLARE @docs_added INT = 0;
DECLARE @col_name SYSNAME, @desc NVARCHAR(2000);
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT col_name, description FROM @descriptions;
OPEN cur;
FETCH NEXT FROM cur INTO @col_name, @desc;

WHILE @@FETCH_STATUS = 0
BEGIN
    DECLARE @sch SYSNAME, @tbl SYSNAME;
    DECLARE sub CURSOR LOCAL FAST_FORWARD FOR
        SELECT s.name, t.name
        FROM sys.columns c
        JOIN sys.tables t ON c.object_id = t.object_id
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE c.name = @col_name
          AND s.name NOT IN ('sys','INFORMATION_SCHEMA')
          AND NOT EXISTS (
              SELECT 1 FROM sys.extended_properties ep
              WHERE ep.major_id = c.object_id
                AND ep.minor_id = c.column_id
                AND ep.name = 'MS_Description'
          );
    OPEN sub;
    FETCH NEXT FROM sub INTO @sch, @tbl;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            EXEC dbo.sp_document_column @schema=@sch, @table=@tbl, @column=@col_name, @description=@desc;
            SET @docs_added = @docs_added + 1;
        END TRY BEGIN CATCH
        END CATCH
        FETCH NEXT FROM sub INTO @sch, @tbl;
    END
    CLOSE sub; DEALLOCATE sub;
    FETCH NEXT FROM cur INTO @col_name, @desc;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'Docs añadidos esta pasada: ' + CAST(@docs_added AS VARCHAR);

-- Cobertura
SELECT
    SUM(CASE WHEN description IS NOT NULL THEN 1 ELSE 0 END) AS documentadas,
    COUNT(*) AS total,
    CAST(100.0 * SUM(CASE WHEN description IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS pct
FROM dbo.v_data_dictionary;
GO
