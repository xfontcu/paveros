-- =============================================================================
-- V752 — Alinear naming de modo NORMAL <-> REAL en el invariante INV-DEPT-STAFF
-- Fecha: 2026-06-07
-- =============================================================================
-- CONTEXTO: el endpoint dome_core update_system_state produce state_mode='REAL'
-- como modo de producción, pero el trigger box00_adn.TR_staff_dept_required (y el
-- middleware) sólo enforzaban con state_mode='NORMAL'. Resultado: en modo 'REAL'
-- el invariante NO se aplicaba (escrituras a staff sin validar la cadena
-- dept->box->cupula). El CHECK ck_system_state_mode ya permite ambos valores.
--
-- ESTE CAMBIO: el trigger enforza ahora en modo de producción tanto 'NORMAL'
-- (legacy) como 'REAL' (valor del endpoint). Backward-compatible: 'NORMAL' sigue
-- funcionando; 'REAL' pasa a enforzar. Sin tocar la lógica de la cadena.
--
-- NOTA: box00_adn.staff está protegida por el DDL guard trg_protect_critical_tables;
-- por eso se desactiva el guard SÓLO durante el ALTER y se re-activa al final.
-- Cambio de código asociado (mismo commit): app/database.py (see_demo IN NORMAL/REAL)
-- y app/utils/optimistic_locking.py (SYSTEM_MODE in normal/real).
-- =============================================================================
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRAN;

    DISABLE TRIGGER trg_protect_critical_tables ON DATABASE;

    EXEC('
    ALTER TRIGGER box00_adn.TR_staff_dept_required
    ON box00_adn.staff
    AFTER INSERT, UPDATE
    AS BEGIN
        IF @@ROWCOUNT = 0 RETURN;
        SET XACT_ABORT ON;
        SET NOCOUNT ON;
        DECLARE @mode VARCHAR(30) = (
            SELECT TOP 1 state_mode FROM dome_core.system_state WHERE is_active = 1
        );
        IF @mode IS NULL OR @mode NOT IN (''NORMAL'', ''REAL'') RETURN;
        IF EXISTS (
            SELECT 1
            FROM inserted i
            WHERE i.is_active = 1
              AND (
                  i.department_id IS NULL
                  OR NOT EXISTS (
                      SELECT 1
                      FROM box00_adn.departments d
                      JOIN nexus.boxes b ON b.scope_type=''department'' AND b.scope_id=d.id AND b.is_active=1
                      JOIN dome_core.cupula_scopes cs ON cs.id=b.cupula_scope_id AND cs.is_active=1
                      WHERE d.id = i.department_id AND d.is_active = 1
                  )
              )
        )
        BEGIN
            RAISERROR(N''INV-DEPT-STAFF (NORMAL/REAL mode): staff activo debe tener department_id valido alcanzable via cadena dept->box->cupula. Asigne departamento existente con caja+cupula activas antes de activar el usuario.'', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END
    END
    ');

    ENABLE TRIGGER trg_protect_critical_tables ON DATABASE;

    COMMIT TRAN;
    PRINT 'V752 OK: TR_staff_dept_required enforza ahora en NORMAL y REAL.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    -- Garantizar que el guard queda re-activado pase lo que pase.
    BEGIN TRY ENABLE TRIGGER trg_protect_critical_tables ON DATABASE; END TRY BEGIN CATCH END CATCH
    DECLARE @msg NVARCHAR(2048) = ERROR_MESSAGE();
    RAISERROR(@msg, 16, 1);
END CATCH;
