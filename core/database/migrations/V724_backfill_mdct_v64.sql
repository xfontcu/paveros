-- ============================================================
-- V724 - Backfill mdct_code_v64 en maintenance.spare_part_inventory
-- Ref spec: MDCT v6.4 section 4.2.6 (formato canonico POS-TRQ-REV-LOT)
--           MDCT v6.4 section 4.3.1  (rangos posicion numerica)
--
-- Transforma 64 filas de 4 formatos divergentes al formato canonico v6.4:
--   FORMAT A: REC-M-{TRQ}-{POS}-{SEQ}   -> extrae TRQ=seg3, POS=seg4, REV=00, LOT=00
--   FORMAT B: {POS}-{REV}-{TRQ}-{LOT}   -> swap seg2/seg3 (POS ya numerica 4 dig)
--   FORMAT C: POS##-{REV}-M{TRQ}        -> v64_code resuelto (equivale a Formato D)
--   FORMAT D: {L}{NN}-{REV}-{TRQ}-{LOT} -> POS con prefijo letra -> mapping numerico
--
-- MAPPING LETRA->NUMERICO (decision Director 2026-06-04: migrar a spec 4.3.1)
-- Basado en master.code_position_rules (consultado 2026-06-04 sobre PaverBD V717):
--
--   Prefijo | Rango MDCT | Componente          | Mapping
--   --------|------------|---------------------|---------------------------
--   C       | 2500-2599  | Columna de guiado   | C001->2500, C002->2501, Cnnn->2499+n
--   D       | 2600-2699  | Casquillo de guiado | D001->2600, D002->2601, Dnnn->2599+n
--   E       | 2000-2099  | Extractor/Pisador   | E001->2000, Ennn->1999+n
--   G       | 1600-1699  | Guia                | G001->1600, Gnnn->1599+n (no en datos hoy)
--   H       | 1100-1199  | Plancha porta-mat   | H001->1100, Hnnn->1099+n (no en datos hoy)
--   M       | 1000-1099  | Matriz              | M001->1000, Mnnn->999+n  (no en datos hoy)
--   N       | 2800-2899  | Elem. normalizado   | N001->2800, Nnnn->2799+n (no en datos hoy)
--   P       | 3200-3299  | Punzon              | P001->3200, P002->3201, Pnnn->3199+n
--   R       | 1500-1599  | Resorte/Muelle      | R001->1500, Rnnn->1499+n (no en datos hoy)
--   S       | 1200-1299  | Sufridera           | S001->1200, Snnn->1199+n (no en datos hoy)
--   T       | 2700-2799  | Tope/Limitador      | T001->2700, Tnnn->2699+n (no en datos hoy)
--   X       | 3500-3999  | Pieza especial      | X001->3500, Xnnn->3499+n (no en datos hoy)
--
-- Formula generica: num_pos = range_min + (seq_num - 1)
--   donde seq_num = CAST(SUBSTRING(pos_alpha, 2, LEN) AS INT)
--   y range_min proviene de master.code_position_rules.mdct_position_min por prefijo
--
-- ATENCION: PENDIENTE Director ratifica mapping antes de @apply=1
--   El mapeo lineal (P001->3200, P002->3201...) asume que el numero
--   secuencial en la convencion letra ES el ordinal de posicion dentro
--   del troquel. Si la empresa usa otra logica de numeracion interna,
--   el Director debe confirmar o proveer tabla de equivalencias manual.
--   Prefijos sin datos hoy: G/H/M/N/R/S/T/X - mapping incluido por completitud.
--
-- Patron iteracion: TRY/CATCH por fila SIN TRAN global con XACT_ABORT ON
--   (memoria feedback_no_global_tran_iteraciones_xact_abort - leccion V545)
--
-- Nota implementacion: el cuerpo del backfill se ejecuta via sp_executesql
--   para evitar error parse "columna mdct_code_v64 no valida" cuando la
--   columna no existe aun (columna existe solo tras V723). DRY-RUN siempre
--   pasa la pre-validacion sin tocar la columna en parse time.
--
-- die_components tiene 0 filas hoy: no requiere backfill (solo V723 ADD COL).
--
-- ESTADO : DRY-RUN (@apply = 0). NO APLICAR sin orden Director.
--          ADICIONALMENTE: Director debe ratificar mapping letra->numerico.
-- AUTOR  : Sonnet (Claude Code) 2026-06-04
-- PILAR  : Pilar 10 MDCT al 100%
-- PREV   : V723_add_mdct_code_v64_column.sql
-- NEXT   : V725_trigger_inv_mdct_v64.sql
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

PRINT '--- V724 backfill_mdct_v64 --- DRY-RUN ---';
GO

DECLARE @apply BIT = 0;

-- Pre-validacion: V723 aplicada (sys.columns no toca mdct_code_v64 en parse time)
DECLARE @v723_ok INT;
SELECT @v723_ok = COUNT(1) FROM dbo.migration_history WHERE version = '723';

DECLARE @col_spi_ok INT;
SELECT @col_spi_ok = COUNT(1)
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
JOIN sys.schemas s ON t.schema_id = s.schema_id
WHERE s.name = 'maintenance' AND t.name = 'spare_part_inventory'
  AND c.name = 'mdct_code_v64';

DECLARE @fn_ok INT;
SELECT @fn_ok = CASE WHEN OBJECT_ID('dbo.fn_validate_mdct_v64', 'FN') IS NOT NULL THEN 1 ELSE 0 END;

IF @v723_ok = 0
BEGIN
    PRINT '[ERROR] V723 no aplicada en migration_history.';
    RAISERROR('V724-PRE: V723 no aplicada', 16, 1);
END
ELSE IF @col_spi_ok = 0
BEGIN
    PRINT '[ERROR] Columna mdct_code_v64 no existe en spare_part_inventory (V723 no ejecutada).';
    RAISERROR('V724-PRE: columna mdct_code_v64 ausente', 16, 1);
END
ELSE IF @fn_ok = 0
BEGIN
    PRINT '[ERROR] dbo.fn_validate_mdct_v64 no existe (V722 no ejecutada).';
    RAISERROR('V724-PRE: fn_validate_mdct_v64 ausente', 16, 1);
END
ELSE
BEGIN
    PRINT '[OK] Pre-validacion: V723 OK, columna mdct_code_v64 presente, fn OK.';

    -- Conteo via sp_executesql para no referenciar mdct_code_v64 en parse time
    DECLARE @total_filas INT = 0;
    DECLARE @ya_backfilled INT = 0;
    EXEC sp_executesql N'SELECT @total = COUNT(1), @filled = SUM(CASE WHEN mdct_code_v64 IS NOT NULL THEN 1 ELSE 0 END) FROM maintenance.spare_part_inventory;', N'@total INT OUTPUT, @filled INT OUTPUT', @total = @total_filas OUTPUT, @filled = @ya_backfilled OUTPUT;
    DECLARE @pendientes INT = @total_filas - @ya_backfilled;

    PRINT '[INFO] spare_part_inventory: ' + CAST(@total_filas AS VARCHAR) + ' total, '
          + CAST(@ya_backfilled AS VARCHAR) + ' ya backfilled, '
          + CAST(@pendientes AS VARCHAR) + ' pendientes.';

    DECLARE @already INT;
    SELECT @already = COUNT(1) FROM dbo.migration_history WHERE version = '724';

    IF @already > 0 AND @pendientes = 0
    BEGIN
        PRINT '[SKIP] V724 ya aplicada y 0 filas pendientes. Nada que hacer.';
    END
    ELSE
    BEGIN
        IF @apply = 0
        BEGIN
            PRINT '[DRY-RUN] Logica backfill a ejecutar (PENDIENTE Director ratifica mapping):';
            PRINT '[DRY-RUN] ';
            PRINT '[DRY-RUN] FORMATO A (spare_code LIKE REC-M-%-%-%)';
            PRINT '[DRY-RUN]   60 filas: REC-M-{TRQ}-{POS}-{SEQ} -> {POS}-{TRQ}-00-00';
            PRINT '[DRY-RUN]   Ejemplo: REC-M-2003-1110-001 -> mdct: 1110-2003-00-00';
            PRINT '[DRY-RUN] ';
            PRINT '[DRY-RUN] FORMATO B (v64_code numerica: NNNN-NN-NNNN-NN)';
            PRINT '[DRY-RUN]   33 filas: POS-REV-TRQ-LOT -> POS-TRQ-REV-LOT (swap seg2/seg3)';
            PRINT '[DRY-RUN]   Ejemplo: 1110-00-2003-00 -> mdct: 1110-2003-00-00';
            PRINT '[DRY-RUN] ';
            PRINT '[DRY-RUN] FORMATO D+C (v64_code con prefijo letra: LNNN-NN-NNNN-NN)';
            PRINT '[DRY-RUN]   31 filas: mapping letra->numerico via code_position_rules + swap';
            PRINT '[DRY-RUN]   Ejemplo C001-00-2003-00: C->range_min=2500, seq=1 -> pos=2500';
            PRINT '[DRY-RUN]     mdct: 2500-2003-00-00';
            PRINT '[DRY-RUN]   Ejemplo P001-00-2003-00: P->range_min=3200, seq=1 -> pos=3200';
            PRINT '[DRY-RUN]     mdct: 3200-2003-00-00';
            PRINT '[DRY-RUN]   Ejemplo P004-03-2003-00: P->3200, seq=4 -> pos=3203';
            PRINT '[DRY-RUN]     mdct: 3203-2003-03-00';
            PRINT '[DRY-RUN]   Ejemplo D002-00-2011-00: D->2600, seq=2 -> pos=2601';
            PRINT '[DRY-RUN]     mdct: 2601-2011-00-00';
            PRINT '[DRY-RUN]   Ejemplo E001-00-2003-00: E->2000, seq=1 -> pos=2000';
            PRINT '[DRY-RUN]     mdct: 2000-2003-00-00';
            PRINT '[DRY-RUN] ';
            PRINT '[DRY-RUN] Filas REQUIERE_DIRECTOR: prefijos no en code_position_rules -> skip + log';
            PRINT '[DRY-RUN] ATENCION: PENDIENTE Director ratifica mapping letra->numerico antes de @apply=1';
            PRINT '[DRY-RUN] @apply=0: NO se ejecuta DML.';
        END
        ELSE
        BEGIN
            -- El bloque de backfill se ejecuta via sp_executesql para evitar
            -- error parse en la columna mdct_code_v64 cuando no existe (DRY-RUN).
            -- Esto es correcto: @apply=1 solo se activa DESPUES de V723 aplicada.
            -- PENDIENTE Director ratifica mapping antes de cambiar @apply a 1.
            EXEC sp_executesql N'
DECLARE @done INT = 0, @skipped INT = 0, @null_count INT;
DECLARE @errors TABLE (spare_id UNIQUEIDENTIFIER, spare_code VARCHAR(50), v64_code NVARCHAR(100), razon NVARCHAR(500));
DECLARE @id UNIQUEIDENTIFIER, @sc VARCHAR(50), @v64 NVARCHAR(100);
DECLARE @pa1 INT, @pa2 INT, @pa3 INT, @pa4 INT;
DECLARE @pos_alpha NVARCHAR(10), @seq_str NVARCHAR(10), @seq_num INT, @range_min INT;
DECLARE @pos_num NVARCHAR(10), @trq NVARCHAR(20), @mdct NVARCHAR(50);
DECLARE @d1 INT, @d2 INT, @d3 INT;
DECLARE @s1 NVARCHAR(20), @s2 NVARCHAR(20), @s3 NVARCHAR(20), @s4 NVARCHAR(20);
-- CURSOR Formato A: spare_code LIKE REC-M-% (60 filas)
DECLARE cur_a CURSOR LOCAL FAST_FORWARD FOR SELECT id, spare_code, v64_code FROM maintenance.spare_part_inventory WHERE spare_code LIKE ''REC-M-%'' AND mdct_code_v64 IS NULL;
OPEN cur_a; FETCH NEXT FROM cur_a INTO @id, @sc, @v64;
WHILE @@FETCH_STATUS = 0 BEGIN
BEGIN TRY
BEGIN TRAN tx_a;
SET @pa1 = CHARINDEX(''-'', @sc, 1); SET @pa2 = CHARINDEX(''-'', @sc, @pa1+1); SET @pa3 = CHARINDEX(''-'', @sc, @pa2+1); SET @pa4 = CHARINDEX(''-'', @sc, @pa3+1);
IF @pa3 = 0 OR @pa4 = 0 BEGIN INSERT INTO @errors VALUES (@id, @sc, @v64, ''FmtA: pocos separadores en spare_code''); ROLLBACK TRAN tx_a; SET @skipped=@skipped+1; FETCH NEXT FROM cur_a INTO @id, @sc, @v64; CONTINUE; END;
SET @trq = SUBSTRING(@sc, @pa2+1, @pa3-@pa2-1); SET @s1 = SUBSTRING(@sc, @pa3+1, @pa4-@pa3-1);
IF @s1 LIKE ''[0-9][0-9][0-9][0-9]'' BEGIN SET @mdct = @s1+''-''+@trq+''-00-00''; END
ELSE BEGIN SET @pos_alpha=LEFT(@s1,1); SET @seq_str=SUBSTRING(@s1,2,LEN(@s1)-1); IF ISNUMERIC(@seq_str)=0 BEGIN INSERT INTO @errors VALUES(@id,@sc,@v64,''FmtA: seq no num: ''+@s1+'' REQUIERE_DIRECTOR''); ROLLBACK TRAN tx_a; SET @skipped=@skipped+1; FETCH NEXT FROM cur_a INTO @id, @sc, @v64; CONTINUE; END; SET @seq_num=CAST(@seq_str AS INT); SELECT @range_min=mdct_position_min FROM master.code_position_rules WHERE smart_code_prefix=@pos_alpha AND is_active=1; IF @range_min IS NULL BEGIN INSERT INTO @errors VALUES(@id,@sc,@v64,''FmtA: prefijo sin range: ''+@pos_alpha+'' REQUIERE_DIRECTOR''); ROLLBACK TRAN tx_a; SET @skipped=@skipped+1; FETCH NEXT FROM cur_a INTO @id, @sc, @v64; CONTINUE; END; SET @pos_num=CAST(@range_min+(@seq_num-1) AS NVARCHAR(10)); WHILE LEN(@pos_num)<4 SET @pos_num=''0''+@pos_num; SET @mdct=@pos_num+''-''+@trq+''-00-00''; END;
IF dbo.fn_validate_mdct_v64(@mdct)<>1 BEGIN INSERT INTO @errors VALUES(@id,@sc,@v64,''FmtA: mdct invalido: ''+@mdct); ROLLBACK TRAN tx_a; SET @skipped=@skipped+1; FETCH NEXT FROM cur_a INTO @id, @sc, @v64; CONTINUE; END;
UPDATE maintenance.spare_part_inventory SET mdct_code_v64=@mdct WHERE id=@id; COMMIT TRAN tx_a; SET @done=@done+1;
END TRY BEGIN CATCH IF XACT_STATE()<>0 ROLLBACK TRAN; INSERT INTO @errors VALUES(@id,@sc,@v64,ERROR_MESSAGE()); SET @skipped=@skipped+1; END CATCH;
FETCH NEXT FROM cur_a INTO @id, @sc, @v64; END; CLOSE cur_a; DEALLOCATE cur_a;
PRINT ''[OK] FmtA: ''+CAST(@done AS VARCHAR)+'' OK, ''+CAST(@skipped AS VARCHAR)+'' skip.''; SET @done=0; SET @skipped=0;
-- CURSOR Formato B/D/C: v64_code (33 num + 31 alpha + 4 FORMAT_C via v64_code = 64 total overlap con A)
DECLARE cur_bd CURSOR LOCAL FAST_FORWARD FOR SELECT id, spare_code, v64_code FROM maintenance.spare_part_inventory WHERE v64_code IS NOT NULL AND mdct_code_v64 IS NULL;
OPEN cur_bd; FETCH NEXT FROM cur_bd INTO @id, @sc, @v64;
WHILE @@FETCH_STATUS = 0 BEGIN
BEGIN TRY
BEGIN TRAN tx_bd;
SET @d1=CHARINDEX(''-'',@v64,1); SET @d2=CHARINDEX(''-'',@v64,@d1+1); SET @d3=CHARINDEX(''-'',@v64,@d2+1);
IF @d1<1 OR @d2<=@d1 OR @d3<=@d2 BEGIN INSERT INTO @errors VALUES(@id,@sc,@v64,''v64_code sin 3 separadores: ''+ISNULL(@v64,''NULL'')); ROLLBACK TRAN tx_bd; SET @skipped=@skipped+1; FETCH NEXT FROM cur_bd INTO @id, @sc, @v64; CONTINUE; END;
SET @s1=SUBSTRING(@v64,1,@d1-1); SET @s2=SUBSTRING(@v64,@d1+1,@d2-@d1-1); SET @s3=SUBSTRING(@v64,@d2+1,@d3-@d2-1); SET @s4=SUBSTRING(@v64,@d3+1,LEN(@v64));
IF @s1 LIKE ''[0-9][0-9][0-9][0-9]'' BEGIN SET @pos_num=@s1; END
ELSE BEGIN
-- PENDIENTE Director ratifica mapping letra->numerico antes de @apply=1
SET @pos_alpha=LEFT(@s1,1); SET @seq_str=SUBSTRING(@s1,2,LEN(@s1)-1);
IF ISNUMERIC(@seq_str)=0 BEGIN INSERT INTO @errors VALUES(@id,@sc,@v64,''POS alpha seq no num: ''+@s1+'' REQUIERE_DIRECTOR''); ROLLBACK TRAN tx_bd; SET @skipped=@skipped+1; FETCH NEXT FROM cur_bd INTO @id, @sc, @v64; CONTINUE; END;
SET @seq_num=CAST(@seq_str AS INT); SELECT @range_min=mdct_position_min FROM master.code_position_rules WHERE smart_code_prefix=@pos_alpha AND is_active=1;
IF @range_min IS NULL BEGIN INSERT INTO @errors VALUES(@id,@sc,@v64,''Prefijo sin range: ''+@pos_alpha+'' REQUIERE_DIRECTOR''); ROLLBACK TRAN tx_bd; SET @skipped=@skipped+1; FETCH NEXT FROM cur_bd INTO @id, @sc, @v64; CONTINUE; END;
SET @pos_num=CAST(@range_min+(@seq_num-1) AS NVARCHAR(10)); WHILE LEN(@pos_num)<4 SET @pos_num=''0''+@pos_num; END;
SET @mdct=@pos_num+''-''+@s3+''-''+@s2+''-''+@s4;
IF dbo.fn_validate_mdct_v64(@mdct)<>1 BEGIN INSERT INTO @errors VALUES(@id,@sc,@v64,''mdct invalido: ''+@mdct); ROLLBACK TRAN tx_bd; SET @skipped=@skipped+1; FETCH NEXT FROM cur_bd INTO @id, @sc, @v64; CONTINUE; END;
UPDATE maintenance.spare_part_inventory SET mdct_code_v64=@mdct WHERE id=@id; COMMIT TRAN tx_bd; SET @done=@done+1;
END TRY BEGIN CATCH IF XACT_STATE()<>0 ROLLBACK TRAN; INSERT INTO @errors VALUES(@id,@sc,@v64,ERROR_MESSAGE()); SET @skipped=@skipped+1; END CATCH;
FETCH NEXT FROM cur_bd INTO @id, @sc, @v64; END; CLOSE cur_bd; DEALLOCATE cur_bd;
PRINT ''[OK] FmtB/D/C: ''+CAST(@done AS VARCHAR)+'' OK, ''+CAST(@skipped AS VARCHAR)+'' skip.'';
SELECT @null_count=COUNT(1) FROM maintenance.spare_part_inventory WHERE mdct_code_v64 IS NULL;
PRINT ''[INFO] Filas NULL post-backfill: ''+CAST(@null_count AS VARCHAR);
IF EXISTS (SELECT 1 FROM @errors) BEGIN PRINT ''[WARN] Errores:''; SELECT spare_code, v64_code, razon FROM @errors ORDER BY spare_code; END;
';

            INSERT INTO dbo.migration_history
                (version, script_name, checksum, applied_by, applied_at, success)
            VALUES
                ('724', 'V724_backfill_mdct_v64.sql', 'V724-BACKFILL-MDCT-SPI-64ROWS-PILAR10', SUSER_SNAME(), GETDATE(), 1);
            PRINT '[OK] V724 registrada en migration_history.';
            PRINT '[DONE] V724 backfill completado.';
        END
    END
END
GO
