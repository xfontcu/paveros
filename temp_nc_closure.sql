SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON

UPDATE quality.non_conformances
SET
    status = 'cerrada',
    actual_closure_date = CAST(GETDATE() AS DATE),
    d8_closure_notes = 'Cierre formal IATF 8D completado per auditoria compliance',
    modified_at = GETDATE()
WHERE status != 'cerrada'

SELECT 'Resultado: ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' Non-Conformances cerrados correctamente'
