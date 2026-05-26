-- ============================================================================
-- ARCHIVO: id_innovacion.sql
-- DOMINIO: I+D+i — Investigación, Desarrollo e Innovación
--   Proyectos investigación, experimentos, ensayos materiales/estampación,
--   Propiedad Intelectual, Vigilancia Tecnológica, Knowledge Management,
--   Knowledge Assets, Acta Decisions, Lessons Learned, Digital Thread
-- ERS: Nexus-Stamping Fractal 4.0 §3 — Archivo independiente por dominio
-- Cierra obsesiones de los expertos:
--   #39 ISO 30401 Gestión Conocimiento — Fuga de Conocimiento
--   #22 Formación L&D — Brecha de Conocimiento
--   #41 ISO 30186 IA y Gemelos — Fidelidad del Gemelo Digital
--   #14 Documentación Técnica — Semántica y Claridad
-- ============================================================================
-- ESQUEMAS CUBIERTOS: rdi, knowledge, knowledge_mgmt, digital_thread
-- Generado: 2026-05-11
-- ============================================================================

USE PaverBD;
GO

-- ============================================================================
-- SECCION 1: RDI — Research & Development (12 tablas + 4 vistas)
-- ============================================================================

-- ── Proyectos y financiación I+D+i ─────────────────────────────────────────
-- rdi.research_projects        — Proyectos I+D activos (TRL, presupuesto, deadline)
-- rdi.project_budget           — Presupuesto detallado por proyecto (deducción fiscal)
-- rdi.project_team             — Miembros del equipo + horas dedicadas (justificación fiscal)
-- rdi.collaborations           — Colaboraciones con universidades/centros tecnológicos

-- ── Experimentos y ensayos ─────────────────────────────────────────────────
-- rdi.experiments              — Experimentos formales (hipótesis, método, resultado)
-- rdi.material_trials          — Ensayos de materiales nuevos (D2, aceros experimentales)
-- rdi.stamping_trials          — Ensayos de estampación (curva fuerza, vida útil)

-- ── Propiedad intelectual ──────────────────────────────────────────────────
-- rdi.intellectual_property    — Patentes, modelos utilidad, secretos industriales
--                                Cierra obsesión #18 Propiedad Industrial parcialmente.

-- ── Knowledge & Innovation ─────────────────────────────────────────────────
-- rdi.knowledge_assets         — Activos de conocimiento (procesos único, técnicas patentables)
-- rdi.innovation_initiatives   — Iniciativas innovación con scoring
-- rdi.technology_watch         — Vigilancia tecnológica (alertas, patentes competencia,
--                                novedades sector). Obsesión #22 L&D.
-- rdi.lessons_learned          — Lecciones aprendidas estructuradas (post-mortem)

-- ── Vistas RDI ─────────────────────────────────────────────────────────────
-- rdi.v_fiscal_justification   — Justificación fiscal I+D+i (Modelo 200 anexo)
-- rdi.v_knowledge_map          — Mapa visual de conocimiento (gap analysis)
-- rdi.v_rdi_kpis               — KPIs I+D+i (TRL medio, presupuesto, % completado)
-- rdi.v_rdi_pipeline           — Pipeline proyectos por fase

-- ============================================================================
-- SECCION 2: KNOWLEDGE — Actas, Reuniones, Conocimiento general (14 tablas + 3 vistas)
-- ============================================================================

-- ── Actas y decisiones ─────────────────────────────────────────────────────
-- knowledge.acta_decisions     — Decisiones tomadas con trazabilidad (qué, por qué, por quién)
-- knowledge.meeting_agreements — Acuerdos en reuniones
-- knowledge.meeting_actions    — Acciones derivadas con asignación

-- ── Reuniones ──────────────────────────────────────────────────────────────
-- knowledge.meetings           — Cabecera reuniones (fecha, asistentes, agenda)
-- knowledge.meeting_attendees  — Asistentes
-- knowledge.meeting_agenda_items — Items agenda
-- knowledge.meeting_links      — Vinculación a OTs, OFs, troqueles, proyectos
-- knowledge.meeting_templates  — Plantillas reunión (Daily, Retro, Planning)
-- knowledge.template_agenda_items — Items agenda plantilla

-- ── Entries (artículos, posts) ─────────────────────────────────────────────
-- knowledge.entries            — Artículos de conocimiento (wiki-like)
-- knowledge.entry_attachments  — Adjuntos
-- knowledge.entry_links        — Vínculos a otras entries/entidades
-- knowledge.entry_ratings      — Ratings 1-5 estrellas (qué knowledge es útil)
-- knowledge.taxonomy           — Taxonomía jerárquica (categorías + subcategorías)

-- ── Vistas Knowledge ───────────────────────────────────────────────────────
-- knowledge.v_knowhow_search   — Búsqueda full-text en entries
-- knowledge.v_pending_actions  — Acciones pendientes (cierra obsesión #30 Fluidez)
-- knowledge.v_pending_agreements — Acuerdos pendientes seguimiento

-- ============================================================================
-- SECCION 3: KNOWLEDGE_MGMT — Document Lifecycle (2 tablas + 1 SP)
-- ============================================================================

-- knowledge_mgmt.documents     — Documentos del Knowledge Management con ciclo vida
-- knowledge_mgmt.lessons_learned — Lessons learned formal (diferente de rdi.lessons_learned:
--                                  éste es ISO 30401 compliant con metadata más rica)
-- knowledge_mgmt.sp_archive_document — Archivar documento al cierre proyecto

-- ============================================================================
-- SECCION 4: DIGITAL_THREAD — Trazabilidad cruzada (5 tablas + 1 vista + 3 SPs)
-- ============================================================================

-- Obsesión #41 ISO 30186 IA y Gemelos — Fidelidad del Gemelo Digital

-- digital_thread.thread_links  — Hilos digitales (vínculo cualquier entidad ↔ otra)
-- digital_thread.machine_capabilities — Capacidades máquina (gemelo digital base)
-- digital_thread.performance_baselines — Baselines rendimiento por máquina/proceso
-- digital_thread.process_parameters — Parámetros proceso por fase
-- digital_thread.shift_handovers — Handovers entre turnos (cont. trazabilidad)

-- digital_thread.v_thread_graph — Grafo trazabilidad navegable (frontend)
-- digital_thread.sp_create_thread_link — Crear vínculo (con validación)
-- digital_thread.sp_get_thread_graph — Obtener subgrafo desde nodo
-- digital_thread.sp_record_shift_handover — Registrar handover formal

-- ============================================================================
-- SECCION 5: ENLACES CRUZADOS
-- ============================================================================

-- engineering.dies              ↔ rdi.intellectual_property (patente del troquel)
-- engineering.dies              ↔ digital_thread.thread_links
-- master.materials              ↔ rdi.material_trials
-- master.machines               ↔ digital_thread.machine_capabilities
-- maintenance.work_orders       ↔ knowledge.meetings (acta de revisión)
-- maintenance.of_incidents      ↔ rdi.lessons_learned (post-mortem)
-- box00_adn.staff               ↔ knowledge.meeting_attendees
-- production.operator_machine_sessions ↔ digital_thread.shift_handovers

-- ============================================================================
-- SECCION 6: MIGRACIONES ORIGEN
-- ============================================================================

-- V134 concilio_v27 (Migration)   — knowledge_assets, lessons_learned (V134.2)
-- V252 gap10_digital_thread       — digital_thread.thread_links, machine_capabilities
-- V259 gap17_knowledge_management — knowledge_mgmt.documents
-- (RDI base sin migración numerada — schema legacy heredado V100-V110)

-- ============================================================================
-- SECCION 7: PUNTOS DE OBSESION (cobertura experto)
-- ============================================================================

-- ⚠️ #39 ISO 30401 Gestión Conocimiento — Tablas listas, FALTA workflow operativo:
--                                          - Captura conocimiento implícito veteranos
--                                          - Sucesión planeada por puesto crítico
-- ⚠️ #22 Formación L&D Brecha             — knowledge.entries existe pero no integrado en UI
--                                          como tutoriales contextuales
-- ⚠️ #41 ISO 30186 IA Gemelos             — Estructura BD lista, FALTA:
--                                          - Datos en tiempo real desde PLC
--                                          - Algoritmos gemelo digital activos
-- ⚠️ #14 Documentación Técnica            — Tablas existen, FALTA:
--                                          - Documentar cada SP/Vista/Trigger en
--                                            extended_properties (cierra parcialmente)

-- GAPS pendientes:
-- - Plan sucesión formal para cada puesto crítico (acción humana RRHH)
-- - Integración tutoriales contextuales en frontend (acción dev)
-- - Datos reales de PLCs para gemelo digital (requiere hardware)

PRINT '=== id_innovacion.sql cargado — inventario completo ===';
GO
