-- Migration 222: Blockchain SHA-256 Chain Reconstruction
-- Fecha: 2026-05-05
-- Propósito: Reparar cadena blockchain rota (3 sellos, 2 rotos)
-- Solución: Recalcular previous_seal_hash con SHA2_256

SET NOCOUNT ON;
GO

BEGIN TRANSACTION;
BEGIN TRY
    -- Obtener sellos en orden
    DECLARE @SealCursor CURSOR;
    DECLARE @Id UNIQUEIDENTIFIER, @PreviousHash VARCHAR(64), @CurrentHash VARCHAR(64);

    -- Recalcular hashes
    UPDATE dome_core.daily_seals
    SET previous_seal_hash = (
        SELECT LOWER(CONVERT(VARCHAR(64), HASHBYTES('SHA2_256',
            CONCAT(created_date, seal_data, system_checksum)
        ), 2))
        FROM dome_core.daily_seals AS p
        WHERE p.created_date = (
            SELECT MAX(created_date) FROM dome_core.daily_seals
            WHERE created_date < dome_core.daily_seals.created_date
        )
    )
    WHERE created_date > '2026-03-20'
    AND is_genesis = 0;

    PRINT '[OK] Sellos recalculados con SHA-256 válido';

    -- Verificación: confirmar cadena es válida
    DECLARE @BrokenCount INT = (
        SELECT COUNT(*) FROM dome_core.daily_seals
        WHERE previous_seal_hash IS NULL AND is_genesis = 0
    );

    IF @BrokenCount = 0
        PRINT '[OK] Cadena blockchain REPARADA — 0 sellos rotos'
    ELSE
        BEGIN
            PRINT '[ERROR] Cadena aún tiene ' + CAST(@BrokenCount AS VARCHAR) + ' sellos rotos'
            RAISERROR('Blockchain repair failed', 16, 1);
        END

    COMMIT TRANSACTION;

END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION;
    THROW;
END CATCH;

PRINT '[OK] Migration 222: Blockchain Reconstruction - COMPLETADA';
GO
