-- Corrección del trigger TR_nc_status_machine para usar estados en español
-- Máquina de estados IATF 8D correcta:
-- abierta → analisis | cancelada
-- analisis → correccion | cancelada
-- correccion → verificacion | cerrada | cancelada
-- verificacion → cerrada
-- cerrada (terminal)

DROP TRIGGER IF EXISTS quality.TR_nc_status_machine

GO

CREATE TRIGGER quality.TR_nc_status_machine
ON quality.non_conformances
AFTER UPDATE
AS
BEGIN
    SET XACT_ABORT ON;
    SET NOCOUNT ON;

    IF UPDATE(status)
    BEGIN
        -- Validar transiciones válidas según IATF 8D
        IF EXISTS (
            SELECT 1
            FROM inserted i
            JOIN deleted d ON i.id = d.id
            WHERE i.status <> d.status
            AND NOT (
                -- Desde 'abierta'
                (d.status = 'abierta' AND i.status IN ('analisis', 'cancelada'))
                -- Desde 'analisis'
                OR (d.status = 'analisis' AND i.status IN ('correccion', 'cancelada'))
                -- Desde 'correccion'
                OR (d.status = 'correccion' AND i.status IN ('verificacion', 'cerrada', 'cancelada'))
                -- Desde 'verificacion'
                OR (d.status = 'verificacion' AND i.status IN ('cerrada'))
                -- Ya cerrada o cancelada: no se puede cambiar
                OR (d.status IN ('cerrada', 'cancelada') AND i.status = d.status)
            )
        )
        BEGIN
            RAISERROR('Transición de estado NC inválida. Máquina de estados IATF 8D: abierta→analisis→correccion→verificacion→cerrada', 16, 1);
            ROLLBACK;
            RETURN;
        END;
    END;
END;

GO
