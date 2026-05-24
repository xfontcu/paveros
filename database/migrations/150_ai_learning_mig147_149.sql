/*
 * Migration 150 — AI Learning: Teach IAs about Migrations 147-149
 *
 * 11 new few-shot examples covering:
 * - Interactive tutorials system
 * - Broken views fix (root cause + solution)
 * - Disabled FKs (root cause + solution)
 * - Duplicate indexes cleanup
 * - TV Display endpoints
 * - Predictive maintenance
 * - VDA 6.3 auto-evidence
 * - Health endpoint
 * - SPC Western Electric rules
 * - Offline indicator / PWA
 * - Current DB stats
 */

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score, is_active)
VALUES
('system', 'como funcionan los tutoriales?',
 'Los tutoriales de PaverBD son interactivos: destacan elementos reales de la UI con un spotlight dorado, navegan automaticamente a la pagina correcta, y en pasos de tipo "click" esperan a que hagas clic en el elemento destacado para avanzar. Hay 9 tutoriales que cubren desde el primer dia hasta la prediccion de desgaste. Accede desde Menu > Tutoriales.',
 'tutorials,frontend,interactivo', 5, 1);

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score, is_active)
VALUES
('database', 'por que habia vistas rotas en la BD?',
 'Habia 9 vistas rotas porque la Migracion 040 consolido tablas duplicadas (ej: financial.invoices a commercial.invoices, supply.suppliers a master.suppliers) pero NO actualizo las vistas que las referenciaban. La Migracion 147 las reparo todas: financial.* apuntan a commercial.invoices, supply.* usan master_supplier_id UUID para bridge a master.suppliers, ai.v_vision_recent apunta a quality.vision_inspections.',
 'vistas,migracion,consolidacion,040,147', 5, 1);

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score, is_active)
VALUES
('database', 'por que habia FKs deshabilitadas?',
 'Las 11 FKs deshabilitadas venian de la Migracion 039 que restauro 7 tablas renombradas como hacked_table con sinonimos. Al restaurarlas, las FKs de maintenance.work_orders (10) y dome_core.cupula_scopes (1 self-ref) quedaron deshabilitadas. La Migracion 147 las re-habilito con WITH CHECK CHECK CONSTRAINT tras verificar 0 orphan rows.',
 'fks,migracion,039,147,hacked', 5, 1);

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score, is_active)
VALUES
('database', 'hay indices duplicados en la BD?',
 'Se encontraron 14 pares de indices con mismas key columns. Tras analisis: 5 eran verdaderamente redundantes y fueron eliminados en Migracion 148. Los 9 restantes tienen filtros WHERE o INCLUDE columns diferentes, asi que sirven propositos distintos. Ejemplo: nexus.event_bus tenia 3 indices en (status,emitted_at) — se elimino el sin filtro porque los otros 2 filtrados cubren las hot queries.',
 'indices,duplicados,migracion,148,rendimiento', 5, 1);

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score, is_active)
VALUES
('frontend', 'como pongo la pantalla de TV en produccion?',
 'Navega a /display?mode=production para el modo TV de produccion (OEE, OFs activas, maquinas, alertas). Tambien hay /display?mode=quality y /display?mode=maintenance. No requiere autenticacion — ideal para pantallas de taller. Se auto-refresca cada 30 segundos.',
 'tv,display,produccion,kiosco,pantalla', 5, 1);

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score, is_active)
VALUES
('ai', 'como funciona el mantenimiento predictivo?',
 'El modulo de mantenimiento predictivo (Migracion 147) tiene 2 tablas: ai.predictive_models (modelos entrenados por tipo de troquel) y ai.predictions (predicciones con riesgo alto/medio/bajo). Accede desde /predictive-maintenance. Los modelos usan historial de golpes, afilados y OTs para predecir fallos. Complementado con v_die_mtbf_analysis y v_cost_per_stroke.',
 'predictivo,ia,troqueles,desgaste,mtbf', 5, 1);

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score, is_active)
VALUES
('quality', 'como genero evidencia VDA 6.3 automatica?',
 'El SP quality.sp_generate_vda_evidence compila automaticamente evidencia de los 13 elementos VDA 6.3 (P2-P7) buscando en las tablas reales: P2=production_orders, P3=dies, P4=suppliers+certificates, P5=spc_measurements+control_plans, P6=production_runs+phase_time_logs, P7=ncrs+8d_reports. Accede desde /quality/vda-evidence.',
 'vda,calidad,auditoria,evidencia,iatf', 5, 1);

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score, is_active)
VALUES
('system', 'como compruebo la salud del sistema?',
 'GET /api/v1/health devuelve un JSON con: estado BD (tablas, vistas, SPs, triggers, tamano), estado workers (eventos pendientes, inbox sin leer) y timestamp. La vista dbo.v_system_health consolida metricas de DB + FKs + indices + vistas.',
 'health,monitoring,sistema,estado', 5, 1);

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score, is_active)
VALUES
('quality', 'que son las reglas Western Electric en SPC?',
 'La vista quality.v_spc_western_electric_violations detecta 6 reglas de control estadistico: Rule1 (1 punto fuera de 3sigma), Rule2 (2 de 3 fuera de 2sigma), Rule3 (4 de 5 fuera de 1sigma), Rule4 (8 consecutivos mismo lado), Rule5 (6 consecutivos crecientes/decrecientes), Rule6 (14 alternando arriba/abajo). Usa quality.spc_measurements.',
 'spc,western,electric,calidad,estadistico', 5, 1);

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score, is_active)
VALUES
('frontend', 'que pasa si se pierde la conexion?',
 'PaverBD tiene un componente OfflineIndicator que detecta la perdida de conexion y muestra un banner rojo. Cuando vuelve Internet muestra amarillo mientras sincroniza y luego verde. El Service Worker en sw.js usa 4 estrategias de cache para funcionar offline (PWA). Los cambios se guardan localmente y se replayan al reconectar.',
 'offline,pwa,service-worker,conexion', 5, 1);

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score, is_active)
VALUES
('database', 'cual es el estado actual de la BD?',
 'Estado a 29/03/2026 post-auditoria integral: 546 tablas, 196 vistas (0 rotas), 49 SPs, 100 triggers, 737 FKs (0 deshabilitadas, 0 untrusted), 1063 CHECKs (0 untrusted), 2087 indices (0 deshabilitados, 0 duplicados), 32 schemas, 229 MB. DBCC CHECKDB sin errores. Todo corregido en Migraciones 147-149.',
 'estadisticas,auditoria,bd,estado,resumen', 5, 1);
GO

PRINT '=== Migration 150: 11 few-shots added for AI learning (Mig 147-149) ==='
GO
