# ADR-015 — Frontend Adaptive Architecture (BD-driven UI matrix)

**Status**: proposed_v1
**Date**: 2026-05-21
**Authors**: Director Xavier Fontcuberta (especificación) + Concilio (dictamen) + Opus (barrido BD + diseño)
**Related**: ADR-009 (rol Director único), ADR-010 (vulnerabilidades + acceso), ADR-013 (portabilidad), Doc Director "Especificaciones Técnicas Frontend Unificado PaverOS"
**Supersedes**: nada (extiende infraestructura existente)
**Sucede a**: ADR-016 (real-time semafórico SSE — próximo), ADR-017 (QR contextual + CV anti-fraude roadmap)

## Contexto

Director entregó 2026-05-21 documento "Especificaciones Técnicas Frontend Unificado PaverOS" con 6 secciones:
1. Filosofía UX (regla 3 clics, semafórico, modo industrial adaptativo)
2. Bloqueos duros UI (validación campos, filtro coherencia física)
3. Menú lateral jerárquico per empresa Pàver/Fontime/Relem
4. Widget Nexus AI esquina superior derecha contextual per rol
5. Lógica QR scanner reorienta pantalla per rol
6. Filtros seguridad óptica calidad (Check Cero, anti-fraude firmas)

Barrido BD obligatorio realizado 2026-05-21 detectó **infraestructura existente** que cubre 30-40% del diseño:

| Doc Director | Tabla/objeto BD existente | Cobertura |
|---|---|---|
| Menú per empresa | `nexus.sidebar_items.company_id` | ✅ 100% |
| Menú per rol | `nexus.sidebar_items.min_security_level` | ✅ 100% |
| Menú per permiso | `nexus.sidebar_items.required_permission` | ✅ 100% |
| Sidebar dinámico | `nexus.v_sidebar_resolved` view + endpoint `/sidebar/tree` | ✅ 90% |
| RBAC role/permission | `dome_iam.roles/permissions/role_permissions/user_roles` | ✅ 100% |
| Permisos per empresa | `dome_iam.company_permissions/company_roles` | ✅ 100% |
| Telemetría features | `analytics.feature_usage` | ⚠️ existe, sin explotar para 3 clics |
| Matriz ILUO operario × máquina | `rrhh.iluo_matrix`, `master.machine_iluo_requirements` | ✅ 100% |
| Ingeniería custodia Pàver | n/a — concepto ausente | ❌ 0% |
| Device profile (industrial/oficina) | n/a | ❌ 0% |
| Validation rules cliente | n/a — hardcoded en componentes hoy | ❌ 0% |
| Widget AI contextual per rol | frontend AiPanel existe sin config BD | ⚠️ 30% |

## Decisión

Construir **arquitectura adaptativa frontend declarativa desde BD** en lugar de hardcodear reglas en React. Coherente con norma constitucional "cero parches" y "MÁXIMA BD perfecta" (la BD es fuente de verdad).

3 ADRs paralelos (este es el primero):
- **ADR-015** (este): UI matrix declarativa (menú + validation + device profiles + AI widget contexts)
- **ADR-016** (próximo): Real-time semafórico via SSE
- **ADR-017** (roadmap): QR contextual + CV anti-fraude (cuando hardware lo permita)

## Cambios propuestos

### 1. Extensión `nexus.sidebar_items` (no big bang, ALTER aditivo)

Nuevas columnas:

```sql
ALTER TABLE nexus.sidebar_items
    ADD readonly_for_other_companies BIT NOT NULL DEFAULT 0,    -- caso ingeniería Pàver
        required_device_profile VARCHAR(20) NULL,                -- 'industrial', 'office', 'mobile', NULL=any
        feature_flag VARCHAR(50) NULL;                            -- opcional, gating per growthbook/local flag
```

Caso de uso ingeniería (sección 3.1 doc Director):

```sql
UPDATE nexus.sidebar_items
SET readonly_for_other_companies = 1
WHERE label_i18n_key LIKE 'sections.engineering%';
-- y company_id = (id de Pàver) en las entries de ingeniería
```

Frontend lee desde `v_sidebar_resolved` ampliada:
- Si `current_company = item.company_id` → editable
- Si `current_company <> item.company_id` AND `readonly_for_other_companies = 1` → consulta (gris, no editable)
- Si `current_company <> item.company_id` AND `readonly_for_other_companies = 0` → oculto

### 2. Nueva tabla `ui.validation_rules` (filtros coherencia física)

```sql
CREATE SCHEMA ui;
CREATE TABLE ui.validation_rules (
    id              UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    target_schema   SYSNAME NOT NULL,     -- 'engineering'
    target_table    SYSNAME NOT NULL,     -- 'dies'
    field_name      VARCHAR(80) NOT NULL, -- 'shut_height_mm'
    rule_type       VARCHAR(20) NOT NULL CHECK (rule_type IN ('range','regex','crossfield','enum','custom')),
    rule_payload    NVARCHAR(MAX) NOT NULL,   -- JSON con {min, max, regex, ...}
    error_message_i18n_key VARCHAR(80) NOT NULL, -- 'validation.dies.shut_height_range'
    severity        VARCHAR(10) NOT NULL CHECK (severity IN ('amber','red')),
    is_active       BIT NOT NULL DEFAULT 1,
    created_at      DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
    company_id      UNIQUEIDENTIFIER NULL,  -- NULL = global, o per empresa
    CONSTRAINT UX_validation_rules_target UNIQUE (target_schema, target_table, field_name, rule_type, company_id)
);
```

Endpoint `GET /api/v1/ui/validation-rules?table=engineering.dies` devuelve reglas activas. Frontend hook `useValidation(table)` aplica:
- `red` → bloqueo duro (botón disabled, doble-confirm)
- `amber` → parpadeo + warning (continuar permitido)

Defense in depth: backend revalida idéntica regla antes de UPDATE/INSERT (no se confía en cliente).

### 3. Nueva tabla `ui.device_profiles` (modo industrial adaptativo)

```sql
CREATE TABLE ui.device_profiles (
    id                  UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    profile_code        VARCHAR(20) NOT NULL UNIQUE,   -- 'industrial_press', 'office_desk', 'mobile_tablet', 'plc_terminal'
    display_name        NVARCHAR(80) NOT NULL,
    min_font_pt         TINYINT NOT NULL,              -- 16 para industrial
    high_contrast       BIT NOT NULL DEFAULT 0,
    touch_target_px_min INT NOT NULL DEFAULT 48,       -- ergonomía dedos guantes
    audio_alerts        BIT NOT NULL DEFAULT 0,
    layout_density      VARCHAR(10) NOT NULL CHECK (layout_density IN ('compact','normal','spacious')),
    notes_i18n_key      VARCHAR(80) NULL
);
```

Detección device profile:
- **Manual**: dropdown en login (operario elige "Prensa #5" → mapping device_id → profile_code)
- **Auto-detect**: mapping `master.workstations(workstation_id → profile_code)` via cookie persistente per device
- **Override admin**: Director puede forzar profile per usuario

### 4. Nueva tabla `ui.ai_widget_contexts` (Nexus AI per rol)

```sql
CREATE TABLE ui.ai_widget_contexts (
    id                  UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    role_key            VARCHAR(50) NOT NULL,   -- 'OPERATOR_PRESS', 'ENGINEER_DESIGN', 'COMMERCIAL', 'PURCHASING'
    widget_type         VARCHAR(30) NOT NULL CHECK (widget_type IN ('progress_bar','alert_list','predictive','metric')),
    data_source         VARCHAR(80) NOT NULL,   -- 'production.machine_strokes_remaining', 'engineering.bom_incompat_alerts', 'commercial.deriva_predictiva'
    refresh_seconds     INT NOT NULL DEFAULT 30,
    color_threshold_amber NVARCHAR(80) NULL,    -- e.g. 'value < 100'
    color_threshold_red NVARCHAR(80) NULL,
    title_i18n_key      VARCHAR(80) NOT NULL,
    is_active           BIT NOT NULL DEFAULT 1,
    sort_order          INT NOT NULL DEFAULT 100
);
```

Frontend `<NexusAiWidget />` consulta `GET /api/v1/ui/ai-widgets?role={current_role}` y renderiza N widgets según resultado.

### 5. Tabla 3 clics analytics (extiende existente)

`analytics.feature_usage` ya existe. Añadir vista:

```sql
CREATE VIEW analytics.v_three_click_audit AS
SELECT
    feature_path,
    AVG(click_count) AS avg_clicks,
    MAX(click_count) AS max_clicks,
    COUNT(DISTINCT user_id) AS users_count
FROM analytics.feature_usage
WHERE created_at > DATEADD(DAY, -30, SYSDATETIME())
GROUP BY feature_path
HAVING AVG(click_count) > 3;
```

Dashboard admin lista features >3 clics → auditoría UX continua. Cumple norma "3 clics" del Director.

### 6. Nuevo invariante `INV-UI-3CLICKS`

```sql
INSERT INTO dbo.business_invariants (code, name, ...)
VALUES ('INV-UI-3CLICKS', 'Regla 3 clics', ...
        'SELECT COUNT(*) FROM analytics.v_three_click_audit WHERE avg_clicks > 3.0', ...);
```

Reporta cuántas features violan la regla. NO bloquea (no es CRITICAL), categoría 'UX'.

## Arquitectura frontend resultante

```
┌─────────────────────────────────────────────────────────┐
│ AppShell (React)                                         │
│  ├─ <DeviceProfileProvider>     ← consulta ui.device_profiles
│  │   └─ aplica font-size, contrast, touch_target_px      │
│  ├─ <CompanySelector>           ← global header          │
│  │   └─ guarda current_company_id en context             │
│  ├─ <Sidebar>                   ← GET /sidebar/tree?...  │
│  │   └─ aplica readonly_for_other_companies               │
│  ├─ <NexusAiWidget>             ← GET /ui/ai-widgets     │
│  │   └─ renderiza por role_key actual                    │
│  └─ <RoutedContent>                                       │
│       └─ <FormWithRules>        ← useValidation(table)   │
│            └─ disabled/amber/red según ui.validation_rules│
└─────────────────────────────────────────────────────────┘
```

## Plan de implementación por fases

| Fase | Alcance BD | Alcance backend | Alcance frontend | Esfuerzo |
|---|---|---|---|---|
| F1 (BD) | V403: ALTER sidebar_items + CREATE ui.* (vacío) | Endpoints `/ui/validation-rules`, `/ui/device-profiles`, `/ui/ai-widgets` | n/a | 1 sesión |
| F2 (Frontend base) | n/a | n/a | `<DeviceProfileProvider>` + `useValidation()` hook + extended sidebar | 2-3 sesiones |
| F3 (Data poblada) | INSERT real en ui.validation_rules para dies, work_orders, components, products | n/a | n/a | 1-2 sesiones |
| F4 (Widget Nexus AI) | INSERT en ui.ai_widget_contexts per rol | endpoint datos contextual per widget_type | `<NexusAiWidget />` real con SSE para refresh | 3-4 sesiones |
| F5 (3 clics audit) | V404: view + invariante | endpoint dashboard | dashboard admin | 1 sesión |

## Mini-dictamen Concilio

- **Arquitectura**: APROBADO con caveat — usar `nexus.sidebar_items` existente (no crear `ui.sidebar`). Coherente con barrido obligatorio.
- **UX lead**: APROBADO + insiste F2 incluya `prefers-reduced-motion` para entorno industrial.
- **Operaciones planta**: APROBADO + `audio_alerts BIT` esencial para prensa ruidosa.
- **Calidad/IATF**: APROBADO. Validation rules en BD garantiza trazabilidad para audits.
- **Seguridad**: APROBADO + recordatorio: backend SIEMPRE revalida (no confiar en cliente).
- **Performance**: APROBADO. Cache `/ui/validation-rules` 5 min cliente, invalidado por SSE.
- **IA local**: APROBADO + integrar `ai_widget_contexts.data_source` con worker ai_warmup existente.

## Consecuencias

**Positivas**:
- Toda la UI matrix declarativa desde BD. Cambiar reglas = INSERT/UPDATE sin redeploy frontend.
- Reutiliza `nexus.sidebar_items` (no duplica).
- Defense in depth: backend revalida.
- Auditable IATF (validation rules history en sys-versioning).

**Negativas**:
- 4 tablas nuevas + 3 ALTER. Migración V403 grande pero aditiva.
- Frontend refactor ~10-15 componentes para usar `useValidation()`. Una sesión por dominio (dies, work_orders, components, etc.).
- ui.validation_rules requiere RLS company_id (sí en schema).

## 8. Sección añadida 2026-05-21 — Relación Personal ↔ BD

Director envió 2026-05-21 segundo bloque (módulos X / 5) describiendo "pasaporte único
operario", "foco_activo" y "firma digital trazabilidad forense". Barrido BD obligatorio
detectó que **el 80% del diseño ya está implementado bajo otros nombres**. Esta sección
mapea el doc del Director al esquema existente para evitar duplicación (norma "cero
parches" + "MÁXIMA BD perfecta").

### 8.1 Mapeo doc Director → BD existente

| Doc Director (módulo 5 / X) | Implementación real BD | Comentario |
|---|---|---|
| Tabla `usuarios` maestra | `box00_adn.staff` (temporal + RLS + concurrency_token V401) | "Usuarios" = staff. Nombre legacy doc Director |
| Tabla `foco_activo` | `production.operator_machine_sessions` + `production.session_time_segments` + `production.session_heartbeats` | NO crear nueva. Reutilizar |
| 3 botones Start/Pause/Stop sin teclado | `production.three_button_sessions` | Patrón cero-typing constitucional ya implementado |
| Tiempos OT mantenimiento | `maintenance.of_time_sessions` | Idem |
| Tiempos tryout troqueles | `engineering.tryout_sessions` | Idem |
| Heartbeat sesión activa | `production.session_heartbeats` + `INV-035` invariante | Heartbeat <24h validado por BD |
| Firma digital indisoluble operario | `security.session_signatures` + sys-versioning temporal en TODAS las tablas críticas | Trazabilidad forense automática |
| Anomalías marcaje | `dome_time.clock_anomalies` | Detección antifraude marcajes |
| Tarifa horaria | `costing.hourly_rate_config` + `box00_adn.department_relations.chr_rate_override` | Existe, pero indirecto. Ver 8.2 |
| Turnos + handover | `production.shifts` + `production.shift_handover_notes` + `digital_thread.shift_handovers` | Completo |
| OEE por turnos | `telemetry.oee_shifts` | Existe |
| Matriz ILUO operario × máquina | `rrhh.iluo_matrix` + `master.machine_iluo_requirements` + `rrhh.machine_iluo_requirements` | Habilita operario en máquina autorizada |
| Vinculación operario → coste proyecto | `commercial.quotation_lines.cost_per_hour_eur` + cascada `production.session_time_segments × hourly_rate` | Cálculo automático tiempo × tarifa |

### 8.2 Gaps reales identificados (ALTER aditivo V403)

Aunque la infraestructura existe, faltan **3 columnas** en `box00_adn.staff` para que el
"pasaporte único" del Director sea operativo desde el frontend (cero-typing en login
puesto, lectura QR/RFID directa):

```sql
-- V403 fragment (ALTER aditivo sobre temporal table requiere SET SYSTEM_VERSIONING OFF/ON)
ALTER TABLE box00_adn.staff
    ADD badge_rfid       VARCHAR(50)  NULL,    -- token físico RFID puesto industrial
        qr_token         VARCHAR(100) NULL,    -- URL canonical pasaporte QR personal
        hourly_rate_eur  DECIMAL(8,2) NULL;    -- denormalizado desde costing.hourly_rate_config

-- Unique para badges físicos (uno por staff)
CREATE UNIQUE INDEX UX_staff_badge_rfid ON box00_adn.staff(badge_rfid) WHERE badge_rfid IS NOT NULL;
CREATE UNIQUE INDEX UX_staff_qr_token   ON box00_adn.staff(qr_token)   WHERE qr_token   IS NOT NULL;

-- TRIGGER que sincroniza hourly_rate_eur cuando cambia costing.hourly_rate_config
-- (mantenimiento denormalización sin riesgo de drift)
```

Razones para denormalizar `hourly_rate_eur` en staff (en lugar de JOIN siempre):
- Cálculo coste sesión en tiempo real (cada minuto) → SQL JOIN cada vez = pesado
- Operarios tienen ~1 tarifa estable (cambia 1-2x/año)
- TRIGGER mantiene consistencia → no hay riesgo divergencia

### 8.3 Trazabilidad forense IATF — query ejemplo (ya funciona hoy)

El Director describe el caso "lote falla a los 3 meses → quién, cuándo, dónde, cómo".
Esa query YA es ejecutable sobre el schema actual:

```sql
-- Trazabilidad forense de un lote de automoción reclamado
SELECT
    qm.measured_at,
    qm.value_measured,
    qm.is_within_tolerance,
    operario.first_name + ' ' + operario.last_name   AS operario_que_midio,
    m.name + ' (#'+m.asset_code+')'                  AS prensa_donde_estampo,
    d.die_number                                      AS troquel_usado,
    ingeniero.first_name + ' ' + ingeniero.last_name AS ingeniero_que_diseno,
    pv.version_number                                 AS version_pieza,
    ss.signature_hash                                 AS firma_digital_indisoluble
FROM quality.measurements qm
JOIN box00_adn.staff operario      ON qm.measured_by = operario.id
JOIN master.machines m              ON qm.machine_id = m.id
LEFT JOIN engineering.dies d        ON qm.die_id = d.id
LEFT JOIN box00_adn.staff ingeniero ON d.created_by = ingeniero.id
LEFT JOIN engineering.product_versions pv ON qm.product_version_id = pv.id
LEFT JOIN security.session_signatures ss ON qm.session_signature_id = ss.id
WHERE qm.batch_id = 'LOT-2026-04-1234'
ORDER BY qm.measured_at;
```

ESTA QUERY NO REQUIERE NINGÚN ADR NUEVO. Solo documentar como caso de uso DocuWare.

### 8.4 Endpoints API necesarios (no infra BD)

| Endpoint | Función | Tablas usadas |
|---|---|---|
| `POST /api/v1/auth/badge-login` | Login por badge RFID/QR (cero-typing) | `box00_adn.staff(badge_rfid, qr_token)` |
| `POST /api/v1/sessions/start` | Inicia foco activo (operario × máquina × OF) | `production.operator_machine_sessions` |
| `POST /api/v1/sessions/{id}/heartbeat` | Heartbeat sesión activa | `production.session_heartbeats` |
| `POST /api/v1/sessions/{id}/finish` | Cierra sesión, calcula delta T × tarifa | `production.session_time_segments` |
| `GET /api/v1/forensic/batch/{batch_id}` | Trazabilidad forense lote | query 8.3 |
| `GET /api/v1/iluo/can-operate?staff_id&machine_id` | Verifica autorización ILUO | `rrhh.iluo_matrix` |

### 8.5 Bug colateral detectado en barrido

`rrhh.empleados` parece tabla **redundante** con `box00_adn.staff`. Sonnet ya reportó
BUG-RRHH-001 (`db.execute_update` no existía, arreglado en P47). Anotar para próxima sesión:

- **TODO**: auditar `rrhh.empleados` vs `box00_adn.staff` — ¿consolidar o documentar
  división de responsabilidades clara?

### 8.6 Actualización plan de fases

Plan F1 actualizado para incluir el ALTER staff:

| Fase | Alcance BD revisado |
|---|---|
| **F1** | V403: ALTER `sidebar_items` (3 cols) + CREATE `ui.validation_rules` + CREATE `ui.device_profiles` + CREATE `ui.ai_widget_contexts` + **ALTER `box00_adn.staff` (badge_rfid + qr_token + hourly_rate_eur) + TRIGGER sync** |
| F2 | Endpoints `/ui/*` + endpoints `/auth/badge-login` + `/sessions/*` |
| F3 | Frontend hooks |

## 9. ADR relacionados (próximas sesiones)

- **ADR-016 Real-time semafórico SSE** (stub firmado 2026-05-21)
- **ADR-017 QR contextual + CV anti-fraude roadmap** (pendiente esbozo)
- **ADR-018 Voice-to-Data** (stub firmado 2026-05-21 — push-to-talk + Whisper local + NER)

## Pregunta SI/NO al Director

¿Procedo a redactar V403 con el detalle BD completo (ui.* tablas + ALTER staff + TRIGGER sync) + endpoints `/ui/*` + `/auth/badge-login` en esta sesión, o lo dejo redactado para próxima sesión y cierro ahora la documentación de los 3 ADRs?

## Referencias

- Doc Director "Especificaciones Técnicas Frontend Unificado PaverOS" 2026-05-21
- ADR-009 rol Director único
- ADR-010 vulnerabilidades + acceso (R1, P1)
- ADR-013 portabilidad
- Barrido BD 2026-05-21 (Opus)
- `nexus.sidebar_items` (esquema existente)
- `dome_iam.*` (RBAC existente)
- `analytics.feature_usage` (telemetría existente)
- `rrhh.iluo_matrix` (matriz operario × máquina existente)
