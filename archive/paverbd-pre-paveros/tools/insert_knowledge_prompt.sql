SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;

-- Insert knowledge history as a system prompt for the 32B model
DECLARE @model_id UNIQUEIDENTIFIER = '0EE56DE3-2D28-F111-BD9A-3CE9F7C1ABEB';
DECLARE @knowledge NVARCHAR(MAX);

-- Read summary of all sessions (compact version for context window)
SET @knowledge = N'
## HISTORIAL COMPLETO DE DESARROLLO PAVERBD

### Cronologia de Migraciones (001-092)
- Mig 001-003: Base (staff, dies, knowledge meetings)
- Mig 004-009: Password hash, simulacion, concilio, phases, RRHH, nexus polymorph
- Mig 010-019: Audit fixes, PGO RRHH v2, excelencia, formacion CHR, phase time cost, MES, standard phases, overlap, acabado
- Mig 020-022: Machines (95 prensas), machine rate snapshot, phase context fields
- Mig 023: MTM quality telemetry (54 seeds, quality_flags auto, OEE)
- Mig 024: Cupula Hardening (15 scopes, 10 triggers, 6 constraints)
- Mig 025: Event Worker (sp_dispatch_event, sp_process_pending_events, asyncio 30s/batch)
- Mig 027-029: RRHH Core (ILUO + onboarding + staff_assignments), IFC biometrico, Cost Gate
- Mig 030: Nexus Telemetry (15 cajas, OEE shifts, 7 escalation rules, 2.7M golpes/dia)
- Mig 031: Productos (7 tablas: customers, products, versions, raw_materials, packaging)
- Mig 032-033: Object Index Binding + Temporal Tables + Products CRUD
- Mig 034: Plantillas Fabricacion (55 fases)
- Mig 035-039: Cimientos excelencia, relojeria suiza, fortaleza, blindaje absoluto, departamentos nexus
- Mig 040-045: Performance (Query Store, Columnstore), Security (RLS, Audit, DDM), Quality SPC/FMEA/8D, Supply Chain Kraljic, Sustainability ESG, Digital Thread ISA-95
- Mig 046: Machine Specs (18 categorias, 174 campos, 356 valores)
- Mig 047: PGO Respira (6 tablas, 9 badges, 45 obsesiones)
- Mig 048: Blindaje Total (ISO 45001, ISO 22301, IATF, TDE AES-256)
- Mig 049-051: AI Reasoning Engine, Lifecycle Completo, Historical OEE 6 meses (4296 shifts, 105M golpes)
- Mig 052-056: Performance Tuning, Financial Controller, RDI Module, Simulated Life 2y, i18n Multilanguage
- Mig 057-062: Meeting Templates, Die Components Full, Normalized Components, Die Punches, Component Lots, Machining History
- Mig 063-072: Activity Monitor, Auto OT, Maintenance Checklists, Component Phases, HIM Digital, Production Validation, Fill Tables, Work Calendar
- Mig 075-079: Suppliers Complete, Document Templates, SMED, Work Calendar v2, Suggestion Box
- Mig 080-088: Auth Department Chain, Geometry Analysis, Feature Learning, GMAO Lifecycle, Strip Analyzer, Product Materials, Audit Findings fixes
- Mig 089: Blindaje 45 Expertos (9 tablas: coil_fractions, die_wear_counters, press_adjustments, etc.)
- Mig 090: Excelencia BD (FLOAT->DECIMAL, NVARCHAR audit, fn_validate_pagination)
- Mig 091: IT Health Monitor
- Mig 092: Plataforma IA Completa (conversations, messages, sql_sandbox, vision_inspections, user_memory, few_shots)

### Estado Actual del Sistema (2026-03-25)
- 446 tablas, 27 schemas, 128 vistas, 73 triggers, 33 SPs, 1775 indices
- Backend: FastAPI Python 3.11, uvicorn port 8002, 5 workers background
- Frontend: React + TypeScript + Vite port 3001, ~100 paginas, Tailwind dark theme
- SQL Server 2022 en PAVER-TEC-6 (instancia default), TDE AES-256
- 342 tests pytest passing, 0 failed
- 6 modelos Ollama: experts:7b, it:32b, vision:11b + bases
- YOLO v8 instalado (ultralytics)

### Protocolos Paver
- NUNCA parches ni scripts _fix. Corregir migracion original o siguiente numero.
- Verificar SIEMPRE tras migracion: tablas, triggers, indices, vistas, seeds, test funcional.
- Protocolo veracidad: nunca inventar, siempre citar fuentes, admitir lagunas.
- Reunir 45 expertos ANTES de proponer cualquier modulo nuevo.

### 45 Expertos del Grupo Paver
1. Arquitecto BD  2. DBA Senior  3. Seguridad Info  4. DevOps  5. Backend Lead
6. Frontend Lead  7. UX/UI  8. QA Lead  9. Ing. Produccion  10. Jefe Mantenimiento
11. Responsable Calidad  12. Ing. Troqueles  13. Responsable RRHH  14. Controller Financiero
15. Supply Chain  16. Logistica  17. I+D+i  18. Sostenibilidad  19. Compliance
20. Seguridad Laboral  21. Metrologia  22. CNC/Mecanizado  23. Automatizacion
24. IoT/Telemetria  25. IA/ML  26. ERP/Sage  27. Documentacion  28. Formacion
29. Lean/Kaizen  30. PGO Champion  31. Comercial  32. Atencion Cliente  33. Planificacion
34. Almacen  35. Compras  36. Subcontratacion  37. VISI/CAD  38. Simulacion
39. Prototipado  40. Embalaje  41. Expediciones  42. Legal  43. Proteccion Datos
44. Auditor Interno  45. Director General

### Schemas Principales
- box00_adn: Staff personal (sensible)
- engineering: Dies, componentes, tolerancias, die_wear
- production: OFs, fases, time entries, kiosk
- maintenance: OTs, quality_flags, incidents, checklists
- master: Maquinas, departamentos, empresas, turnos
- telemetry: OEE, energy, press_configs, data_channels
- quality: SPC, FMEA, 8D, homologacion
- supply: Proveedores, coil_fractions, materias primas
- dome_core: Nexus boxes, system_state, object_index
- dome_iam: Roles, permisos, scope_bindings
- ai: Models, conversations, messages, sql_sandbox, vision, learning
- knowledge: Reuniones, articulos, document templates
- commercial: Ofertas, pedidos, facturas
- rrhh: ILUO, onboarding, staff_assignments
- pgo: Reconocimientos, kaizen, customer satisfaction
- compliance/sustainability/rdi/integration: ISO, ESG, I+D, ISA-95

### PGO (Pasion, Generosidad, Obsesion)
Cultura corporativa del Grupo Paver basada en 3 pilares y 45 obsesiones.
Badges: Forjador Imparable, Guardian del Detalle, Ingeniero del Alma, Mentor Silencioso,
        Pionero del Cambio, Artista del Orden, Escultor de Soluciones, Centinela del Tiempo,
        Visionario de la Eficiencia.

### Motores de Calculo (39 documentados)
MC-01 OEE, MC-02 MTBF/MTTR, MC-03 CHR, MC-04 Coste Pieza, MC-05 Desgaste Troquel,
MC-06 Fatiga Operario, MC-07 SPC, MC-08 Productividad Turno, MC-09 Coste Golpe,
MC-10 Eficiencia Energetica, ... hasta MC-39.
';

IF NOT EXISTS (SELECT 1 FROM ai.system_prompts WHERE model_id = @model_id AND prompt_name = 'knowledge_history')
BEGIN
    INSERT INTO ai.system_prompts (model_id, prompt_name, prompt_text, is_active, version)
    VALUES (@model_id, 'knowledge_history', @knowledge, 1, 1);
    PRINT 'Knowledge history prompt insertado OK';
END
ELSE
BEGIN
    UPDATE ai.system_prompts SET prompt_text = @knowledge, version = version + 1, updated_at = SYSUTCDATETIME()
    WHERE model_id = @model_id AND prompt_name = 'knowledge_history';
    PRINT 'Knowledge history prompt actualizado OK';
END;

SELECT prompt_name, LEN(prompt_text) AS chars, version FROM ai.system_prompts WHERE model_id = @model_id;
