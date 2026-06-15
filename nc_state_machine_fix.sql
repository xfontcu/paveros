SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON

-- PASO 1: abierta -> analisis
UPDATE quality.non_conformances
SET status = 'analisis', modified_at = GETDATE()
WHERE status = 'abierta'

-- PASO 2: analisis -> correccion
UPDATE quality.non_conformances
SET status = 'correccion', modified_at = GETDATE()
WHERE status = 'analisis'

-- PASO 3: correccion -> verificacion
UPDATE quality.non_conformances
SET status = 'verificacion', modified_at = GETDATE()
WHERE status = 'correccion'

-- PASO 4: verificacion -> cerrada
UPDATE quality.non_conformances
SET status = 'cerrada', actual_closure_date = CAST(GETDATE() AS DATE), modified_at = GETDATE()
WHERE status = 'verificacion'

-- Verificación final
SELECT
    'Total NC Cerrados: ' + CAST(COUNT(*) AS VARCHAR(10)) as Resultado
FROM quality.non_conformances
WHERE status = 'cerrada'
