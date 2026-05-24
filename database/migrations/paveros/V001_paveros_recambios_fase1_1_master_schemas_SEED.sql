/*
================================================================================
  PaverOS — Migración V001 (Sprint 1.1) — SEED (Datos iniciales canónicos)
================================================================================
  Número:      V001 SEED
  Nombre:      paveros_recambios_fase1_1_master_schemas_SEED
  Fecha:       2026-05-16
  Autores:     Opus (definición datos) + Sonnet (implementación SQL)
  ADR:         ADR-004-paveros-recambios-fundacional
  Prerequisito: V001 UP ejecutado correctamente (6 tablas en master)

  Datos cargados:
    A. 4 categorías canónicas en master.item_categories (decisión 2 ADR-004)
    B. 15 reglas posición MDCT en master.code_position_rules
       (basadas en sección 4.3.1 MDCT v6.3)
    C. 12 rutas de notificación en master.notification_routes
       (configuración inicial Zero-Typing, decisiones 20+21 ADR-004)

  NORMAS:
    - IDEMPOTENTE: MERGE o INSERT WHERE NOT EXISTS
    - No altera datos existentes (no UPDATE sobre seeds previos)
    - Idempotente: ejecutar múltiples veces no duplica datos
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '=== PaverOS V001 SEED — Inicio carga datos iniciales ===';

    -- =========================================================================
    -- SECCIÓN A: master.item_categories — 4 categorías canónicas
    -- Decisión 2 ADR-004: taxonomía formal de 4 categorías.
    -- Decisión 3: ciclos de vida diferenciados.
    -- Decisiones 10+11: quality_hold_default.
    --
    -- Lifecyle states:
    --   RECAMBIO        → 8 (ciclo MC-17 completo)
    --   CONSUMIBLE      → 4 (recibido→abierto→agotado→caducado, decisión 8)
    --   HERRAMIENTA     → 3 (comprado→afilado→desechado, decisión 6)
    --   UTILLAJE_CONTROL → 8 (mismo ciclo que pieza estampada, decisión 3)
    -- =========================================================================
    PRINT '[SEED] Cargando master.item_categories...';

    -- RECAMBIO
    IF NOT EXISTS (
        SELECT 1 FROM master.item_categories WHERE code = 'RECAMBIO'
    )
    BEGIN
        INSERT INTO master.item_categories (
            code, name_es, description,
            lifecycle_states_count, requires_quality_hold_default
        )
        VALUES (
            'RECAMBIO',
            'Recambio',
            'Pieza del troquel sustituible que puede afilarse/rectificarse. '
            + 'Sujeta a ciclo de vida completo MC-17 (8 estados). '
            + 'Requiere certificado de calidad si es de fabricación externa. '
            + 'Quality_Hold obligatorio en recepción hasta liberación por Calidad.',
            8,  -- 8 estados MC-17
            1   -- Quality_Hold obligatorio (decisión 10)
        );
        PRINT '[SEED] Categoría RECAMBIO insertada.';
    END
    ELSE
        PRINT '[SEED] Categoría RECAMBIO ya existía — omitida.';

    -- CONSUMIBLE
    IF NOT EXISTS (
        SELECT 1 FROM master.item_categories WHERE code = 'CONSUMIBLE'
    )
    BEGIN
        INSERT INTO master.item_categories (
            code, name_es, description,
            lifecycle_states_count, requires_quality_hold_default
        )
        VALUES (
            'CONSUMIBLE',
            'Consumible',
            'Material que se gasta en cada uso y no se rectifica. '
            + 'Dos sub-tipos: DIRECTO (lote fabricante, ej: aceite estampación) '
            + 'e INDIRECTO (lote de compra, ej: trapos, guantes). '
            + 'Quality_Hold solo para sub-tipo directo (decisión 11). '
            + 'Ciclo 4 estados: recibido → abierto → agotado → caducado.',
            4,  -- 4 estados (decisión 8)
            0   -- Quality_Hold solo para sub-tipo directo (lógica en fn_should_apply_quality_hold)
        );
        PRINT '[SEED] Categoría CONSUMIBLE insertada.';
    END
    ELSE
        PRINT '[SEED] Categoría CONSUMIBLE ya existía — omitida.';

    -- HERRAMIENTA
    IF NOT EXISTS (
        SELECT 1 FROM master.item_categories WHERE code = 'HERRAMIENTA'
    )
    BEGIN
        INSERT INTO master.item_categories (
            code, name_es, description,
            lifecycle_states_count, requires_quality_hold_default
        )
        VALUES (
            'HERRAMIENTA',
            'Herramienta',
            'Herramienta para mecanizar/montar, no es parte del troquel. '
            + 'Incluye útiles de corte, llaves, alicates, calibres, comparadores. '
            + 'Sub-tipos: cortante (afilable), calibre/medicion (Quality_Hold + MSA), '
            + 'general (sin Quality_Hold). '
            + 'Stock agregado; preparado para código individual futuro (decisión 7).',
            3,  -- 3 estados: comprado → afilado → desechado (decisión 6)
            0   -- Quality_Hold solo para sub-tipos calibre/medicion (decisión 11)
        );
        PRINT '[SEED] Categoría HERRAMIENTA insertada.';
    END
    ELSE
        PRINT '[SEED] Categoría HERRAMIENTA ya existía — omitida.';

    -- UTILLAJE_CONTROL
    IF NOT EXISTS (
        SELECT 1 FROM master.item_categories WHERE code = 'UTILLAJE_CONTROL'
    )
    BEGIN
        INSERT INTO master.item_categories (
            code, name_es, description,
            lifecycle_states_count, requires_quality_hold_default
        )
        VALUES (
            'UTILLAJE_CONTROL',
            'Utillaje de control',
            'Útil para medir/verificar piezas estampadas. '
            + 'Requiere MSA (Análisis Sistema Medición) + calibración periódica. '
            + 'Mismo ciclo de vida que la pieza que controla (8 estados, decisión 3). '
            + 'Se retira automáticamente cuando la pieza objetivo llega a EOP (decisión 4). '
            + 'Quality_Hold obligatorio en recepción (IATF 16949 §7.1.5).',
            8,  -- 8 estados (mismo que pieza estampada, decisión 3)
            1   -- Quality_Hold obligatorio (decisión 10+11, IATF obligado)
        );
        PRINT '[SEED] Categoría UTILLAJE_CONTROL insertada.';
    END
    ELSE
        PRINT '[SEED] Categoría UTILLAJE_CONTROL ya existía — omitida.';

    -- =========================================================================
    -- SECCIÓN B: master.code_position_rules — 15 reglas posición MDCT
    -- Basadas en sección 4.3.1 MDCT v6.3 (Manual de Diseño y Construcción Troqueles)
    -- Rangos por zonas del troquel:
    --   1000-1499 → Zona inferior (matrices, planchas inferior)
    --   1500-1999 → Zona inferior normalizada (guías, muelles inferiores)
    --   2000-2499 → Zona central (pisadores, estructuras intermedias)
    --   2500-2999 → Zona central normalizada (columnas, casquillos)
    --   3000-3199 → Zona superior (porta-punzones, planchas superior)
    --   3200-3399 → Zona superior punzones
    --   3500-3999 → Zona superior normalizada (muelles superiores, retractores)
    -- TODO: Ajustar rangos exactos cuando se disponga del MDCT v6.3 completo
    --       (actualmente solo disponible MANUALv6.4.txt parcial).
    -- =========================================================================
    PRINT '[SEED] Cargando master.code_position_rules...';

    -- P → Punzón (pieza de corte superior, zona alta troquel)
    IF NOT EXISTS (SELECT 1 FROM master.code_position_rules WHERE smart_code_prefix = 'P')
    BEGIN
        INSERT INTO master.code_position_rules
            (smart_code_prefix, mdct_position_min, mdct_position_max, component_type_es, is_active)
        VALUES ('P', 3200, 3299, 'Punzón', 1);
        PRINT '[SEED] Regla P (Punzón) insertada.';
    END

    -- M → Matriz (pieza de corte inferior, zona baja troquel)
    IF NOT EXISTS (SELECT 1 FROM master.code_position_rules WHERE smart_code_prefix = 'M')
    BEGIN
        INSERT INTO master.code_position_rules
            (smart_code_prefix, mdct_position_min, mdct_position_max, component_type_es, is_active)
        VALUES ('M', 1000, 1099, 'Matriz', 1);
        PRINT '[SEED] Regla M (Matriz) insertada.';
    END

    -- R → Resorte/Muelle (normalizado, puede estar en las 3 zonas según función)
    -- TODO: MDCT v6.3 distingue resortes por zona; unificar cuando se lea manual completo
    IF NOT EXISTS (SELECT 1 FROM master.code_position_rules WHERE smart_code_prefix = 'R')
    BEGIN
        INSERT INTO master.code_position_rules
            (smart_code_prefix, mdct_position_min, mdct_position_max, component_type_es, is_active)
        VALUES ('R', 1500, 1599, 'Resorte/Muelle', 1);
        PRINT '[SEED] Regla R (Resorte) insertada.';
    END

    -- G → Guía (normalizado, zona inferior)
    IF NOT EXISTS (SELECT 1 FROM master.code_position_rules WHERE smart_code_prefix = 'G')
    BEGIN
        INSERT INTO master.code_position_rules
            (smart_code_prefix, mdct_position_min, mdct_position_max, component_type_es, is_active)
        VALUES ('G', 1600, 1699, 'Guía', 1);
        PRINT '[SEED] Regla G (Guía) insertada.';
    END

    -- H → Plancha porta-matrices (zona inferior fabricada)
    IF NOT EXISTS (SELECT 1 FROM master.code_position_rules WHERE smart_code_prefix = 'H')
    BEGIN
        INSERT INTO master.code_position_rules
            (smart_code_prefix, mdct_position_min, mdct_position_max, component_type_es, is_active)
        VALUES ('H', 1100, 1199, 'Plancha porta-matrices', 1);
        PRINT '[SEED] Regla H (Plancha porta-matrices) insertada.';
    END

    -- S → Sufridera/Placa respaldo (zona inferior fabricada)
    IF NOT EXISTS (SELECT 1 FROM master.code_position_rules WHERE smart_code_prefix = 'S')
    BEGIN
        INSERT INTO master.code_position_rules
            (smart_code_prefix, mdct_position_min, mdct_position_max, component_type_es, is_active)
        VALUES ('S', 1200, 1299, 'Sufridera', 1);
        PRINT '[SEED] Regla S (Sufridera) insertada.';
    END

    -- C → Columna de guiado (normalizada, zona central)
    IF NOT EXISTS (SELECT 1 FROM master.code_position_rules WHERE smart_code_prefix = 'C')
    BEGIN
        INSERT INTO master.code_position_rules
            (smart_code_prefix, mdct_position_min, mdct_position_max, component_type_es, is_active)
        VALUES ('C', 2500, 2599, 'Columna de guiado', 1);
        PRINT '[SEED] Regla C (Columna) insertada.';
    END

    -- D → Casquillo de guiado (normalizado, zona central)
    IF NOT EXISTS (SELECT 1 FROM master.code_position_rules WHERE smart_code_prefix = 'D')
    BEGIN
        INSERT INTO master.code_position_rules
            (smart_code_prefix, mdct_position_min, mdct_position_max, component_type_es, is_active)
        VALUES ('D', 2600, 2699, 'Casquillo de guiado', 1);
        PRINT '[SEED] Regla D (Casquillo) insertada.';
    END

    -- E → Extractor/Pisador (zona central fabricada)
    IF NOT EXISTS (SELECT 1 FROM master.code_position_rules WHERE smart_code_prefix = 'E')
    BEGIN
        INSERT INTO master.code_position_rules
            (smart_code_prefix, mdct_position_min, mdct_position_max, component_type_es, is_active)
        VALUES ('E', 2000, 2099, 'Extractor/Pisador', 1);
        PRINT '[SEED] Regla E (Extractor) insertada.';
    END

    -- A → Plancha porta-punzones (zona superior fabricada)
    IF NOT EXISTS (SELECT 1 FROM master.code_position_rules WHERE smart_code_prefix = 'A')
    BEGIN
        INSERT INTO master.code_position_rules
            (smart_code_prefix, mdct_position_min, mdct_position_max, component_type_es, is_active)
        VALUES ('A', 3000, 3099, 'Plancha porta-punzones', 1);
        PRINT '[SEED] Regla A (Porta-punzones) insertada.';
    END

    -- B → Placa base superior (zona superior fabricada)
    IF NOT EXISTS (SELECT 1 FROM master.code_position_rules WHERE smart_code_prefix = 'B')
    BEGIN
        INSERT INTO master.code_position_rules
            (smart_code_prefix, mdct_position_min, mdct_position_max, component_type_es, is_active)
        VALUES ('B', 3100, 3199, 'Placa base superior', 1);
        PRINT '[SEED] Regla B (Placa base superior) insertada.';
    END

    -- I → Placa base inferior (zona inferior fabricada)
    IF NOT EXISTS (SELECT 1 FROM master.code_position_rules WHERE smart_code_prefix = 'I')
    BEGIN
        INSERT INTO master.code_position_rules
            (smart_code_prefix, mdct_position_min, mdct_position_max, component_type_es, is_active)
        VALUES ('I', 1300, 1399, 'Placa base inferior', 1);
        PRINT '[SEED] Regla I (Placa base inferior) insertada.';
    END

    -- T → Tope/Limitador (normalizado, zona central)
    IF NOT EXISTS (SELECT 1 FROM master.code_position_rules WHERE smart_code_prefix = 'T')
    BEGIN
        INSERT INTO master.code_position_rules
            (smart_code_prefix, mdct_position_min, mdct_position_max, component_type_es, is_active)
        VALUES ('T', 2700, 2799, 'Tope/Limitador', 1);
        PRINT '[SEED] Regla T (Tope) insertada.';
    END

    -- N → Tornillo/Elemento normalizado genérico (zona central-superior)
    IF NOT EXISTS (SELECT 1 FROM master.code_position_rules WHERE smart_code_prefix = 'N')
    BEGIN
        INSERT INTO master.code_position_rules
            (smart_code_prefix, mdct_position_min, mdct_position_max, component_type_es, is_active)
        VALUES ('N', 2800, 2899, 'Elemento normalizado (tornillo/pasador)', 1);
        PRINT '[SEED] Regla N (Normalizado genérico) insertada.';
    END

    -- X → Pieza especial/No clasificada (rango de uso general)
    IF NOT EXISTS (SELECT 1 FROM master.code_position_rules WHERE smart_code_prefix = 'X')
    BEGIN
        INSERT INTO master.code_position_rules
            (smart_code_prefix, mdct_position_min, mdct_position_max, component_type_es, is_active)
        VALUES ('X', 3500, 3999, 'Pieza especial/No clasificada', 1);
        PRINT '[SEED] Regla X (Especial) insertada.';
    END

    -- =========================================================================
    -- SECCIÓN C: master.notification_routes — 12 rutas iniciales
    -- Implementan Zero-Typing (decisión 20+21 ADR-004):
    --   operario no puede crear texto libre → se bloquea → se notifica al responsable
    -- SLA máximo mitigación = 15 min (consecuencias ADR-004)
    -- =========================================================================
    PRINT '[SEED] Cargando master.notification_routes...';

    -- Ruta 1: Cambios en tipos de evento (tabla de maestros de eventos)
    IF NOT EXISTS (
        SELECT 1 FROM master.notification_routes
        WHERE master_table_name = 'master.event_types'
          AND responsible_role_code = 'MANTENIMIENTO_TROQUELES_RESPONSABLE'
    )
    BEGIN
        INSERT INTO master.notification_routes
            (master_table_name, responsible_role_code, notification_channels,
             sla_minutes, escalation_role_code, is_active)
        VALUES
            ('master.event_types', 'MANTENIMIENTO_TROQUELES_RESPONSABLE',
             'email,push', 15, 'DIRECTOR_OPERACIONES', 1);
        PRINT '[SEED] Ruta notification master.event_types insertada.';
    END

    -- Ruta 2: Proveedores nuevos (compras debe aprobar antes de operar)
    IF NOT EXISTS (
        SELECT 1 FROM master.notification_routes
        WHERE master_table_name = 'master.suppliers'
          AND responsible_role_code = 'COMPRAS_RESPONSABLE'
    )
    BEGIN
        INSERT INTO master.notification_routes
            (master_table_name, responsible_role_code, notification_channels,
             sla_minutes, escalation_role_code, is_active)
        VALUES
            ('master.suppliers', 'COMPRAS_RESPONSABLE',
             'email,push', 60, 'DIRECTOR_COMPRAS', 1);
        PRINT '[SEED] Ruta notification master.suppliers insertada.';
    END

    -- Ruta 3: Tipos de defecto nuevos (Calidad debe codificarlos)
    IF NOT EXISTS (
        SELECT 1 FROM master.notification_routes
        WHERE master_table_name = 'master.defect_types'
          AND responsible_role_code = 'CALIDAD_RESPONSABLE'
    )
    BEGIN
        INSERT INTO master.notification_routes
            (master_table_name, responsible_role_code, notification_channels,
             sla_minutes, escalation_role_code, is_active)
        VALUES
            ('master.defect_types', 'CALIDAD_RESPONSABLE',
             'email,push', 15, 'DIRECTOR_CALIDAD', 1);
        PRINT '[SEED] Ruta notification master.defect_types insertada.';
    END

    -- Ruta 4: Fabricantes nuevos (Ingeniería debe validar antes de usarlos)
    IF NOT EXISTS (
        SELECT 1 FROM master.notification_routes
        WHERE master_table_name = 'master.manufacturers'
          AND responsible_role_code = 'INGENIERIA_RESPONSABLE'
    )
    BEGIN
        INSERT INTO master.notification_routes
            (master_table_name, responsible_role_code, notification_channels,
             sla_minutes, escalation_role_code, is_active)
        VALUES
            ('master.manufacturers', 'INGENIERIA_RESPONSABLE',
             'email,push', 30, 'DIRECTOR_INGENIERIA', 1);
        PRINT '[SEED] Ruta notification master.manufacturers insertada.';
    END

    -- Ruta 5: Categorías de ítem (solo administración del sistema puede crear)
    IF NOT EXISTS (
        SELECT 1 FROM master.notification_routes
        WHERE master_table_name = 'master.item_categories'
          AND responsible_role_code = 'ADMIN_SISTEMA'
    )
    BEGIN
        INSERT INTO master.notification_routes
            (master_table_name, responsible_role_code, notification_channels,
             sla_minutes, escalation_role_code, is_active)
        VALUES
            ('master.item_categories', 'ADMIN_SISTEMA',
             'email', 240, 'DIRECTOR_OPERACIONES', 1);
        PRINT '[SEED] Ruta notification master.item_categories insertada.';
    END

    -- Ruta 6: Reglas de posición MDCT (Ingeniería, impacto contractual)
    IF NOT EXISTS (
        SELECT 1 FROM master.notification_routes
        WHERE master_table_name = 'master.code_position_rules'
          AND responsible_role_code = 'INGENIERIA_RESPONSABLE'
    )
    BEGIN
        INSERT INTO master.notification_routes
            (master_table_name, responsible_role_code, notification_channels,
             sla_minutes, escalation_role_code, is_active)
        VALUES
            ('master.code_position_rules', 'INGENIERIA_RESPONSABLE',
             'email,push', 120, 'DIRECTOR_INGENIERIA', 1);
        PRINT '[SEED] Ruta notification master.code_position_rules insertada.';
    END

    -- Ruta 7: Traducciones de código (trazabilidad MDCT, impacto auditorías externas)
    IF NOT EXISTS (
        SELECT 1 FROM master.notification_routes
        WHERE master_table_name = 'master.code_translations'
          AND responsible_role_code = 'INGENIERIA_RESPONSABLE'
    )
    BEGIN
        INSERT INTO master.notification_routes
            (master_table_name, responsible_role_code, notification_channels,
             sla_minutes, escalation_role_code, is_active)
        VALUES
            ('master.code_translations', 'INGENIERIA_RESPONSABLE',
             'email,push', 60, 'DIRECTOR_INGENIERIA', 1);
        PRINT '[SEED] Ruta notification master.code_translations insertada.';
    END

    -- Ruta 8: Solicitudes datos maestros escaladas (15 min crítico)
    IF NOT EXISTS (
        SELECT 1 FROM master.notification_routes
        WHERE master_table_name = 'master.master_data_requests'
          AND responsible_role_code = 'SUPERVISOR_PRODUCCION'
    )
    BEGIN
        INSERT INTO master.notification_routes
            (master_table_name, responsible_role_code, notification_channels,
             sla_minutes, escalation_role_code, is_active)
        VALUES
            ('master.master_data_requests', 'SUPERVISOR_PRODUCCION',
             'email,push,sms', 15, 'DIRECTOR_OPERACIONES', 1);
        PRINT '[SEED] Ruta notification master.master_data_requests insertada.';
    END

    -- Ruta 9: Materiales/normalizados (Logística/Almacén)
    IF NOT EXISTS (
        SELECT 1 FROM master.notification_routes
        WHERE master_table_name = 'master.normalized_components'
          AND responsible_role_code = 'LOGISTICA_RESPONSABLE'
    )
    BEGIN
        INSERT INTO master.notification_routes
            (master_table_name, responsible_role_code, notification_channels,
             sla_minutes, escalation_role_code, is_active)
        VALUES
            ('master.normalized_components', 'LOGISTICA_RESPONSABLE',
             'email,push', 30, 'DIRECTOR_LOGISTICA', 1);
        PRINT '[SEED] Ruta notification master.normalized_components insertada.';
    END

    -- Ruta 10: Niveles min-max stock (Responsable Mantenimiento Troqueles, decisión 16)
    IF NOT EXISTS (
        SELECT 1 FROM master.notification_routes
        WHERE master_table_name = 'master.minimum_stock_levels'
          AND responsible_role_code = 'MANTENIMIENTO_TROQUELES_RESPONSABLE'
    )
    BEGIN
        INSERT INTO master.notification_routes
            (master_table_name, responsible_role_code, notification_channels,
             sla_minutes, escalation_role_code, is_active)
        VALUES
            ('master.minimum_stock_levels', 'MANTENIMIENTO_TROQUELES_RESPONSABLE',
             'email,push', 60, 'DIRECTOR_OPERACIONES', 1);
        PRINT '[SEED] Ruta notification master.minimum_stock_levels insertada.';
    END

    -- Ruta 11: Tipos de consumible (Calidad para sub-tipo directo con IATF implicación)
    IF NOT EXISTS (
        SELECT 1 FROM master.notification_routes
        WHERE master_table_name = 'master.consumable_types'
          AND responsible_role_code = 'CALIDAD_RESPONSABLE'
    )
    BEGIN
        INSERT INTO master.notification_routes
            (master_table_name, responsible_role_code, notification_channels,
             sla_minutes, escalation_role_code, is_active)
        VALUES
            ('master.consumable_types', 'CALIDAD_RESPONSABLE',
             'email,push', 30, 'DIRECTOR_CALIDAD', 1);
        PRINT '[SEED] Ruta notification master.consumable_types insertada.';
    END

    -- Ruta 12: Rutas de notificación mismas (cambios en configuración, impacto sistémico)
    IF NOT EXISTS (
        SELECT 1 FROM master.notification_routes
        WHERE master_table_name = 'master.notification_routes'
          AND responsible_role_code = 'ADMIN_SISTEMA'
    )
    BEGIN
        INSERT INTO master.notification_routes
            (master_table_name, responsible_role_code, notification_channels,
             sla_minutes, escalation_role_code, is_active)
        VALUES
            ('master.notification_routes', 'ADMIN_SISTEMA',
             'email', 480, 'DIRECTOR_OPERACIONES', 1);
        PRINT '[SEED] Ruta notification master.notification_routes (meta) insertada.';
    END

    COMMIT TRANSACTION;

    PRINT '=== PaverOS V001 SEED completado (COMMIT) ===';
    PRINT 'Datos insertados:';
    PRINT '  - master.item_categories: 4 categorías canónicas';
    PRINT '  - master.code_position_rules: 15 reglas de posición MDCT';
    PRINT '  - master.notification_routes: 12 rutas de notificación';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en PaverOS V001 SEED — Se hizo ROLLBACK ===';
    THROW;
END CATCH;
GO

-- Verificación visual post-seed
PRINT '';
PRINT '--- Verificación post-seed ---';

SELECT 'item_categories' AS tabla, COUNT(*) AS filas FROM master.item_categories
UNION ALL
SELECT 'code_position_rules', COUNT(*) FROM master.code_position_rules
UNION ALL
SELECT 'notification_routes', COUNT(*) FROM master.notification_routes;
-- Esperado: 4 | 15 | 12

GO
