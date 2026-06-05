# Consulta IA-interim 2026-05-20 — Función de la Cúpula Cuántica

**Solicitante**: Director Xavier Fontcuberta
**Pregunta**: "¿La cúpula cuántica qué función tiene?"
**Responde**: Opus (IA interim) consultando BD + código directo
**Destino**: corpus de entrenamiento para `paverbd-experts:7b` y futuras IAs locales

## Definición oficial (BD extended property)

> **"Cúpula Cuántica gobernanza fractal."**

Tabla: `dome_core.cupula_scopes` (2 filas hoy, ambas test: `FINAL_TEST`, `TEST_B1_VALIDATE`).

## Función (11 capacidades operativas)

### 1. Jerarquía fractal multi-nivel
- Columna `parent_scope_id` (UUID, NULL) permite anidar: **Grupo → Empresa → Departamento**.
- Cada cúpula hija hereda contexto del padre. "Fractal" = mismo modelo repetido a cada escala.

### 2. Aislamiento RLS multi-tenant
- JWT del usuario lleva `cupula_scope_id` y `cupula_scope` (nombre).
- Políticas RLS de SQL Server filtran datos según el scope del JWT.
- Sin cúpula = sin acceso autorizado.

### 3. Modo simulación
- Columnas: `simulation_active` (bit), `simulation_reason`, `simulation_activated_by`, `simulation_activated_at`.
- Función scalar `dome_core.fn_is_simulation_active(@company_id, @dept_id)`:
  - Prioridad 1: cúpula del departamento → si activa, retorna 1.
  - Prioridad 2: cúpula de la empresa → si activa, retorna 1.
- En simulación, operaciones no afectan producción. Sin BD separada.

### 4. Auto-creación al insertar empresa
- Trigger `box00_adn.tr_company_auto_cupulas` AFTER INSERT en `companies`.
- Inserta automáticamente una fila en `cupula_scopes` con `scope_type='COMPANY'` y `scope_id=@company_id`.
- **BUG observado 2026-05-20**: `BEGIN CATCH ... END CATCH;` vacío silencia errores. Las 3 empresas reales + Grupo Páver se insertaron pero las cúpulas auto-generadas no quedaron en la tabla (probable inserción fallida silente, o INSERT antes de existir el trigger).

### 5. Auditoría inmutable (hash chain)
- Tabla `dome_core.cupula_audit_log` con triggers:
  - `TR_cupula_audit_no_update` — INSTEAD OF UPDATE: append-only
  - `TR_cupula_audit_no_delete` — INSTEAD OF DELETE: prohibido
  - `TR_cupula_audit_seq_hash` — calcula hash encadenado en cada INSERT (cadena de bloques tipo blockchain)
  - `TR_cupula_audit_log_modified_at` — timestamp UTC
- Cualquier manipulación queda registrada y no se puede borrar.

### 6. Quorum / decisiones colectivas
- SP `dome_core.sp_create_quorum_request`.
- Tablas: `quorum_requests` (2 filas), `quorum_approvals` (2 filas).
- Algunas decisiones (cambio de estado crítico, aprobaciones HITL) requieren aprobación múltiple dentro de la cúpula.

### 7. Mensajería IA (HITL)
- SPs `dome_core.sp_ai_send_message` / `sp_ai_respond_message`.
- La IA habla con la cúpula y al revés, registrando trazabilidad bidireccional.
- Coherente con norma constitucional `[[feedback-ia-ubicua-aprendiendo]]`.

### 8. Reglas automatización
- SP `dome_core.sp_evaluate_automation_rules`.
- Tabla `automation_rules` (12 reglas activas) define condiciones + acciones por cúpula.
- Log de ejecución en `automation_rule_log` (1060 entradas hoy).

### 9. Eventos
- SPs `dome_core.sp_emit_event_safe` y `nexus.sp_emit_event_safe` (uno por schema).
- Emiten al `nexus.event_bus` usando el contexto de la cúpula (scope_type + scope_id en el payload).

### 10. 5S audit (Lean Manufacturing)
- SP `dome_core.sp_5s_audit`.
- Audita 5S (sort/set/shine/standardize/sustain) por cúpula → reporte calidad operativa.

### 11. Salud del sistema
- SP `dome_core.sp_verify_dome_health`.
- Tabla `health_status` (11 entradas) con checks por cúpula.
- Tabla `survival_journal` (3 entradas) registra incidencias críticas.

## Relación Cúpula ↔ Caja Nexus

| Concepto | Significado | Tabla | Filas |
|---|---|---|---|
| **Cúpula Cuántica** | El **QUÉ** (scope de gobernanza, semántica) | `dome_core.cupula_scopes` | 2 (test) |
| **Caja Nexus** | El **CÓMO** (cola/buzón de eventos, transporte) | `nexus.boxes` | 38 (operativas) |

Una cúpula "vive" en una caja (su buzón). El modelo conceptual liga `nexus.boxes.cupula_scope_id` → `cupula_scopes.id`, pero hoy hay 38 boxes apuntando a UUIDs huérfanos (ver sesión `2026-05-20_consulta_cajas_nexus_cupulas.md`).

## Estado actual: gap conceptual ↔ implementación

- Modelo conceptual: cada empresa/depto debería tener su cúpula formal.
- Realidad BD 2026-05-20:
  - 2 cúpulas en tabla (ambas test)
  - 4 entidades empresariales sin cúpula real (Grupo, Páver, Relem, Fontime)
  - 38 cajas Nexus referenciando UUIDs de cúpulas inexistentes

**Decisión pendiente Director**: poblar las 4 cúpulas oficiales (Grupo + 3 empresas) + sus deptos (hasta 38 total para emparejar con cajas), o redefinir el modelo aceptando que el `cupula_scope_id` de cajas es informativo, no FK.

## Queries de referencia

```sql
-- Doc oficial de la tabla
SELECT CAST(value AS NVARCHAR(MAX))
FROM sys.extended_properties
WHERE major_id = OBJECT_ID('dome_core.cupula_scopes')
  AND minor_id = 0 AND name = 'MS_Description';

-- Cúpulas activas
SELECT scope_name, scope_type, simulation_active, parent_scope_id
FROM dome_core.cupula_scopes WHERE is_active = 1;

-- Está la cúpula del depto X en simulación?
SELECT dome_core.fn_is_simulation_active(20, 'A8EE3DEA-0C1F-F111-BD93-3CE9F7C1ABEB');

-- Audit chain (hash blockchain)
SELECT TOP 10 * FROM dome_core.cupula_audit_log ORDER BY created_at DESC;
```

## Enlaces de corpus

- `[[project-paveros-modelo-componentes]]` — modelo 2 dimensiones
- `[[project-paveros-pilar-ia-observabilidad]]` — IA habla con cúpula
- `[[feedback-ia-ubicua-aprendiendo]]` — IA presente en todas las acciones BD
- `2026-05-20_consulta_cajas_nexus_cupulas.md` — distribución 38 cajas vs 2 cúpulas

## Mini-dictamen Concilio (sobre el GAP detectado)

- 🧠 **Arquitecto BD**: trigger `tr_company_auto_cupulas` con CATCH vacío es **antipatron**. Fix: log del error o RAISERROR. Crear V395 para añadir las 4 cúpulas faltantes + jerarquía fractal.
- 🔐 **CISO**: si JWT lleva `cupula_scope_id` y RLS lo usa, las cúpulas faltantes pueden bloquear acceso o, peor, bypassear filtros. Auditar urgente.
- 🧾 **CFO**: definir si las cúpulas son ENTIDAD operativa real o sólo SEMÁNTICA. Si operativa: V395. Si semántica: eliminar `cupula_scope_id` de boxes.
- 📚 **DPO**: el `cupula_audit_log` es legalmente vinculante (hash chain). Sin cúpulas reales, la trazabilidad legal de las acciones no tiene contenedor.
- 🤖 **CIO/IA**: la IA ubicua necesita la cúpula para contextualizar mensajes. Sin cúpula = IA sin scope = mensajes sin tenant.
