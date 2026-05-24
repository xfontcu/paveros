---
type: knowledge_base
category: ingenieria
subcategory: organizativo
quality_score: 5
human_validated: true
date: 2026-05-16
session: c847b650-ff5a-412b-b1e4-c1f85a57355b
director_quote: "el departamento de ingenieria es común para las tres [empresas], el resto de departamentos son de cada empresa"
related: [[README]], [[07_ia_local_aplicada]], [[08_gaps_bd_ingenieria]]
---

# Modelo organizativo — Ingeniería compartida

## Estructura organizativa de PaverOS

### Empresas operativas (3)

| Empresa | Código | Rol |
|---|---|---|
| **Páver** | 20 | Empresa origen + matriz |
| **Relem** | 30 | Segunda empresa operativa |
| **Fontime** | 40 | Tercera empresa operativa |

### Grupo Páver (1)

| Entidad | Código | Rol |
|---|---|---|
| **Grupo Páver** | 10 | Holding / consolidación |

### Asimetría departamental

| Departamento | Páver | Relem | Fontime | Compartido |
|---|---|---|---|---|
| **Ingeniería** | — | — | — | ✅ **ÚNICO COMÚN** |
| Mantenimiento | ✅ propio | ✅ propio | ✅ propio | — |
| Producción | ✅ propio | ✅ propio | ✅ propio | — |
| Calidad | ✅ propio | ✅ propio | ✅ propio | — |
| Comercial | ✅ propio | ✅ propio | ✅ propio | — |
| Compras | ✅ propio | ✅ propio | ✅ propio | — |
| RRHH | ✅ propio | ✅ propio | ✅ propio | — |
| Logística | ✅ propio | ✅ propio | ✅ propio | — |

## Por qué Ingeniería es compartida (razonamiento)

1. **Coste**: ingeniero senior CAD + estampación cuesta caro. Compartirlo entre 3 empresas optimiza ROI.
2. **Especialización**: estampación es conocimiento técnico altamente especializado — concentrar talento.
3. **Estándares**: una sola Ingeniería garantiza coherencia de especificaciones (MDCT, materiales, normalizados).
4. **Cliente OEM percibe a Grupo**: cliente típico (automoción) trata con "Grupo Páver" no con empresa concreta — la oferta técnica viene de Ingeniería única.
5. **Histórico**: Páver nació primero con Ingeniería propia → Relem y Fontime se incorporaron al Grupo y heredaron la Ingeniería existente en vez de crear propia.

## Implicaciones para BD (RLS asimétrico)

El modelo RLS estándar "1 fila = 1 company_id" **NO funciona** para Ingeniería. Hay 4 modelos posibles:

### Modelo A — Grupo como pseudo-empresa
- Ingeniería usa `company_id = 10` (Grupo Páver)
- Cada empresa operativa tiene vista de "su company + Grupo (10)"
- **Pro**: simple, usa infra RLS existente
- **Contra**: mezcla Grupo (holding) con Ingeniería (departamento) — conceptualmente sucio

### Modelo B — Flag is_shared
- Tablas Ingeniería: añadir `is_shared BIT DEFAULT 1`
- RLS policy: WHERE company_id = SESSION_CONTEXT('company_id') OR is_shared = 1
- **Pro**: explícito, fácil entender
- **Contra**: requiere refactor RLS policy en cada tabla Ingeniería

### Modelo C — Tablas sin company_id (entidades globales)
- Tablas Ingeniería sin columna `company_id`
- RLS no aplica → cualquier company las lee
- **Pro**: máxima limpieza conceptual
- **Contra**: rompe el patrón uniforme RLS (auditoría puede flagearlo)

### Modelo D — Tabla puente N:N
- Tabla puente `engineering_asset_company_access` con (asset_id, company_id)
- Cada componente/troquel/diseño tiene acceso explícito por empresa
- **Pro**: máximo control granular (ej: troquel X solo accesible para Páver y Relem, no Fontime)
- **Contra**: complejo, más JOINs, mayor sobrecarga

## Recomendación Concilio (dictamen 2026-05-16)

**Modelo B (flag is_shared)** para tablas con company_id existente, **Modelo C (sin company_id)** para nuevas tablas Ingeniería puramente compartidas.

Razón: Modelo B es retro-compatible (no rompe RLS existente), Modelo C es más limpio para nuevas tablas.

**Modelo D** se reserva para casos especiales (ej: troquel desarrollado para cliente exclusivo de una empresa).

## Implicaciones auditoría

Cuando un ingeniero actúa, el audit debe registrar:

- `actor_user_id` — usuario individual
- `actor_department` — "ingenieria"
- `actor_company_id` — **NULL o = 10 (Grupo)** porque no pertenece a empresa específica
- `affected_company_ids` — array de empresas afectadas (potencialmente las 3)

Cuando alguien de Páver usa un componente diseñado por Ingeniería, el audit registra:

- `actor_company_id = 20` (Páver, quien actúa)
- `linked_design_actor_department = "ingenieria"` (de donde viene el diseño)
- `linked_design_actor_id = <ingeniero original>`

Esto garantiza trazabilidad cross-empresa para auditoría IATF.

## Disparadores del workflow de recambios (5 activos hoy)

Estos disparadores pueden venir de Ingeniería compartida o de Mantenimiento propio de cada empresa:

1. **Mantenedor detecta fallo** (reactivo) ← Mantenimiento de empresa X
2. **Alarma automática máquina/IoT** ← IoT planta de empresa X
3. **Orden de producción** ← Producción de empresa X
4. **Calendario preventivo** (golpes acumulados prensa) ← Mantenimiento de empresa X
5. **Modelo predictivo IA** ← Ingeniería (compartida) o Mantenimiento (PENDIENTE confirmar con Director)

**Disparadores NO activos hoy** (descartados): auditoría calidad, auditoría troquel programada, solicitud comercial, stock mínimo automático.

## Datos BD relevantes (estado actual)

- `master.users.department_id` — verificar si "ingenieria" tiene `company_id` específico o NULL
- `nexus.companies` — debe tener fila `id=10 name='Grupo Páver'`
- `security.rls_policy_by_company` — verificar si tiene política especial para Ingeniería
- PENDIENTE auditar: ¿asimetría ya está modelada o todo usa company_id estándar?

## Casos de uso IA (Modelo organizativo)

### Caso uso 1 — Detección violación RLS
IA local observa cada query y detecta:
- Usuario de Mantenimiento Páver intenta leer tabla Ingeniería con company_id=Relem → ¿legítimo (Ingeniería compartida) o intento intrusión?
- Stack: trigger AFTER en cada query + worker async + reglas

### Caso uso 2 — Comparación cross-empresa
IA detecta divergencias entre cómo las 3 empresas usan componentes diseñados por Ingeniería:
- Páver consume 100u/mes de componente X, Relem consume 50u/mes, Fontime consume 200u/mes
- → ¿oportunidad homologación, deuda mantenimiento, o uso correcto distinto?
- Stack: queries periódicas + `ai.causal_patterns` + bandeja Concilio

Ver también [[01_oficina_tecnica]], [[06_workflow_lista_recambios]], [[08_gaps_bd_ingenieria]].
