---
name: feedback-verificar-esquema-bd-antes-sql
description: "Norma operativa 2026-05-17: antes de enviar brief Sonnet con SQL sobre tablas PaverBD heredadas, verificar esquema real (PK + columnas + tipos) por sqlcmd e incluir en brief"
metadata: 
  node_type: memory
  type: feedback
  originSessionId: c847b650-ff5a-412b-b1e4-c1f85a57355b
---

# Norma: verificar esquema BD real ANTES de brief Sonnet con SQL

**Origen**: iteración V002 PaverOS Sprint 1.2 falló (2026-05-17) porque Sonnet asumió nombres de columnas que NO existían:
- PK asumida `instance_id`, real `id`
- Columna asumida `barcode`, real `barcode_id`
- Asumió que `minimum_safe_length_mm` existía, NO existía (había que añadirla)

Resultado: V002 UP ejecutó pero el trigger TR_component_instances_paveros_audit referenció 4 columnas inválidas → errores 207 SQL Server. ALTER TABLE no añadió las columnas PaverOS. Tuve que limpiar triggers + relanzar Sonnet con esquema verificado.

## Regla

**Antes de enviar brief Sonnet/Haiku con SQL que toque tablas PaverBD heredadas**:

1. **Ejecutar consulta sqlcmd de inspección esquema**:
   ```sql
   SELECT name AS col, system_type_id, is_nullable
   FROM sys.columns 
   WHERE object_id = OBJECT_ID('schema.tabla') 
   ORDER BY column_id;
   ```

2. **Verificar nombre PK exacto**:
   ```sql
   SELECT kc.name AS pk_name, c.name AS pk_column
   FROM sys.key_constraints kc
   JOIN sys.index_columns ic ON kc.parent_object_id=ic.object_id AND kc.unique_index_id=ic.index_id
   JOIN sys.columns c ON ic.object_id=c.object_id AND ic.column_id=c.column_id
   WHERE kc.parent_object_id=OBJECT_ID('schema.tabla') AND kc.type='PK';
   ```

3. **Incluir el listado real en el brief Sonnet** (no dejar que adivine)

4. **Marcar explícitamente**:
   - Qué columnas YA EXISTEN (NO crear con CREATE)
   - Qué columnas FALTAN y hay que añadir (ALTER ADD)
   - Qué constraints están vinculados a la PK real

## Why

- Sonnet ejecuta brief tal cual. Si brief asume nombres, Sonnet escribe SQL con esos nombres → error 207 al ejecutar
- BD real PaverBD es heredada (~226 migraciones) con convenciones evolutivas: a veces PK es `id`, otras `nombre_id`, otras UNIQUEIDENTIFIER, otras INT
- No hay catálogo único: hay que inspeccionar tabla por tabla
- Coste: 30 seg query SQL evita 10-30 min iteración corregir + re-ejecutar

## How to apply en siguientes sprints

### Sprint 1.3 — antes brief Sonnet:
```bash
sqlcmd -S . -d PaverBD_STAGING -E -h-1 -W -Q "SELECT name, system_type_id, is_nullable FROM sys.columns WHERE object_id=OBJECT_ID('quality.certificates') ORDER BY column_id"
```
Incluir resultado en brief.

### Sprint 1.4 — antes brief Sonnet:
Verificar `maintenance.spare_part_minimum_stock` esquema real.

### Sprint 1.5 — antes brief Sonnet:
Verificar `nexus.companies` PK (¿es `id` o `company_id`?) — FK crítica para `master.manufacturers.company_id` y `master.inter_company_loans`.

### Sprint 1.6 — antes brief Sonnet:
Verificar `master.normalized_components` + `engineering.products` esquema.

### Sprint 1.7 — antes brief Sonnet:
Verificar TODAS las tablas operativas que usarán `tr_block_if_master_missing`.

## Integración con normas existentes

- Refuerza [[feedback-explorar-corpus-existente]] (barrido obligatorio)
- Refuerza [[feedback-protocolo-barrido-obligatorio]] (5 fases)
- Refuerza [[reference-reglas-sistema-paver]] ("NUNCA inventar datos no verificados")
- Coherente con [[feedback-perfection-paveros]] (perfección > velocidad)

Ver también [[feedback-explorar-corpus-existente]], [[feedback-protocolo-barrido-obligatorio]].
