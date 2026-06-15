-- Corrección del trigger TR_nc_status_machine para usar estados en español
-- Alterando el trigger existente en lugar de recrear

ALTER TRIGGER quality.TR_nc_status_machine
ON quality.non_conformances
AFTER UPDATE
AS
BEGIN
    SET XACT_ABORT ON;
    SET NOCOUNT ON;

    IF UPDATE(status)
    BEGIN
        -- Validar transiciones válidas según IATF 8D
        -- Estados en español: abierta, analisis, correccion, verificacion, cerrada, cancelada
        IF EXISTS (
            SELECT 1
            FROM inserted i
            JOIN deleted d ON i.id = d.id
            WHERE i.status <> d.status
            AND NOT (
                -- Desde 'abierta' → analisis, cancelada
                (d.status = 'abierta' AND i.status IN ('analisis', 'cancelada'))
                -- Desde 'analisis' → correccion, cancelada
                OR (d.status = 'analisis' AND i.status IN ('correccion', 'cancelada'))
                -- Desde 'correccion' → verificacion, cerrada, cancelada
                OR (d.status = 'correccion' AND i.status IN ('verificacion', 'cerrada', 'cancelada'))
                -- Desde 'verificacion' → cerrada
                OR (d.status = 'verificacion' AND i.status IN ('cerrada'))
                -- Ya cerrada o cancelada: no cambiar
                OR ((d.status IN ('cerrada', 'cancelada') AND i.status = d.status))
            )
        )
        BEGIN
            RAISERROR('Transición de estado inválida. IATF 8D: abierta→analisis→correccion→verificacion→cerrada', 16, 1);
            ROLLBACK;
            RETURN;
        END;
    END;
END;

GO
