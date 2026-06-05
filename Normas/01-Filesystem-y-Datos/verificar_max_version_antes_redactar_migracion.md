# Verificar MAX(version) antes de redactar nueva migración

**Origen**: Sonnets paralelos 2026-06-02, race V666-V676.
**Estado**: PERMANENTE.

## Regla

Antes de redactar `Vxxx_<descripcion>.sql`, **siempre** ejecutar:

```sql
SELECT MAX(CAST(version AS INT)) FROM dbo.migration_history WHERE TRY_CAST(version AS INT) IS NOT NULL;
```

+ verificar también disco:

```powershell
Get-ChildItem F:\PaverOS\GrupoPaver\core\database\migrations\V*.sql | Sort-Object Name | Select -Last 5
```

`Próximo libre = max(BD, disco) + 1`.

## Por qué

- **Carrera entre Sonnets paralelos**: 6+ agentes aplicando migraciones simultáneas → colisiones de número.
- **Colisiones archivo disco**: dos Sonnets pueden tomar el mismo Vxxx antes de aplicar.
- **UNIQUE constraint** `uq_migration_version` en `migration_history`.
- **Rename incompleto**: si tomo Vxxx hardcoded + después renombro archivo, el INSERT puede quedar con `'xxx'` legacy.

## Procedimiento canónico

1. **Lectura BD**: `SELECT MAX(CAST(version AS INT)) ...`
2. **Lectura disco**: `Glob V*.sql | Sort-Object Name | Select -Last 5`
3. **Próximo libre** = `max(disco, BD) + 1`
4. Redactar `Vxxx_descripcion.sql` con `xxx` exacto en TODO el contenido (header + migration_history INSERT)
5. **Lock optimista**: INSERT `migration_history` tiene UNIQUE en `version` — si dos Sonnets toman mismo xxx, sólo uno tiene éxito; el otro reintenta con xxx+1
6. **Post-apply**: `SELECT version FROM migration_history WHERE version = '<xxx>'` retorna fila

## Caso documentado 2026-06-02

Sesión autónoma Director "BD perfecta" con 9 Sonnets paralelos creó carrera entre 17:00-17:30:

- V666 tomada por Sonnet R (fix 5 INV post-V662)
- V667 creada por 2 Sonnets simultáneos (outbox + sensitive) → rename
- V668 ya tomada por Sonnet R (fix sp_upsert_invariant) → rename
- V669 colisión V670 redundante → rename → V671 obsoleto
- V673 colisión Sonnet W fix-codes vs Sonnet X performance-indices → rename V675
- 39 entradas anómalas legacy en `migration_history` eliminadas (housekeeping)

Resultado final: 15 migraciones aplicadas V661-V675 (sin V671) en orden secuencial limpio.

Y mi V676 propio (Sprint 1.B Auth) colisionó con V676 de Sonnet R → renombré a V678 tras verificar MAX=677.

## Aplica especialmente cuando

- ≥3 Sonnets paralelos crean migraciones
- Trabajo autónomo Director con carta blanca
- Sesiones tarde-noche con múltiples descubrimientos de bugs pre-existentes

## Referencias

- `00-Forma-de-Trabajar/team_model.md`
- `00-Forma-de-Trabajar/maxima_bd_perfecta.md`
- `00-Forma-de-Trabajar/verificar_todo_nunca_inventar.md`
- `00-Forma-de-Trabajar/cero_parches.md`
- `audits/2026-06-02-bd-perfecta-cierre-autonomo-V661-V666.md`
