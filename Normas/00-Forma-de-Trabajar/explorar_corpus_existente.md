---
name: explorar-corpus-antes-de-proponer-arquitectura
description: "Antes de proponer cualquier arquitectura nueva, explorar exhaustivamente carpetas de decisiones arquitectónicas previas y CLAUDE.md raíz del proyecto"
metadata: 
  node_type: memory
  type: feedback
  originSessionId: c847b650-ff5a-412b-b1e4-c1f85a57355b
---

**Regla operativa crítica:** Antes de redactar cualquier ADR nuevo o proponer arquitectura, ejecutar OBLIGATORIAMENTE estos pasos en orden:

1. **Leer `CLAUDE.md` raíz del proyecto** (puede tener info crítica de stack, convenciones, configuración)
2. **Explorar `BD_DECISIONES_ARQUITECTONICAS/`** (o equivalente: cualquier carpeta llamada DECISIONES, ADR, ARCHITECTURE, decisions)
3. **Explorar `production/docs/`** completo
4. **Explorar `production/docs/legacy/`** (Biblias y Concilio en PaverOS)
5. **Buscar semánticamente** en BD por palabras-clave equivalentes (no solo el nombre exacto que asumo). Ej: para audit, buscar también `change_log`, `event_log`, `history`, `journal`, `tracking`, `trail`, no solo `audit_ledger`/`audit_log`

**Why:** El 2026-05-15 yo (Opus) redacté ADR-003 (1900+ líneas) sobre rediseño completo del sistema audit. Lo firmó el Director textualmente. Una hora después, al explorar `production/`, descubrí que existía `BD_DECISIONES_ARQUITECTONICAS/AUDIT_TRAIL_ARCHITECTURE.md` (15-abr) que ya definía `nexus.change_log` como canónica oficial — una tabla que mis Frentes C/D no detectaron porque buscaron solo nombres con `audit_ledger`/`audit_log`. Resultado: ADR-003 basado en premisa incompleta, Oleada 1 V381 pausada, posible reinvención de la rueda.

**Causa raíz del fallo:**
- Confié en memoria + queries SSMS por nombre exacto
- No exploré la estructura del proyecto antes de proponer arquitectura
- Mis Frentes C/D buscaron tablas con LIKE '%audit_ledger%' OR '%audit_log%' — `nexus.change_log` no contiene ninguna de esas palabras

**How to apply:**

- **Para CADA nueva propuesta arquitectónica**:
  1. ¿He leído `CLAUDE.md` raíz hoy en esta sesión? Si no → leer
  2. ¿He listado `production/docs/` y `BD_DECISIONES_ARQUITECTONICAS/` (si existen)? Si no → listar
  3. ¿He buscado en BD por sinónimos semánticos del concepto que voy a crear? Si no → buscar
  4. ¿Algún documento previo cubre lo que voy a proponer? Si sí → leer y citar como precedente, NO ignorar
  5. ¿La info del CLAUDE.md está actualizada? Verificar fecha + comparar con queries reales (CLAUDE.md de PaverOS estaba 1 mes desactualizado y subestimaba conteos en 3-4x)

- **Para búsquedas en BD**:
  - SIEMPRE usar queries con OR de sinónimos semánticos (`audit`, `log`, `change`, `event`, `history`, `journal`, `tracking`, `trail`)
  - Comprobar también `sys.sql_modules` por keyword (procesos que mencionan el concepto)
  - Comprobar tablas que NO siguen convención de naming (legacy, mal nombradas, etc.)

- **Si descubro que la propuesta es redundante con algo existente**:
  - Reconocer abiertamente el error al Director
  - Reabrir el ADR (status `superseded by ADR-XXX` o `deprecated`)
  - NO defender la propuesta solo porque ya invertí trabajo en redactarla
  - Documentar la lección meta para no repetir el patrón

Ver también [[normas-oro-paveros]] (automatización + IA propone humano decide) y [[siempre-opinion-expertos]].

---

## REINCIDENCIA 2026-05-16 — SEGUNDA VEZ EN 24 HORAS

Tras la lección ADR-003, redacté propuesta arquitectónica de "Pilar IA-Observabilidad" con 5 capas como si fuera diseño nuevo. Solo después de lanzar agente exploratorio descubrí que:

- **Schema `ai` con 29 tablas YA EXISTE** (incluyendo `ai.action_proposals`, `ai.explainability_log`, `ai.predictions`, `ai.vision_defect_patterns`, `ai.conversations`, `ai.models`)
- **Service Broker ACTIVO en PROD** con 2 colas custom (`NexusEventQueue`, `NexusInitiatorQueue`)
- **14 tablas evento por dominio YA EXISTEN** (`nexus.event_bus`, `production.downtime_events`, etc.)
- **52 triggers escriben eventos** (patrón AFTER ya establecido)

**Lo único realmente faltante**: vector DB + embeddings. El 70% del pilar ya estaba construido.

**Refuerzo a la norma:**

- **PASO 0 OBLIGATORIO antes de proponer cualquier arquitectura nueva**:
  - Listar TODOS los schemas con `SELECT name FROM sys.schemas WHERE schema_id > 4 AND name NOT IN ('dbo','sys','INFORMATION_SCHEMA','guest')`
  - Para CADA schema relevante al dominio: listar tablas, vistas, procedimientos
  - Para el concepto que voy a proponer: buscar por 5+ sinónimos en nombres tabla/columna/procedure
  - **NUNCA empezar a redactar arquitectura sin hacer este barrido**

- **Norma operativa nueva**: cuando el Director pida algo arquitectónico, mi PRIMERA acción es lanzar agente exploratorio con barrido amplio. NO empezar a escribir propuesta hasta que ese agente termine.

- **Anti-patrón a evitar**: "El Director pide X. Yo conozco arquitecturas para X. Voy a proponer Y, Z, W." — esto ignora qué ya existe. Patrón correcto: "El Director pide X. Voy a verificar qué hay para X. Luego propongo el delta."
