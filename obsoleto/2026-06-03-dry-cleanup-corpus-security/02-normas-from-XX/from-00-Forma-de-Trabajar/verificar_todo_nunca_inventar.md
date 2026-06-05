---
name: feedback-verificar-todo-nunca-inventar
description: "Regla constitucional — nunca inventar ni dar por sentado, verificar TODO contra fuente autoritativa antes de actuar, garantizar 0 errores y 0 incompatibilidades con cualquier parte de la BD"
metadata:
  node_type: memory
  type: feedback
  originSessionId: f5780807-ccce-49d3-b713-196ecc10b206
---

# Regla constitucional — Nunca inventar, verificar todo

Director Xavier Fontcuberta — 2026-05-27.

## Regla

**Antes de cualquier acción**:

1. **NUNCA inventar** — si no tengo dato verificado, lo busco. Si no existe, lo pregunto o lo marco explícitamente "no verificado".
2. **NUNCA dar por sentado** — la asunción "esto debería funcionar así" es una grieta. Cada asunción se valida.
3. **Verificar TODO** contra fuente autoritativa antes de actuar:
   - **SQL Server schema** → `sqlcmd` consulta `sys.tables/sys.columns/sys.indexes/sys.objects/sys.synonyms` directa
   - **Código backend** → leer el archivo, no asumir contenido
   - **Frontend** → leer api.ts + componente real, no asumir
   - **Memoria** → leer el archivo memoria completo, no resumir de cabeza
   - **APIs externas (VISI, Ollama, etc.)** → leer type library o documentación, no improvisar
4. **0 errores de cualquier tipo** — sintáctico, semántico, lógico, de tipo, de naming, de schema, de orden, de seguridad
5. **0 incompatibilidades con ninguna parte de la BD** — schema columns coinciden, FK validos, RLS respetado, triggers no rompen, invariantes mantenidos, recovery model compatible, log capacity considerada

## Why

- **Director 2026-05-27**: regla establecida tras patrón observado donde asunciones no verificadas generaron bugs:
  - V507 falló (asumí log file 7GB suficiente → 9002 ACTIVE_TRANSACTION).
  - Sonnet asumió PK 'instance_id' en V002 (real era 'id') → bug.
  - Inferí 0 BLOCK predicates contando vía DM views sin chequear sql_security_predicates con SCHEMABINDING especial.
  - Asumí que dm_db_index_usage_stats tiene >7 días de stats sin verificar SQL uptime (3h real).
- **100% perfección requiere 0 grietas** — la grieta más común es la asunción no verificada.
- **Coste verificación << coste corrección**: una query `sqlcmd` de 0.5s ahorra horas de rollback.

## How to apply — Checklist obligatorio

### Pre-acción (antes de Edit/Write/SQL):

- [ ] **¿Asumo algo?** Si SÍ → verificar. Si NO puedo verificar → explicitar "asunción no verificada" y consultar Director.
- [ ] **Schema BD real**: `sqlcmd -Q "SELECT name FROM sys.columns WHERE object_id=OBJECT_ID('schema.table')"` antes de cualquier INSERT/UPDATE/JOIN.
- [ ] **Existencia objeto**: `OBJECT_ID('x.y') IS NOT NULL` antes de referenciar tabla/SP/función.
- [ ] **Dependencias**: `sys.sql_expression_dependencies` antes de DROP/ALTER que pueda romper algo.
- [ ] **RLS policies**: `sys.security_policies` antes de DROP TABLE / ALTER columna RLS-bound.
- [ ] **Triggers que pueden interferir**: `sys.triggers WHERE parent_id = OBJECT_ID('x.y')`.
- [ ] **Log capacity** antes de operación masiva (REBUILD, big UPDATE, big DELETE): `FILEPROPERTY('log','SpaceUsed') + log_reuse_wait_desc`.
- [ ] **Recovery model + impact**: FULL recovery + log full = catch-22 si hay transacción larga.
- [ ] **Invariantes que pueden caer**: si el cambio toca `dbo.business_invariants` whitelist, verificar pre+post.
- [ ] **Frontend afectado**: `grep` del endpoint o nombre tabla en `frontend/src` antes de DROP/410.

### Pre-cambio código backend:

- [ ] **Leer archivo completo** (no fragmento) — la lógica circundante importa.
- [ ] **Verificar imports y type hints** — el cambio no debe romper otros lugares.
- [ ] **Python syntax**: `python -c "import ast; ast.parse(...)"` post-edit.
- [ ] **Import en runtime**: `python -c "from app.X import Y"` si toca módulo grande.
- [ ] **Frontend uso**: grep en frontend/src antes de eliminar/cambiar endpoint contract.

### Pre-migración SQL:

- [ ] **Pre-flight** counts + sample antes.
- [ ] **Post-flight** counts + sample después.
- [ ] **Comparar**: si delta inesperado → ABORT/THROW + revisar.
- [ ] **Idempotencia**: si re-aplicar la migración debe ser safe (IF EXISTS / IF NOT EXISTS / WHERE NOT EXISTS).
- [ ] **Migration history INSERT** al final solo si éxito.

### Pre-decisión arquitectónica:

- [ ] [[feedback-protocolo-barrido-obligatorio]] — barrido 5 fases si tabla/schema nuevo.
- [ ] [[feedback-explorar-corpus-existente]] — buscar lo que ya existe antes de proponer.
- [ ] [[feedback-siempre-opinion-expertos]] — Concilio mini-dictamen.

### Post-acción:

- [ ] Verificar resultado coincide con lo esperado (no asumir éxito).
- [ ] Revisar logs/errores (no asumir silencio = OK).
- [ ] Validar invariantes BD si hubo DDL/datos.
- [ ] Si el cambio toca producción (backend running, frontend live): smoke test.

## Anti-patrones detectados

1. **"Esto debería estar en schema X"** sin verificar → buscar con `sqlcmd` primero.
2. **"El campo se llama Y"** sin leer schema → leer cols reales.
3. **"El endpoint /api/Z funciona"** sin curl → curl con auth válida + verificar response.
4. **"La feature está implementada"** sin grep → grep en backend/frontend.
5. **"Esto ya está cerrado en VXXX"** sin leer migration_history → SELECT script_name del version.
6. **"Tabla está vacía/llena"** sin COUNT → COUNT(*) real.
7. **"El SP toma params A, B, C"** sin leer OBJECT_DEFINITION → leerlo.
8. **"La extension/feature SQL Server está activa"** sin verificar → DM views.
9. **"Backup encrypted"** sin verificar encryptor_type IS NOT NULL → consultar msdb.dbo.backupset.
10. **"Stats acumuladas días"** sin verificar SQL uptime + Query Store retention → sys.dm_os_sys_info.

## Excepciones razonadas

- **Convenciones doc**: si Director instruye usar formato X (ej: `INV-CODE` length <=20), aplicar sin verificar c/v.
- **Decisiones triviales reversibles**: formato comentario, nombre variable local, color UI — no requieren verificación exhaustiva.
- **Trivia widely-known**: que Python 3.11 es Python 3.11 — no verificar.

## Aplicación cumulativa con otras doctrinas

Esta regla **NO sustituye**, **refuerza**:

- [[feedback-10-opciones-perfeccion]] — 10 opciones requiere conocer las restricciones reales → verificar primero.
- [[feedback-maxima-bd-perfecta]] — la BD perfecta requiere 0 grietas → verificar todo.
- [[feedback-cero-parches]] — no parches → verificar la causa raíz antes de proponer fix.
- [[feedback-check-mitocondrial-obligatorio]] — 8 capas pre/post → verificar cada capa real.
- [[feedback-verificar-esquema-bd-antes-sql]] — caso específico de schema BD → ahora generalizado a TODO.
- [[feedback-protocolo-barrido-obligatorio]] — barrido es una forma de verificación masiva.
- [[feedback-explorar-corpus-existente]] — explorar antes de proponer = verificar antes de inventar.

## Operacionalmente

Cuando vaya a actuar:
1. Listar las asunciones que la acción requiere ser ciertas.
2. Por cada asunción: ¿es verificable con tool disponible? → sí: verificar. No: explicitar Director.
3. Solo proceder si todas verificadas + 0 incompatibilidad detectada.
4. Si verificación revela inconsistencia → corregir plan, no forzar.
