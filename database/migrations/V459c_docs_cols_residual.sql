-- V459c — Docs MS_Description en TODAS las cols restantes (genérico por convención)
SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON;
USE PaverBD;

DECLARE @add INT = 0, @err INT = 0;

DECLARE @s SYSNAME, @t SYSNAME, @c SYSNAME, @cid INT, @oid INT, @desc NVARCHAR(2000);

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT sc.name AS sch, t.name AS tbl, c.name AS col, c.column_id, t.object_id
    FROM sys.columns c
    JOIN sys.tables t ON c.object_id=t.object_id
    JOIN sys.schemas sc ON sc.schema_id=t.schema_id
    WHERE t.is_ms_shipped=0 AND sc.name NOT IN ('sys','INFORMATION_SCHEMA')
      AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep
                      WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description')
    ORDER BY sc.name, t.name, c.column_id;

OPEN cur; FETCH NEXT FROM cur INTO @s, @t, @c, @cid, @oid;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        -- Descripción genérica por convención de nombre
        SET @desc = CASE
            WHEN @c = 'id' THEN N'PK identidad.'
            WHEN @c LIKE '%_id' AND @c LIKE 'company_id' THEN N'FK box00_adn.companies tenant. RLS filtra.'
            WHEN @c LIKE '%_id' THEN N'FK referencia entidad relacionada (' + REPLACE(@c,'_id','') + N').'
            WHEN @c IN ('created_at','modified_at','applied_at','processed_at','approved_at','reviewed_at','detected_at','start_time','end_time','event_at','sent_at','received_at','qc_at') THEN N'Timestamp UTC del evento.'
            WHEN @c IN ('created_by','modified_by','approved_by','reviewed_by','applied_by','sent_by','event_by','requested_by','imported_by','qc_inspector_id','inspector_id') THEN N'FK staff responsable del evento.'
            WHEN @c IN ('status','state','approval_status','verdict','aggregate_verdict','validation_status') THEN N'Estado actual del item (CHECK constraint).'
            WHEN @c IN ('reason','rejection_reason','revoke_reason','violation_reason','validation_reason','rationale') THEN N'Texto motivo o justificación.'
            WHEN @c IN ('description','notes','comment','observations','message','error_message') THEN N'Texto libre informativo.'
            WHEN @c IN ('priority','rank','order','sequence') THEN N'Orden o prioridad numérica.'
            WHEN @c IN ('quantity','amount','count','total','qty') OR @c LIKE 'count_%' OR @c LIKE '%_count' OR @c LIKE 'n_%' THEN N'Cantidad o conteo numérico.'
            WHEN @c IN ('score','rating','confidence','accuracy','impact','impact_pct','improvement_score') THEN N'Métrica de scoring 0-100 o 0-1.'
            WHEN @c LIKE '%_pct' OR @c LIKE '%_percent' THEN N'Porcentaje 0-100.'
            WHEN @c LIKE 'is_%' THEN N'Flag booleano.'
            WHEN @c LIKE '%_at' THEN N'Timestamp UTC.'
            WHEN @c LIKE '%_by' THEN N'FK staff.'
            WHEN @c LIKE '%name' OR @c LIKE 'name%' THEN N'Nombre/identificador legible.'
            WHEN @c LIKE '%path' OR @c LIKE 'path%' THEN N'Ruta de archivo o URL.'
            WHEN @c LIKE '%json' OR @c LIKE '%_json' THEN N'Payload JSON serializado.'
            WHEN @c LIKE '%_content' OR @c LIKE 'content%' THEN N'Contenido textual largo.'
            WHEN @c LIKE '%_eur' OR @c LIKE '%_euros' THEN N'Importe en EUR (DECIMAL).'
            WHEN @c LIKE '%_minutes' THEN N'Duración en minutos.'
            WHEN @c LIKE '%_seconds' OR @c LIKE '%_ms' THEN N'Duración en segundos/ms.'
            WHEN @c LIKE '%_hash' OR @c LIKE 'hash%' THEN N'Hash criptográfico de integridad.'
            WHEN @c LIKE '%_type' OR @c LIKE 'type%' THEN N'Categoría/tipo del registro.'
            WHEN @c LIKE '%_code' OR @c LIKE 'code%' THEN N'Código identificador semántico.'
            ELSE N'Columna ' + @c + N' de tabla ' + @s + N'.' + @t + N'.'
        END;

        EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=@desc,
            @level0type=N'SCHEMA', @level0name=@s,
            @level1type=N'TABLE', @level1name=@t,
            @level2type=N'COLUMN', @level2name=@c;
        SET @add += 1;
    END TRY
    BEGIN CATCH SET @err += 1; END CATCH;
    FETCH NEXT FROM cur INTO @s, @t, @c, @cid, @oid;
END
CLOSE cur; DEALLOCATE cur;

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='459c')
    INSERT INTO dbo.migration_history (version,script_name,checksum,applied_by,applied_at,success)
    VALUES ('459c','V459c_docs_cols_residual.sql','sha256:pending',SUSER_SNAME(),SYSDATETIME(),1);

SELECT 'V459c' AS k, @add AS added, @err AS errors;
GO
