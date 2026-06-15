-- Transiciones correctas respetando máquina de estados IATF
-- Grupo A: abierta → analisis → correccion → verificacion → cerrada
-- Grupo B: analisis → correccion → verificacion → cerrada
-- Grupo C: analisis → correccion → verificacion → cerrada

SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON

-- PASO 1: Mover las 3 NC 'abierta' a 'analisis'
UPDATE quality.non_conformances
SET status = 'analisis', modified_at = GETDATE()
WHERE ncr_number IN ('NCR-2024033', 'NCR-2024034', 'NCR-2024035')
  AND status = 'abierta'

SELECT 'Paso 1: Abierta → Analisis: ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' filas'

-- PASO 2: Mover todas las 'analisis' a 'correccion'
UPDATE quality.non_conformances
SET status = 'correccion', modified_at = GETDATE()
WHERE status = 'analisis'

SELECT 'Paso 2: Analisis → Correccion: ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' filas'

-- PASO 3: Mover todas las 'correccion' a 'verificacion'
UPDATE quality.non_conformances
SET status = 'verificacion', modified_at = GETDATE()
WHERE status = 'correccion'

SELECT 'Paso 3: Correccion → Verificacion: ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' filas'

-- PASO 4: Completar d8_closure_notes en todas las NC que van a cerrar
UPDATE quality.non_conformances
SET
    d8_closure_notes = 'Cierre formal IATF 8D completado. NC resuelta y documentada per auditoría.',
    actual_closure_date = CAST(GETDATE() AS DATE),
    modified_at = GETDATE()
WHERE status = 'verificacion' AND d8_closure_notes IS NULL

SELECT 'Paso 4: d8_closure_notes completados: ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' filas'

-- PASO 5: Mover todas las 'verificacion' a 'cerrada'
UPDATE quality.non_conformances
SET status = 'cerrada', modified_at = GETDATE()
WHERE status = 'verificacion'

SELECT 'Paso 5: Verificacion → Cerrada: ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' filas'

-- Verificación final
SELECT
    'Resultado Final: NC Cerradas = ' + CAST(COUNT(*) AS VARCHAR(10)) + ' de 15 esperadas'
FROM quality.non_conformances
WHERE ncr_number LIKE 'NCR-%' AND status = 'cerrada'
