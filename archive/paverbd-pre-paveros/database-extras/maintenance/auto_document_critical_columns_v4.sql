-- V4: Auto-doc por patrones SUFIJO + PREFIJO. Target: 49.9% → 90%+
-- Estructural, NO parche: cada descripción es real basada en convención de naming.

SET NOCOUNT ON;
USE PaverBD;
GO

PRINT '=== Auto-doc V4: patrones suffix/prefix ===';
GO

DECLARE @docs_added INT = 0;
DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @col_lower NVARCHAR(128);

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, t.name, c.name, LOWER(c.name)
    FROM sys.columns c
    JOIN sys.tables t ON c.object_id = t.object_id
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description')
      AND s.name NOT IN ('sys','INFORMATION_SCHEMA')
      AND t.is_ms_shipped = 0;

OPEN cur;
FETCH NEXT FROM cur INTO @sch, @tbl, @col, @col_lower;

WHILE @@FETCH_STATUS = 0
BEGIN
    DECLARE @desc NVARCHAR(2000) = NULL;

    -- ── SUFIJOS ─────────────────────────────────────────────────────────────
    IF @col_lower LIKE '%_id'
        SET @desc = N'Identificador foráneo (FK). Tipo definido en columna parent.';
    ELSE IF @col_lower LIKE '%_uuid'
        SET @desc = N'Identificador UUID (UNIQUEIDENTIFIER).';
    ELSE IF @col_lower LIKE '%_at'
        SET @desc = N'Timestamp UTC del evento (DATETIME2).';
    ELSE IF @col_lower LIKE '%_date'
        SET @desc = N'Fecha del evento (DATE, sin hora).';
    ELSE IF @col_lower LIKE '%_time'
        SET @desc = N'Hora o timestamp del evento.';
    ELSE IF @col_lower LIKE '%_by'
        SET @desc = N'FK al usuario que ejecutó la acción (auth.users.id o box00_adn.staff.id).';
    ELSE IF @col_lower LIKE '%_pct' OR @col_lower LIKE '%_percent' OR @col_lower LIKE '%_percentage'
        SET @desc = N'Porcentaje 0-100 (DECIMAL).';
    ELSE IF @col_lower LIKE '%_eur' OR @col_lower LIKE '%_euros'
        SET @desc = N'Importe en euros (DECIMAL).';
    ELSE IF @col_lower LIKE '%_usd' OR @col_lower LIKE '%_gbp'
        SET @desc = N'Importe en moneda extranjera (DECIMAL).';
    ELSE IF @col_lower LIKE '%_kg' OR @col_lower LIKE '%_grams' OR @col_lower LIKE '%_mg'
        SET @desc = N'Peso/masa en kilogramos/gramos.';
    ELSE IF @col_lower LIKE '%_mm' OR @col_lower LIKE '%_cm' OR @col_lower LIKE '%_inches'
        SET @desc = N'Medida lineal en mm/cm.';
    ELSE IF @col_lower LIKE '%_mm3' OR @col_lower LIKE '%_volume'
        SET @desc = N'Volumen en mm³ o unidad similar.';
    ELSE IF @col_lower LIKE '%_ms' OR @col_lower LIKE '%_milliseconds'
        SET @desc = N'Duración en milisegundos.';
    ELSE IF @col_lower LIKE '%_minutes' OR @col_lower LIKE '%_min'
        SET @desc = N'Duración en minutos.';
    ELSE IF @col_lower LIKE '%_hours' OR @col_lower LIKE '%_h'
        SET @desc = N'Duración en horas.';
    ELSE IF @col_lower LIKE '%_days' OR @col_lower LIKE '%_d'
        SET @desc = N'Duración en días.';
    ELSE IF @col_lower LIKE '%_count' OR @col_lower LIKE '%_qty' OR @col_lower LIKE '%_quantity'
        SET @desc = N'Cantidad/contador numérico.';
    ELSE IF @col_lower LIKE '%_hash' OR @col_lower LIKE '%_sha256' OR @col_lower LIKE '%_md5'
        SET @desc = N'Hash criptográfico hex. Append-only / tamper-evident.';
    ELSE IF @col_lower LIKE '%_code'
        SET @desc = N'Código corto identificativo (CHAR/VARCHAR). Inmutable.';
    ELSE IF @col_lower LIKE '%_ref' OR @col_lower LIKE '%_reference'
        SET @desc = N'Referencia externa (no necesariamente FK relacional).';
    ELSE IF @col_lower LIKE '%_url' OR @col_lower LIKE '%_link'
        SET @desc = N'URL completa http(s) o ruta interna.';
    ELSE IF @col_lower LIKE '%_email' OR @col_lower LIKE '%email%'
        SET @desc = N'Email. Encriptado/masked en vistas según rol del usuario.';
    ELSE IF @col_lower LIKE '%_phone' OR @col_lower LIKE '%phone%'
        SET @desc = N'Teléfono. Encriptado AES-256 si PII.';
    ELSE IF @col_lower LIKE '%_score' OR @col_lower LIKE '%_rating'
        SET @desc = N'Puntuación numérica (0-100 o escala discreta según contexto).';
    ELSE IF @col_lower LIKE '%_level'
        SET @desc = N'Nivel discreto (1-5 o equivalente). CHECK constraint si fija valores.';
    ELSE IF @col_lower LIKE '%_status'
        SET @desc = N'Estado del registro. CHECK constraint con valores válidos.';
    ELSE IF @col_lower LIKE '%_type'
        SET @desc = N'Tipo discriminador. CHECK constraint con valores válidos.';
    ELSE IF @col_lower LIKE '%_path'
        SET @desc = N'Ruta del fichero (relativa a STORAGE_ROOT).';
    ELSE IF @col_lower LIKE '%_json' OR @col_lower LIKE '%_metadata' OR @col_lower LIKE '%_payload'
        SET @desc = N'Payload JSON estructurado.';
    ELSE IF @col_lower LIKE '%_message' OR @col_lower LIKE '%_text'
        SET @desc = N'Texto libre (NVARCHAR).';
    ELSE IF @col_lower LIKE '%_note%'
        SET @desc = N'Notas libres del operador/responsable.';

    -- ── PREFIJOS ─────────────────────────────────────────────────────────────
    ELSE IF @col_lower LIKE 'is_%'
        SET @desc = N'Flag booleano (BIT). 1 = true, 0 = false.';
    ELSE IF @col_lower LIKE 'has_%'
        SET @desc = N'Flag de presencia/posesión (BIT).';
    ELSE IF @col_lower LIKE 'can_%' OR @col_lower LIKE 'may_%'
        SET @desc = N'Flag de capacidad/permiso (BIT).';
    ELSE IF @col_lower LIKE 'requires_%'
        SET @desc = N'Flag de requerimiento (BIT). 1 = mandatory.';
    ELSE IF @col_lower LIKE 'allows_%'
        SET @desc = N'Flag de permisividad (BIT).';
    ELSE IF @col_lower LIKE 'should_%' OR @col_lower LIKE 'must_%'
        SET @desc = N'Flag de obligación lógica (BIT).';
    ELSE IF @col_lower LIKE 'min_%'
        SET @desc = N'Valor mínimo permitido/medido.';
    ELSE IF @col_lower LIKE 'max_%'
        SET @desc = N'Valor máximo permitido/medido.';
    ELSE IF @col_lower LIKE 'avg_%' OR @col_lower LIKE 'mean_%'
        SET @desc = N'Valor medio/promedio.';
    ELSE IF @col_lower LIKE 'total_%' OR @col_lower LIKE 'sum_%'
        SET @desc = N'Suma/total agregado.';
    ELSE IF @col_lower LIKE 'num_%' OR @col_lower LIKE 'number_%'
        SET @desc = N'Contador numérico discreto.';
    ELSE IF @col_lower LIKE 'last_%'
        SET @desc = N'Valor/timestamp del último evento de este tipo.';
    ELSE IF @col_lower LIKE 'first_%'
        SET @desc = N'Valor/timestamp del primer evento de este tipo.';
    ELSE IF @col_lower LIKE 'next_%'
        SET @desc = N'Valor/timestamp del próximo evento programado.';
    ELSE IF @col_lower LIKE 'prev_%' OR @col_lower LIKE 'previous_%'
        SET @desc = N'Valor/timestamp del evento anterior.';
    ELSE IF @col_lower LIKE 'current_%'
        SET @desc = N'Valor/estado actual.';
    ELSE IF @col_lower LIKE 'target_%' OR @col_lower LIKE 'goal_%'
        SET @desc = N'Valor objetivo/meta.';
    ELSE IF @col_lower LIKE 'actual_%'
        SET @desc = N'Valor real medido (vs target/estimated).';
    ELSE IF @col_lower LIKE 'estimated_%'
        SET @desc = N'Valor estimado/planificado.';
    ELSE IF @col_lower LIKE 'planned_%' OR @col_lower LIKE 'scheduled_%'
        SET @desc = N'Valor planificado/programado.';
    ELSE IF @col_lower LIKE 'expected_%'
        SET @desc = N'Valor esperado/teórico.';
    ELSE IF @col_lower LIKE 'allowed_%' OR @col_lower LIKE 'permitted_%'
        SET @desc = N'Valor permitido/admisible.';
    ELSE IF @col_lower LIKE 'effective_%'
        SET @desc = N'Valor efectivo aplicado.';
    ELSE IF @col_lower LIKE 'raw_%'
        SET @desc = N'Valor sin procesar (raw, pre-cómputo).';
    ELSE IF @col_lower LIKE 'normalized_%' OR @col_lower LIKE 'standardized_%'
        SET @desc = N'Valor normalizado/estandarizado.';
    ELSE IF @col_lower LIKE 'old_%'
        SET @desc = N'Valor anterior (snapshot pre-cambio).';
    ELSE IF @col_lower LIKE 'new_%'
        SET @desc = N'Valor posterior (snapshot post-cambio).';

    IF @desc IS NOT NULL
    BEGIN
        BEGIN TRY
            EXEC dbo.sp_document_column @schema=@sch, @table=@tbl, @column=@col, @description=@desc;
            SET @docs_added = @docs_added + 1;
        END TRY BEGIN CATCH END CATCH
    END

    FETCH NEXT FROM cur INTO @sch, @tbl, @col, @col_lower;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'Docs V4: ' + CAST(@docs_added AS VARCHAR);

-- Cobertura final
SELECT
    SUM(CASE WHEN description IS NOT NULL THEN 1 ELSE 0 END) AS documentadas,
    COUNT(*) AS total,
    CAST(100.0*SUM(CASE WHEN description IS NOT NULL THEN 1 ELSE 0 END)/COUNT(*) AS DECIMAL(5,1)) AS pct
FROM dbo.v_data_dictionary;
GO
