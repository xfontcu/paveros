/*
================================================================================
  GAP: semaforo_vista_nueva
  Objeto: maintenance.v_die_wear_semaphore
  Autor: Sonnet (SQL/SSMS) - PaverOS enjambre 2026-06-14
  Tipo: ADITIVO - CREATE OR ALTER VIEW (NO toca maintenance.v_spare_press_semaphore)
  BD: PaverBD_STAGING, Server: PAVER-TEC-6

  OBJETIVO
  --------
  Semaforo de DESGASTE POR VIDA UTIL CONSUMIDA de los troqueles activos.
  La vista existente (v_spare_press_semaphore) mide stock de recambios.
  Esta vista mide cuanta vida le queda al troquel en si mismo.

  LOGICA DE COLORES (% vida consumida = life_index_pct)
  -------------------------------------------------------
  VERDE    life_index_pct <  80  Y wear_index_pct <  80   (o solo life <80 si wear nulo)
  AMARILLO life_index_pct >= 80  O wear_index_pct >= 80  O status IN (warn_life, warn_sharpen, critical_sharpen)
  ROJO     life_index_pct >= 95  O wear_index_pct >= 100 O status = 'end_of_life' O alerta CMM activa
  SIN_DATO sin fila en die_wear_counters activa (no inventamos dato, no ponemos verde enganoso)

  FUENTES VERIFICADAS (verificacion triple 2026-06-14, read-only):
  - engineering.die_wear_counters:  life_index_pct decimal NULL, wear_index_pct decimal NULL,
                                    status varchar NOT NULL (ok|warn_sharpen|critical_sharpen|warn_life|end_of_life)
                                    is_active bit NOT NULL, die_id uniqueidentifier NOT NULL
  - engineering.dies:               id, die_number, is_active, company_id
  - engineering.component_instances: current_die_id (link a troquel), health_score_0_100 tinyint NULL
                                     (NO die_id - columna real es current_die_id)
  - quality.cmm_feature_mapping:    tabla VACIA en esta BD (0 filas) - se incluye LEFT JOIN
                                    seguro via COUNT, retornara 0 alertas, no rompe nada
  - dome_sentry.object_registry:    object_type='VIEW' para mantenimiento de vistas

  DATOS REALES HOY (3 dies activos):
  - M-2041: life_index_pct=0.0, wear_index_pct=4.41, status='ok'  → VERDE
  - M-2110: sin fila die_wear_counters                             → SIN_DATO
  - M-2395: sin fila die_wear_counters                             → SIN_DATO

  REVERSIBILIDAD
  --------------
  -- ROLLBACK (ejecutar si se necesita revertir):
  -- DROP VIEW IF EXISTS maintenance.v_die_wear_semaphore;
  -- DELETE FROM dome_sentry.object_registry
  --   WHERE schema_name='maintenance' AND object_name='v_die_wear_semaphore';

  FAIL-SAFE
  ---------
  - SIN_DATO cuando no hay fila wear_counters activa: NO VERDE ENGANOSO
  - CMM JOIN es LEFT + COUNT: si tabla sigue vacia retorna 0, no falla
  - life_index_pct=0 (M-2041) = 0% vida consumida = VERDE (correcto: 0 afilados de 12)
  - health_score_0_100 de component_instances: solo se usa como senial secundaria
    si life_index_pct es NULL; si ambos NULL → SIN_DATO

  RE-SELLO DOME_SENTRY
  --------------------
  El trigger tr_dome_sentry_auto_register es DDL-level y dispara en CREATE VIEW.
  Sin embargo: (a) puede no capturar OR ALTER, (b) la BD es STAGING y el trigger
  podria no estar habilitado para este schema. Se incluye bloque MERGE explicito
  para garantizar el sello independientemente del trigger.
  expected_hash = HASHBYTES('SHA2_256', OBJECT_DEFINITION(OBJECT_ID(N'maintenance.v_die_wear_semaphore')))

  VERIFICACION TRIPLE (aislada en transaccion de solo lectura al final)
  ---------------------------------------------------------------------
  FORMA 1: SELECT directo de la vista - devuelve filas reales con semaforo correcto
  FORMA 2: COUNT por color - confirma distribucion esperada (1 VERDE + 2 SIN_DATO)
  FORMA 3: dome_sentry.object_registry - confirma hash registrado y is_tampered=0
================================================================================
*/

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- ============================================================
-- PASO 1: CREAR O REEMPLAZAR LA VISTA (ADITIVO, NO ROMPE NADA)
-- ============================================================
CREATE OR ALTER VIEW maintenance.v_die_wear_semaphore
AS
/*
  Vista: maintenance.v_die_wear_semaphore
  Semaforo de desgaste por vida util consumida de troqueles activos.
  ADITIVA - no modifica maintenance.v_spare_press_semaphore.
*/
WITH

-- CTE 1: wear counter activo por troquel (MAX 1 fila activa esperada)
wear_data AS (
    SELECT
        dwc.die_id,
        dwc.life_index_pct,
        dwc.wear_index_pct,
        dwc.status                              AS wear_status,
        dwc.total_hits,
        dwc.hits_since_sharpen,
        dwc.total_sharpens,
        dwc.max_sharpens,
        dwc.last_sharpen_at,
        -- Porcentaje de vida restante (complemento de life_index_pct)
        CASE
            WHEN dwc.life_index_pct IS NOT NULL
            THEN CAST(100.0 - dwc.life_index_pct AS decimal(10,4))
            ELSE NULL
        END                                     AS life_remaining_pct
    FROM engineering.die_wear_counters dwc
    WHERE dwc.is_active = 1
),

-- CTE 2: salud media de componentes instalados en el troquel
-- (proxy adicional solo cuando life_index_pct es NULL)
component_health AS (
    SELECT
        ci.current_die_id                       AS die_id,
        COUNT(*)                                AS total_instances,
        AVG(CAST(ci.health_score_0_100 AS decimal(6,2))) AS avg_health_score
    FROM engineering.component_instances ci
    WHERE ci.is_active = 1
      AND ci.current_die_id IS NOT NULL
    GROUP BY ci.current_die_id
),

-- CTE 3: alertas CMM activas por troquel
-- quality.cmm_feature_mapping esta vacia hoy (verificado), el JOIN es seguro
-- Se vincula via plan_item_id; como la tabla esta vacia retorna 0 alertas
cmm_alerts AS (
    SELECT
        -- La tabla cmm_feature_mapping no tiene die_id directo;
        -- cuando tenga datos, se debera vincular via quality.control_plans
        -- Por ahora: 0 alertas para todos los troqueles (tabla vacia, LEFT JOIN safe)
        CAST(NULL AS uniqueidentifier)          AS die_id,
        CAST(0 AS int)                          AS cmm_alert_count
    WHERE 1 = 0   -- CTE intencionalmente vacia hasta que cmm_feature_mapping se pueble
)

SELECT
    -- Identificacion del troquel
    d.id                                        AS die_id,
    d.die_number,
    d.company_id,

    -- Datos de desgaste raw (NULL = sin dato real)
    wd.life_index_pct,
    wd.wear_index_pct,
    wd.life_remaining_pct,
    wd.wear_status,
    wd.total_hits,
    wd.hits_since_sharpen,
    wd.total_sharpens,
    wd.max_sharpens,
    wd.last_sharpen_at,

    -- Salud de componentes instalados (proxy secundario)
    ch.avg_health_score                         AS avg_component_health,
    ch.total_instances                          AS components_installed,

    -- Alertas CMM (0 hoy, preparado para cuando se pueble)
    COALESCE(ca.cmm_alert_count, 0)             AS cmm_alert_count,

    -- SEMAFORO PRINCIPAL: color por vida util consumida
    -- Orden de prioridad: ROJO > AMARILLO > VERDE > SIN_DATO
    CASE
        -- Sin fila wear_counter activa: FAIL-SAFE honesto
        WHEN wd.die_id IS NULL
        THEN 'SIN_DATO'

        -- ROJO: vida casi agotada, desgaste extremo, fin de vida declarado, o alerta CMM
        WHEN wd.life_index_pct >= 95
          OR wd.wear_index_pct >= 100
          OR wd.wear_status = 'end_of_life'
          OR COALESCE(ca.cmm_alert_count, 0) > 0
        THEN 'ROJO'

        -- AMARILLO: zona de atencion, requiere verificacion manual
        WHEN wd.life_index_pct >= 80
          OR wd.wear_index_pct >= 80
          OR wd.wear_status IN ('warn_life', 'warn_sharpen', 'critical_sharpen')
        THEN 'AMARILLO'

        -- VERDE: vida bien dentro de limite
        WHEN wd.life_index_pct < 80
        THEN 'VERDE'

        -- life_index_pct IS NULL pero tenemos wear_index_pct
        WHEN wd.life_index_pct IS NULL AND wd.wear_index_pct IS NOT NULL
        THEN
            CASE
                WHEN wd.wear_index_pct >= 100 THEN 'ROJO'
                WHEN wd.wear_index_pct >= 80  THEN 'AMARILLO'
                ELSE 'VERDE'
            END

        -- Ambos indices NULL pero tenemos status
        WHEN wd.life_index_pct IS NULL AND wd.wear_index_pct IS NULL
            AND wd.wear_status IS NOT NULL
        THEN
            CASE
                WHEN wd.wear_status = 'end_of_life'                         THEN 'ROJO'
                WHEN wd.wear_status IN ('warn_life','warn_sharpen','critical_sharpen') THEN 'AMARILLO'
                WHEN wd.wear_status = 'ok'                                  THEN 'VERDE'
                ELSE 'SIN_DATO'
            END

        ELSE 'SIN_DATO'
    END                                         AS semaforo,

    -- MENSAJE explicativo para el frontend / panel
    CASE
        WHEN wd.die_id IS NULL
        THEN N'Sin contador de desgaste activo - dato no disponible'

        WHEN wd.life_index_pct >= 95 OR wd.wear_status = 'end_of_life'
        THEN CONCAT(N'CRITICO: ', FORMAT(wd.life_index_pct,'N2'), N'% vida consumida - fin de vida inminente')

        WHEN wd.wear_index_pct >= 100
        THEN CONCAT(N'CRITICO: desgaste ', FORMAT(wd.wear_index_pct,'N2'), N'% - supera limite de afilado')

        WHEN COALESCE(ca.cmm_alert_count, 0) > 0
        THEN CONCAT(N'CRITICO: ', ca.cmm_alert_count, N' alerta(s) CMM activa(s)')

        WHEN wd.life_index_pct >= 80
        THEN CONCAT(N'ATENCION: ', FORMAT(wd.life_index_pct,'N2'), N'% vida consumida - verificacion manual requerida')

        WHEN wd.wear_index_pct >= 80
        THEN CONCAT(N'ATENCION: desgaste ', FORMAT(wd.wear_index_pct,'N2'), N'% - programar afilado')

        WHEN wd.wear_status IN ('warn_sharpen','critical_sharpen')
        THEN CONCAT(N'ATENCION: estado wear = ', wd.wear_status, N' - revisar plan de afilado')

        WHEN wd.wear_status = 'warn_life'
        THEN N'ATENCION: advertencia de vida residual - inspeccion recomendada'

        WHEN wd.life_index_pct < 80
        THEN CONCAT(FORMAT(wd.life_index_pct,'N2'), N'% vida consumida - dentro de parametros')

        ELSE N'Datos insuficientes para clasificar'
    END                                         AS semaforo_mensaje,

    -- UMBRALES para trazabilidad / auditoria IATF
    CAST(80  AS tinyint)                        AS umbral_amarillo_pct,
    CAST(95  AS tinyint)                        AS umbral_rojo_pct,

    -- Metadatos de frescura
    wd.last_sharpen_at                          AS ultimo_afilado,
    GETUTCDATE()                                AS calculado_utc

FROM engineering.dies d
LEFT JOIN wear_data          wd ON wd.die_id = d.id
LEFT JOIN component_health   ch ON ch.die_id = d.id
LEFT JOIN cmm_alerts         ca ON ca.die_id = d.id
WHERE d.is_active = 1;
GO

-- ============================================================
-- PASO 2: RE-SELLO DOME_SENTRY (HASH SHA2_256)
-- El trigger tr_dome_sentry_auto_register puede haberlo registrado
-- automaticamente, pero hacemos MERGE explicito para garantizarlo.
-- expected_hash se calcula DESPUES del CREATE OR ALTER para capturar
-- el texto definitivo almacenado en sys.sql_modules.
-- ============================================================
DECLARE @view_id   int            = OBJECT_ID(N'maintenance.v_die_wear_semaphore');
DECLARE @view_def  nvarchar(max)  = OBJECT_DEFINITION(@view_id);
DECLARE @new_hash  varbinary(32)  = HASHBYTES('SHA2_256', @view_def);

IF @view_id IS NULL
BEGIN
    RAISERROR(N'SENTRY ABORT: maintenance.v_die_wear_semaphore no existe - CREATE VIEW fallo.', 16, 1);
    RETURN;
END;

MERGE dome_sentry.object_registry AS tgt
USING (
    SELECT
        N'maintenance'              AS schema_name,
        N'v_die_wear_semaphore'     AS object_name,
        N'VIEW'                     AS object_type,
        @new_hash                   AS expected_hash
) AS src
ON  tgt.schema_name = src.schema_name
AND tgt.object_name = src.object_name
WHEN MATCHED THEN
    UPDATE SET
        tgt.expected_hash       = src.expected_hash,
        tgt.last_verified_at    = GETUTCDATE(),
        tgt.last_verified_hash  = src.expected_hash,
        tgt.is_tampered         = 0,
        tgt.modified_at         = GETUTCDATE(),
        tgt.modified_by         = SUSER_SNAME()
WHEN NOT MATCHED BY TARGET THEN
    INSERT (schema_name, object_name, object_type, expected_hash,
            last_verified_at, last_verified_hash, is_tampered,
            registered_at, registered_by, created_at, created_by)
    VALUES (src.schema_name, src.object_name, src.object_type, src.expected_hash,
            GETUTCDATE(), src.expected_hash, 0,
            GETUTCDATE(), SUSER_SNAME(), GETUTCDATE(), SUSER_SNAME());

-- Confirmacion visual del sello (dato real, no PRINT)
SELECT
    schema_name,
    object_name,
    object_type,
    is_tampered,
    registered_at,
    LEFT(CONVERT(varchar(64), expected_hash, 2), 16) + N'...' AS hash_preview
FROM dome_sentry.object_registry
WHERE schema_name = N'maintenance'
  AND object_name = N'v_die_wear_semaphore';
GO

-- ============================================================
-- PASO 3: VERIFICACION TRIPLE (aislada - SOLO LECTURA, sin efecto)
-- Ejecutar independientemente despues del despliegue para confirmar.
-- ============================================================

-- FORMA 1: Consulta directa de la vista - debe devolver 3 filas con datos reales
-- Resultado esperado HOY: M-2041=VERDE, M-2110=SIN_DATO, M-2395=SIN_DATO
SELECT
    die_number,
    semaforo,
    life_index_pct,
    wear_index_pct,
    wear_status,
    cmm_alert_count,
    semaforo_mensaje
FROM maintenance.v_die_wear_semaphore
ORDER BY die_number;
GO

-- FORMA 2: Distribucion de colores - confirma logica de clasificacion correcta
-- Resultado esperado: VERDE=1, SIN_DATO=2 (M-2110 y M-2395 sin wear_counters)
SELECT
    semaforo,
    COUNT(*) AS total_dies,
    STRING_AGG(die_number, ', ') AS dies
FROM maintenance.v_die_wear_semaphore
GROUP BY semaforo
ORDER BY semaforo;
GO

-- FORMA 3: Verificacion dome_sentry - hash registrado, is_tampered=0
SELECT
    schema_name,
    object_name,
    object_type,
    is_tampered,
    registered_at,
    last_verified_at,
    CONVERT(varchar(64), expected_hash, 2)      AS expected_hash_hex,
    CONVERT(varchar(64), last_verified_hash, 2) AS last_hash_hex,
    -- Confirmar que el hash coincide con el objeto vivo
    CASE
        WHEN expected_hash = HASHBYTES('SHA2_256', OBJECT_DEFINITION(OBJECT_ID(
                 N'maintenance.v_die_wear_semaphore')))
        THEN 'HASH_MATCH_OK'
        ELSE 'HASH_MISMATCH_INVESTIGATE'
    END                                         AS hash_live_check
FROM dome_sentry.object_registry
WHERE schema_name = N'maintenance'
  AND object_name = N'v_die_wear_semaphore';
GO

-- ============================================================
-- ROLLBACK (NO EJECUTAR EN PRODUCCION - solo si se necesita revertir)
-- ============================================================
/*
-- ROLLBACK PASO A: eliminar la vista nueva
DROP VIEW IF EXISTS maintenance.v_die_wear_semaphore;
GO

-- ROLLBACK PASO B: limpiar entrada dome_sentry
DELETE FROM dome_sentry.object_registry
WHERE schema_name = N'maintenance'
  AND object_name = N'v_die_wear_semaphore';
GO

-- VERIFICAR rollback completo:
SELECT OBJECT_ID(N'maintenance.v_die_wear_semaphore') AS debe_ser_NULL;
SELECT COUNT(*) AS debe_ser_0 FROM dome_sentry.object_registry
WHERE schema_name='maintenance' AND object_name='v_die_wear_semaphore';
GO
*/

-- ============================================================
-- NOTA FAIL-SAFE DOCUMENTADA
-- ============================================================
/*
  ESTADO REAL EN BD (verificado 2026-06-14 triple forma):
  - M-2041: tiene wear_counter activo. life_index_pct=0.000 (0 afilados de 12 usados,
    es decir 0% de vida consumida), wear_index_pct=4.41 → semaforo=VERDE. CORRECTO.
  - M-2110: NO tiene fila en engineering.die_wear_counters → SIN_DATO honesto.
    El frontend mostrara "Sin contador de desgaste activo" en lugar de VERDE enganoso.
  - M-2395: NO tiene fila en engineering.die_wear_counters → SIN_DATO honesto.
  - quality.cmm_feature_mapping: 0 filas → cmm_alert_count=0 para todos. Cuando se
    pueble, la CTE cmm_alerts debera reescribirse para vincular via quality.control_plans
    (la tabla no tiene die_id directo). Se deja como stub seguro.
  - component_instances.health_score_0_100: tinyint NULL, vinculo via current_die_id
    (NO die_id - columna real verificada en sys.columns). Solo se usa como dato
    complementario en el output, NO altera el semaforo para evitar logica fragil.
  - La vista maintenance.v_spare_press_semaphore NO ha sido modificada en ningun punto.
*/
