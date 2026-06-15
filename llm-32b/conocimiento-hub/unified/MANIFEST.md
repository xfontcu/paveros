# MANIFEST - Corpus paverbd-unified:72b (dominio unified)

**Generado**: 2026-06-12
**Autor**: Claude Code (Fable 5) bajo Director Xavier Fontcuberta
**Propósito**: herencia de conocimiento para el modelo MASTER del Hub (obsesión experto 47: "La IA local hereda TODO")

## Inventario

### 01-estado-canonico/
- `ESTADO_CANONICO_2026_06_11.md` — REV 2, único doc de estado válido (suite mitocondrial 36/36 ×2, migraciones V748-V765, métricas verificadas, pendientes Xavier)

### 02-decisiones-adr/
- `ADR_2026_06_11_DECISIONES_PANEL_47_EXPERTOS.md` — unanimidad 47/47 en D1-D5 + E1-E5, doctrina transversal, estado de implementación

### 03-pgo-bd-export/
- `PGO_47_EXPERTOS_3_PILARES_BD_EXPORT.md` — exportado DIRECTAMENTE de master.pgo_pillars + master.pgo_expert_obsessions (V764). BD = verdad. Regenerable con la query del header.

### 04-arquitectura-enjambre/
- `ARQUITECTURA_ENJAMBRE_RESUMEN_72B.md` — quién es el 72b, topología M4, 5 Reglas de Oro, seguridad piramidal, identidades V766, trampas conocidas

## Política DRY (igual que dominio security)

- Los ADRs completos viven en `docs/adr/` — el rag_pipeline los lee directamente; aquí solo el ADR del panel (no existe en docs/adr) y resúmenes.
- Las biblias V27 firmadas viven en `../security/02-biblias-firmadas/` — no se duplican.
- La memoria de sesiones vive en la memoria de Claude Code (`~/.claude/projects/F--/memory/`) — transferida vía estos exports.

## Regeneración

El export PGO se regenera tras cualquier cambio en las tablas pgo_* con el sqlcmd documentado en su cabecera. El estado canónico se reemplaza con cada REV. Mantener este MANIFEST al día (obsesión experto 46: "Biblias Vivas").
