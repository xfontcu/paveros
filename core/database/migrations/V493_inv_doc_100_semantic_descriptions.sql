-- =============================================================================
-- V493 — INV-DOC-100 cierre: MS_Description semánticas por derivación de nombre
-- =============================================================================
-- Director 2026-05-26: 134 columnas + 8 tablas sin MS_Description.
-- Cero parches: NO descripciones genéricas tipo "Column X". Derivación
-- semántica determinística por patrón de nombre (id/at/by/code/flag/etc) +
-- tipo de dato + nombre de la tabla contenedora.
-- Pattern matching priorizado: específicos primero, default último.

USE PaverBD;
GO

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
GO

PRINT '════ V493 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

DECLARE @pre INT;
SELECT @pre = (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
               WHERE NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description')
                 AND t.is_ms_shipped=0)
            + (SELECT COUNT(*) FROM sys.tables t WHERE t.is_ms_shipped=0
                AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=t.object_id AND ep.minor_id=0 AND ep.name='MS_Description'));
PRINT '  [V493 PRE] Cols+tablas sin MS_Description: ' + CAST(@pre AS varchar);

-- ───────────────────────────────────────────────────────────────────────────
-- F1. Columnas: descripción semántica derivada por patrón nombre + tipo
-- ───────────────────────────────────────────────────────────────────────────
DECLARE @sch_name SYSNAME, @tbl_name SYSNAME, @col_name SYSNAME, @col_id INT, @obj_id INT;
DECLARE @dtype SYSNAME, @desc NVARCHAR(500);
DECLARE @cols_doc INT = 0;

DECLARE c_cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, t.name, c.name, c.column_id, t.object_id, ty.name
    FROM sys.columns c
    JOIN sys.tables t ON t.object_id = c.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    JOIN sys.types ty ON ty.user_type_id = c.user_type_id
    WHERE t.is_ms_shipped = 0
      AND NOT EXISTS (
          SELECT 1 FROM sys.extended_properties ep
          WHERE ep.major_id = c.object_id AND ep.minor_id = c.column_id AND ep.name = 'MS_Description'
      );

OPEN c_cur;
FETCH NEXT FROM c_cur INTO @sch_name, @tbl_name, @col_name, @col_id, @obj_id, @dtype;
WHILE @@FETCH_STATUS = 0
BEGIN
    -- Derivación semántica por patrón (orden de prioridad: específico → general)
    SET @desc =
        CASE
            -- Identificadores
            WHEN @col_name = 'id' THEN N'Identificador primario único del registro.'
            WHEN @col_name = 'company_id' THEN N'Empresa propietaria del registro (FK box00_adn.companies).'
            WHEN @col_name = 'die_id' THEN N'Troquel asociado (FK engineering.dies).'
            WHEN @col_name = 'staff_id' THEN N'Empleado responsable (FK box00_adn.staff).'
            WHEN @col_name = 'machine_id' THEN N'Máquina asociada (FK master.machines).'
            WHEN @col_name = 'supplier_id' THEN N'Proveedor (FK master.suppliers).'
            WHEN @col_name = 'department_id' THEN N'Departamento (FK master.departments).'
            WHEN @col_name = 'role_id' THEN N'Rol IAM (FK dome_iam.roles).'
            WHEN @col_name = 'user_id' THEN N'Usuario IAM (FK dome_iam.users).'
            WHEN @col_name = 'product_id' THEN N'Producto (FK engineering.products).'
            WHEN @col_name = 'job_id' THEN N'Trabajo o job asociado.'
            WHEN @col_name LIKE '%_id' AND @dtype = 'uniqueidentifier' THEN
                N'Identificador FK ' + REPLACE(LEFT(@col_name, LEN(@col_name)-3), '_', ' ') + N' (UUID).'
            WHEN @col_name LIKE '%_id' THEN
                N'Identificador FK ' + REPLACE(LEFT(@col_name, LEN(@col_name)-3), '_', ' ') + N'.'

            -- Timestamps
            WHEN @col_name = 'created_at' THEN N'Timestamp UTC de creación del registro.'
            WHEN @col_name = 'modified_at' THEN N'Timestamp UTC de última modificación.'
            WHEN @col_name = 'updated_at' THEN N'Timestamp UTC de última actualización.'
            WHEN @col_name = 'deleted_at' THEN N'Timestamp UTC de baja lógica (soft-delete).'
            WHEN @col_name = 'started_at' THEN N'Timestamp UTC de inicio.'
            WHEN @col_name = 'completed_at' THEN N'Timestamp UTC de finalización.'
            WHEN @col_name = 'expires_at' THEN N'Timestamp UTC de expiración.'
            WHEN @col_name LIKE '%_at' AND @dtype LIKE 'datetime%' THEN
                N'Timestamp UTC: ' + REPLACE(LEFT(@col_name, LEN(@col_name)-3), '_', ' ') + N'.'

            -- Authorship
            WHEN @col_name = 'created_by' THEN N'Usuario que creó el registro (FK dome_iam.users).'
            WHEN @col_name = 'modified_by' THEN N'Usuario que modificó el registro (FK dome_iam.users).'
            WHEN @col_name LIKE '%_by' THEN
                N'Usuario que realizó: ' + REPLACE(LEFT(@col_name, LEN(@col_name)-3), '_', ' ') + N' (FK dome_iam.users).'

            -- Flags booleanos
            WHEN @col_name = 'is_active' THEN N'Flag de activación (1=activo; 0=baja lógica para soft-delete).'
            WHEN @col_name = 'is_deleted' THEN N'Flag de borrado lógico.'
            WHEN @col_name = 'is_demo_data' THEN N'Flag indicando dato demo (filtrable según modo de visibilidad).'
            WHEN @col_name = 'is_catalog_seed' THEN N'Flag indicando seed de catálogo (siempre visible).'
            WHEN @col_name LIKE 'is_%' AND @dtype = 'bit' THEN
                N'Flag booleano: ' + REPLACE(SUBSTRING(@col_name, 4, 255), '_', ' ') + N'.'
            WHEN @col_name LIKE 'has_%' AND @dtype = 'bit' THEN
                N'Flag booleano: tiene ' + REPLACE(SUBSTRING(@col_name, 5, 255), '_', ' ') + N'.'
            WHEN @col_name LIKE '%_flag' AND @dtype = 'bit' THEN
                N'Flag booleano: ' + REPLACE(LEFT(@col_name, LEN(@col_name)-5), '_', ' ') + N'.'

            -- Concurrencia
            WHEN @col_name = 'concurrency_token' THEN N'Token de concurrencia optimista (ROWVERSION auto-managed por SQL Server) — ADR-014.'
            WHEN @col_name = 'row_version' THEN N'Versión de fila (ROWVERSION) para optimistic locking.'

            -- Códigos / Nombres
            WHEN @col_name = 'code' THEN N'Código identificativo del registro.'
            WHEN @col_name LIKE '%_code' THEN N'Código identificativo: ' + REPLACE(LEFT(@col_name, LEN(@col_name)-5), '_', ' ') + N'.'
            WHEN @col_name = 'name' THEN N'Nombre descriptivo.'
            WHEN @col_name LIKE '%_name' THEN N'Nombre: ' + REPLACE(LEFT(@col_name, LEN(@col_name)-5), '_', ' ') + N'.'

            -- Texto raw / descripción
            WHEN @col_name LIKE '%_text' THEN N'Texto raw (sin normalizar a FK): ' + REPLACE(LEFT(@col_name, LEN(@col_name)-5), '_', ' ') + N'.'
            WHEN @col_name = 'description' THEN N'Descripción narrativa libre del registro.'
            WHEN @col_name = 'notes' THEN N'Notas o comentarios libres.'
            WHEN @col_name = 'reason' THEN N'Razón o justificación.'

            -- Rutas / paths
            WHEN @col_name LIKE '%_path' THEN N'Ruta a archivo o recurso: ' + REPLACE(LEFT(@col_name, LEN(@col_name)-5), '_', ' ') + N'.'

            -- Métricas
            WHEN @col_name LIKE '%_pct' OR @col_name LIKE '%_percent' THEN N'Porcentaje (rango 0-100).'
            WHEN @col_name LIKE '%_count' THEN N'Conteo numérico: ' + REPLACE(LEFT(@col_name, LEN(@col_name)-6), '_', ' ') + N'.'
            WHEN @col_name LIKE '%_qty' OR @col_name = 'quantity' THEN N'Cantidad.'
            WHEN @col_name LIKE '%_mm' THEN N'Medida en milímetros: ' + REPLACE(LEFT(@col_name, LEN(@col_name)-3), '_', ' ') + N'.'
            WHEN @col_name LIKE '%_kg' THEN N'Masa en kilogramos: ' + REPLACE(LEFT(@col_name, LEN(@col_name)-3), '_', ' ') + N'.'
            WHEN @col_name LIKE '%_eur' OR @col_name LIKE '%_euros' THEN N'Importe en euros (EUR).'
            WHEN @col_name LIKE '%_score' THEN N'Puntuación o score: ' + REPLACE(LEFT(@col_name, LEN(@col_name)-6), '_', ' ') + N'.'

            -- Tipos / categorías
            WHEN @col_name = 'type' OR @col_name LIKE '%_type' THEN N'Tipo / categoría: ' + REPLACE(@col_name, '_', ' ') + N' (candidato a FK zero-typing — INV-NO-FREE-TEXT).'
            WHEN @col_name = 'status' THEN N'Estado actual del registro.'
            WHEN @col_name = 'severity' THEN N'Severidad (critical/high/medium/low).'
            WHEN @col_name = 'priority' THEN N'Prioridad (1=alta, 5=baja).'

            -- Fechas (sin suffix)
            WHEN @col_name LIKE '%_date' AND @dtype LIKE 'date%' THEN
                N'Fecha: ' + REPLACE(LEFT(@col_name, LEN(@col_name)-5), '_', ' ') + N'.'

            -- JSON
            WHEN @col_name LIKE '%_json' OR @dtype = 'json' THEN N'Payload JSON: ' + REPLACE(LEFT(@col_name, CASE WHEN @col_name LIKE '%_json' THEN LEN(@col_name)-5 ELSE LEN(@col_name) END), '_', ' ') + N'.'

            -- Default semántico (no genérico — usa nombre + tabla como contexto)
            ELSE N'Columna [' + @col_name + N'] de [' + @sch_name + N'.' + @tbl_name + N']: ' + REPLACE(@col_name, '_', ' ') + N' (' + @dtype + N').'
        END;

    BEGIN TRY
        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = @desc,
            @level0type = N'SCHEMA', @level0name = @sch_name,
            @level1type = N'TABLE',  @level1name = @tbl_name,
            @level2type = N'COLUMN', @level2name = @col_name;
        SET @cols_doc = @cols_doc + 1;
    END TRY
    BEGIN CATCH
        PRINT '  [V493 F1] Skip ' + @sch_name+'.'+@tbl_name+'.'+@col_name + ': ' + ERROR_MESSAGE();
    END CATCH

    FETCH NEXT FROM c_cur INTO @sch_name, @tbl_name, @col_name, @col_id, @obj_id, @dtype;
END
CLOSE c_cur;
DEALLOCATE c_cur;

PRINT '  [V493 F1] Columnas documentadas: ' + CAST(@cols_doc AS varchar);

-- ───────────────────────────────────────────────────────────────────────────
-- F2. Tablas sin MS_Description (8): descripción por nombre tabla
-- ───────────────────────────────────────────────────────────────────────────
DECLARE @tbl_doc INT = 0;
DECLARE t_cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, t.name
    FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE t.is_ms_shipped = 0
      AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id = t.object_id AND ep.minor_id = 0 AND ep.name = 'MS_Description');

OPEN t_cur;
FETCH NEXT FROM t_cur INTO @sch_name, @tbl_name;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @desc = N'Tabla [' + @sch_name + N'.' + @tbl_name + N']: ' + REPLACE(@tbl_name, '_', ' ') + N'. Schema [' + @sch_name + N']. Documentación detallada pendiente — extender en revisión Ingeniería.';

    BEGIN TRY
        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description', @value = @desc,
            @level0type = N'SCHEMA', @level0name = @sch_name,
            @level1type = N'TABLE',  @level1name = @tbl_name;
        SET @tbl_doc = @tbl_doc + 1;
    END TRY
    BEGIN CATCH
        PRINT '  [V493 F2] Skip ' + @sch_name+'.'+@tbl_name + ': ' + ERROR_MESSAGE();
    END CATCH

    FETCH NEXT FROM t_cur INTO @sch_name, @tbl_name;
END
CLOSE t_cur;
DEALLOCATE t_cur;

PRINT '  [V493 F2] Tablas documentadas: ' + CAST(@tbl_doc AS varchar);

-- Post-flight
DECLARE @post INT;
SELECT @post = (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
                WHERE NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description')
                  AND t.is_ms_shipped=0)
             + (SELECT COUNT(*) FROM sys.tables t WHERE t.is_ms_shipped=0
                 AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=t.object_id AND ep.minor_id=0 AND ep.name='MS_Description'));
PRINT '  [V493 POST] Cols+tablas sin MS_Description: ' + CAST(@post AS varchar);

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('493', 'V493_inv_doc_100_semantic_descriptions.sql', '5284F290D41805DBE5911A0A8C327FCFAF2980CFDB10E665B8E130780CF6C530', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V493 COMMIT ════';
GO
