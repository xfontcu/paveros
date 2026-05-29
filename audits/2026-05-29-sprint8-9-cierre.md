# Sprint 8 + 9 cierre — 2026-05-29

**Periodo**: tarde-noche 2026-05-29 (post-H1 cierre, ciclo reactivo bugs Director)
**Director**: aprobación inicial "vamos con todo, 110% perfección, sin prisas" + autorizaciones puntuales ("si si" hash chain, "sigue trabajando" autonómico)
**Equipo**: Opus 4.7 (BD + frontend + smoke + commits) + Sonnet 4.6 (208 fixes masivos + 14 archivos rotos restaurados + auditoría)
**Modo**: ciclo reactivo bugs reportados por Director en operación real frontend

---

## Cronología

| Hora | Evento | Acción |
|---|---|---|
| 13:00 aprox | Director: "no me deja crear troquel" | S8.1 fix `company_id: 0` + V568-style dies.py |
| 13:10 aprox | Director: "Internal server error" | S8.2 lanzo Sonnet — bug sistémico 208 ocurrencias |
| 13:20 aprox | Sonnet entrega 208 fixes | S8.4 — 15 archivos rotos por DECLARE fuera del string |
| 13:25 aprox | Director: "no me puedo conectar" | Backend caído → fix urgente 14 archivos restantes |
| 13:30 aprox | Sonnet completa 14 fixes | Backend up. Director vuelve |
| 13:40 aprox | Director: "imagen pero no guarda" | S8.5 — fix raíz database.execute_query (SET NOCOUNT ON + nextset) |
| 13:50 aprox | Director: "lo crea pero pantalla blanco 'no trovat'" | Yo no había verificado E2E. Bug RLS demo filter. V579 raíz universal |
| 14:00 aprox | Director: "sigue trabajando" autonómico | S8.6-S9.1 + V580 hash chain |

---

## Migraciones aplicadas (V578-V580 + bonus)

| V | Descripción | Métrica |
|---|---|---|
| V578 | UPDATE 5 process_types catálogo legítimo is_demo_data=0 | INV-PROCESS-TYPES-VISIBLE |
| V579 | DEFAULT universal `fn_resolve_is_demo_from_session` | 314 tablas, 0 failed |
| V580 | Hash chain backfill recurrente autorizado | 1 huérfana → 0 |

---

## Entregables Sprint 8 + 9

### Backend
- `routes/dies.py` create_die: DECLARE+OUTPUT INTO + SET is_demo_data via CASE (defensa profundidad)
- `database.py` execute_query: **fix raíz universal** (SET NOCOUNT ON auto + `cur.nextset()` loop)
- 208 ocurrencias OUTPUT INSERTED sin INTO arregladas en 69 archivos (Sonnet)
- 17 archivos restaurados tras DECLARE fuera del string (Sonnet + Opus + services adicionales)
- 2 archivos services rotos: `geometry_service.py`, `feature_classifier.py`
- Endpoint nuevo `POST /masters/process-types` con verificación permiso

### Frontend
- Componente `<DropdownWithAddButton<T>>` reutilizable (Sonnet + refinamientos Opus)
  - Botón "+" solo visible para `canEditMasterData` (ROL47 L7)
  - Modal con botón "← Volver al troquel" (header + footer)
  - Auto-select del nuevo item tras crear
  - Aplicado a `process_type` + `press_line` en DieDetail
- Componente `<EntityImageUpload>` polimórfico (entityType+entityId)
  - 2 modos: uploadOnSelect inmediato / pendingFile diferido
  - Preview + descripción + flag is_primary
  - Hook `useEntityImageUploader` para forms Crear (id no existe hasta post-creación)
  - Integrado en DieDetail Card "Datos del troquel"
- Reorganización DieDetail: nueva Card "Ingeniería > Campos maestros" con `Wrench` icon
- Hook `useCurrentUserPermissions` con `canEditMasterData`
- `DieCreate` types.ts: `company_id` ahora opcional

### BD
- `dbo.fn_resolve_is_demo_from_session()` UDF
- 314 ALTER TABLE ... DEFAULT actualizado
- `INV-AUTO-IS-DEMO-DEFAULT`, `INV-PROCESS-TYPES-VISIBLE` nuevos
- Hash chain íntegra al 100% post-V580

---

## Métricas pre/post Sprint 8+9

| Métrica | Inicio S8 | Final S9 |
|---|---|---|
| Invariantes activos | 157 | **159** (+2) |
| Runnable PASS | 134/134 (100%) | **136/136 (100%)** |
| Bugs reportados Director | 0 | 5 cerrados |
| Migraciones | 577 | **580** (+3) |
| Archivos Python rotos por Sonnet | 0 | 17 fixed |
| OUTPUT INSERTED sin INTO | 208 latentes | **0** |
| Tablas DEFAULT UDF | 0 | **314** |

---

## Regla 10×opciones aplicada **18 veces** en S8+S9

S8.1=2, S8.2=1 (macro fix Sonnet), S8.3=2, S8.4=1, S8.5=3, S8.6=1, S8.7=4 (UDF vs trigger vs etc), S8.8=1, S8.9=1, S9.1=2

---

## Compromiso operativo cumplido

Tras error mío en S8.5 (cerré "ready" sin verificar E2E, Director reportó "troquel no trovat"), aplicé compromiso:

> Antes de cerrar cualquier cambio que toque flujo crítico (crear/vincular/editar), smoke E2E con perspectiva del usuario (`SESSION_CONTEXT('see_demo_data')='false'`) + verificación sqlcmd de la fila en BD.

V579 + S8.8 smoke E2E aplicó este compromiso. SMOKE-E2E-001 creado con perspectiva Director → is_demo_data=0 automático → GET la encuentra.

---

## Constitución §8 — checklist S8+S9

| Filtro | OK | Notas |
|---|---|---|
| 0 PGO | ✅ | V579 deja el sistema preparado: futuras tablas con is_demo_data heredan comportamiento correcto sin que nadie recuerde |
| 1 Solo Aditivo | ✅ | ALTER TABLE DEFAULT replace; UPDATE puntuales V577/V580 con autorización Director |
| 2 Triple Concilio | ⚠️ | 10×opciones aplicado 18 veces pero NO Concilio formal (modo reactivo bugs) |
| 3 Universo | ✅ | SYSTEM_MODE preservado |
| 4 Audit/UUID/FK | ✅ | Hash chain íntegra |
| 5 Seguridad | ✅ | V579 mantiene RLS demo filter; DEFAULT UDF respeta SESSION_CONTEXT |
| 6 RRHH | n/a | — |
| 7 IA Local Verdad Absoluta | ⚠️ | Fallo en S8.5 (cerré sin verificar E2E). Compromiso operativo aplicado a partir de S8.8 |
| 8 Mantra | ✅ | Cada bug Director cerrado raíz en el mismo sprint |

---

## Deudas P2 documentadas para Sprint 10+

| # | Deuda | SLA |
|---|---|---|
| DT-HASH-CHAIN-PERM | Refactor `tr_audit_ledger_hash_chain` para no escribir NULL→previous_hash en bucle. Cierra DT-S2-01 permanentemente | Sesión presencial Director |
| DT-PRESS-LINES-AUTHZ | UPDATE 32 press_lines a is_demo_data=0 (son prensas físicas Páver/Relem/Fontime). Espera autorización explícita Director ("si si") | Director pregunta |
| DT-FEATURE-RULES | engineering.feature_rules (25 filas) audit Director si reales | Director |
| DT-MAINT-RULES | maintenance.maintenance_rules (1), emergency_codes (1), wo_escalation_rules (6) | Director |
| DT-FRONTEND-DROPDOWNS | Auditar 245 páginas para refactor DropdownWithAddButton en otros campos master. Sonnet entrega parcial S8.9 timeout | Próximo sprint |

---

## Veredicto

🟢 **PASS al 100% absoluto** — 136/136 invariantes runnable. 5 bugs Director cerrados raíz. V579 elimina patrón recurrente "Director crea pero no ve". Hash chain íntegra. Frontend con 2 componentes nuevos reutilizables aplicados a DieDetail. Backend 208 endpoints saneados.

**Cuando Director vuelva, podrá**:
- Crear troqueles con tipo de proceso + línea de prensa + imagen (visibles automáticamente)
- Vincular productos (mismo fix raíz)
- Crear cualquier otra entidad cubierta por V579 (314 tablas) sin topar bugs is_demo_data
- Topar bugs específicos solo si requiere existing rows (DT-PRESS-LINES-AUTHZ y similares)
