---
name: feedback-protocolo-barrido-obligatorio
description: Protocolo OBLIGATORIO de barrido BD antes de proponer cualquier tabla/schema nuevo — establecido tras 3 reincidencias 2026-05-15/16
metadata: 
  node_type: memory
  type: feedback
  originSessionId: c847b650-ff5a-412b-b1e4-c1f85a57355b
---

**Origen:** 3 reincidencias en 24h (2026-05-15 ADR-003 / 2026-05-16 Pilar IA-Observabilidad / 2026-05-16 Caso Layout+Planos cliente). La norma [[feedback-explorar-corpus-existente]] no es suficiente — necesita protocolo operativo concreto.

## Regla

**Antes de proponer cualquier tabla, schema, o columna nueva, EJECUTAR el barrido de 5 fases**. Sin barrido completo, NO redactar propuesta.

**Why**: 3 veces en 24h propuse crear tablas que ya existían con nombres distintos. Cada vez perdí tiempo del Director + casi caí en redundancia tipo ADR-003. El patrón es sistémico y caro.

**How to apply**: cuando el Director pida funcionalidad nueva o el Concilio proponga arquitectura, **PRIMERA acción es lanzar agente exploratorio con este barrido**. NO empezar a escribir propuesta hasta que el agente termine.

## Protocolo de 5 fases (cumplir TODAS antes de proponer)

### Fase 1 — Inventario schemas
```sql
SELECT name FROM sys.schemas WHERE schema_id > 4 AND name NOT IN ('dbo','sys','INFORMATION_SCHEMA','guest')
ORDER BY name;
```

### Fase 2 — Barrido por dominio del concepto
Para CADA palabra clave del dominio que voy a proponer (ej: "RFQ", "cotización", "presupuesto", "plano", "drawing", "version", "revision"):

```sql
SELECT s.name AS schema_name, t.name AS table_name
FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id
WHERE t.name LIKE '%KEYWORD%' OR t.name LIKE '%SYNONYM1%' OR t.name LIKE '%SYNONYM2%';
```

**Sinónimos en español + inglés + catalán + abreviaturas**:
- audit → `audit`, `log`, `change`, `event`, `history`, `journal`, `tracking`, `trail`, `bitacora`
- proposal → `proposal`, `propuesta`, `suggestion`, `recommendation`, `action`
- RFQ → `rfq`, `quotation`, `cotizacion`, `oferta`, `quote`, `request`
- drawing → `drawing`, `plano`, `plan`, `blueprint`, `cad`, `step`, `version`, `revision`
- calibration → `calibration`, `calibracion`, `metrology`, `metrologia`, `msa`, `gauge`, `fixture`

### Fase 3 — Barrido por columnas
```sql
SELECT s.name, t.name AS tabla, c.name AS columna, ty.name AS tipo
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
JOIN sys.schemas s ON t.schema_id = s.schema_id
JOIN sys.types ty ON c.user_type_id = ty.user_type_id
WHERE c.name LIKE '%KEYWORD%';
```

### Fase 4 — Stored procedures + functions + views por dominio
```sql
SELECT s.name AS schema_name, o.name, o.type_desc
FROM sys.objects o JOIN sys.schemas s ON o.schema_id = s.schema_id
WHERE o.type IN ('P','FN','TF','IF','V')
AND (o.name LIKE '%KEYWORD%' OR EXISTS (SELECT 1 FROM sys.sql_modules m WHERE m.object_id = o.object_id AND m.definition LIKE '%KEYWORD%'));
```

### Fase 5 — Migraciones SQL
Buscar en `F:\PaverBD\production\database\` archivos `.sql` por keywords del dominio:
- Listar todos los archivos `.sql` con número de migración
- Para cada keyword, grep en contenido
- Identificar migraciones que crearon tablas del dominio

## Checklist mental antes de proponer

- [ ] ¿Lanzé agente con barrido 5 fases? Si no → LANZAR AHORA
- [ ] ¿He inventariado schemas existentes? 
- [ ] ¿He buscado el concepto con 5+ sinónimos?
- [ ] ¿He revisado columnas, no solo tablas?
- [ ] ¿He revisado procedures/functions/views, no solo tablas?
- [ ] ¿He listado migraciones del dominio?
- [ ] ¿Pude responder "qué EXISTE ya" antes de "qué FALTA"?

**Si una sola casilla está sin marcar → STOP. Lanzar agente exploratorio antes de proponer.**

## Anti-patrones a evitar

1. **"El Director pide X. Conozco arquitecturas para X. Propongo Y, Z, W."** ← reinventas
2. **"Busco por nombre exacto que asumo (ej: `proposals`)"** ← ignoras sinónimos (`action_proposals` lo evita)
3. **"Si no aparece en CLAUDE.md o memoria, no existe"** ← CLAUDE.md está desactualizado 1+ mes, memoria no cubre todo
4. **"Schema `ai` no se ha mencionado, no existe schema `ai`"** ← falsa inferencia, hay 29 tablas

## Patrón correcto

> "El Director pide X. Mi PRIMERA acción es: agente exploratorio con barrido 5 fases sobre X. Cuando reporte, redacto delta entre lo existente y lo necesario. Solo entonces propongo arquitectura — siempre como EXTENSIÓN de lo existente, no como creación desde cero."

## Trazabilidad de reincidencias

| Fecha | Caso | Reinventaba | Realidad |
|---|---|---|---|
| 2026-05-15 | ADR-003 | `audit.audit_ledger` rediseño | `nexus.change_log` ya canónica desde 2026-03-20 |
| 2026-05-16 | Pilar IA-Observabilidad | Schema `ai` desde cero (5 capas) | Schema `ai` con 29 tablas + Service Broker activo + 14 tablas evento + 52 triggers |
| 2026-05-16 | Caso Layout+Planos cliente | 12 tablas nuevas | 8 ya existen: `commercial.dna_match_*`, `engineering.product_versions`, `commercial.quotations.won_lost_*`, etc. |

Ver también [[feedback-explorar-corpus-existente]] (norma origen) y [[normas-oro-paveros]].
