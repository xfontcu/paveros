# Propuesta fix DRY corpus security ↔ Normas/ SSoT

**Origen**: Sonnet CC2 expansión corpus security 2026-06-03 detectó duplicación parcial.
**Estado**: PROPOSED · pendiente Director firma + edit código.

## 1. Situación actual

Sonnet CC2 copió 14 normas constitucionales de `F:\PaverOS\GrupoPaver\Normas\<categoría>/` a `F:\PaverOS\GrupoPaver\llm-32b\conocimiento-hub\security\02-normas\from-<categoría>/` para que estén accesibles al modelo `paverbd-security:8b`.

Resultado: las 14 normas tienen DOS copias:
- Original SSoT en `Normas/`
- Espejo en corpus security `from-XX/`

Esto viola parcialmente la norma DRY constitucional (`Normas/01-Filesystem-y-Datos/dry_constitucional_no_duplicar.md`).

## 2. Causa raíz

`rag_pipeline.py` línea 44-47 define qué corpus se indexa:

```python
CORPUS_ADICIONALES: list[Path] = [
    Path(r"F:\PaverOS\GrupoPaver\llm-32b\conocimiento-hub\security"),
    Path(r"F:\PaverOS\GrupoPaver\docs\adr"),
]
```

No incluye `Normas/`. Por eso CC2 tuvo que duplicar para que el modelo security las accediera.

## 3. Fix propuesto (1 línea de código)

```python
CORPUS_ADICIONALES: list[Path] = [
    Path(r"F:\PaverOS\GrupoPaver\llm-32b\conocimiento-hub\security"),
    Path(r"F:\PaverOS\GrupoPaver\docs\adr"),
    Path(r"F:\PaverOS\GrupoPaver\Normas"),  # NUEVO - SSoT normas constitucionales
]
```

Tras este cambio:
1. Re-ejecutar pipeline RAG → indexará automáticamente `Normas/` desde SSoT.
2. Mover los 14 archivos `02-normas/from-XX/` a `obsoleto/2026-06-XX-dry-cleanup-corpus-security-normas/`.
3. DRY restaurado: una sola copia físíca de cada norma.

## 4. Alternativa (status quo)

Mantener el path-mirror `from-XX/` actual si Director prefiere:
- Aislamiento operativo: el corpus security tiene **todo** lo que necesita en una ubicación (no depende de `Normas/`).
- Si `Normas/` se reorganiza, el corpus security no se ve afectado.
- Coste: las normas se actualizan en SSoT → hay que copiar manualmente al corpus o usar un hook git.

## 5. Decisión recomendada

**Aplicar Fix** (opción 1) — porque:
- DRY es constitucional (norma de máxima prioridad).
- Re-index es idempotente (mod_time + UNIQUE constraint SQLite).
- 1 línea de código + cleanup 14 archivos = bajo riesgo.

## 6. Otros riesgos detectados por CC2

### Riesgo 6a — `01-adrs/` duplica `docs/adr/`

Hay 7 ADRs en `01-adrs/` que duplican `docs/adr/` (ya en CORPUS_ADICIONALES). Mover a `obsoleto/`.

### Riesgo 6b — Categorías vacías `04-iocs/` + `07-cosign-keys/`

Estructura preparada con README pero sin contenido operativo. Esperan ramp-up (acceso `.secrets/cosign/` requiere Director).

## 7. Plan ejecución (post Director autoriza)

1. Editar `Paver\Ingenieria\llm\rag_pipeline.py` línea 47 — añadir `Normas/`.
2. Mover `01-adrs/` y `02-normas/from-XX/` a `obsoleto/2026-06-XX-dry-cleanup-corpus-security/`.
3. Re-ejecutar `python rag_pipeline.py --index --stats`.
4. Smoke test: `python rag_pipeline.py --query "verificar todo nunca inventar"` → debe retornar el documento de Normas/SSoT, no de la copia.
5. Documentar en audit `2026-06-XX-dry-cleanup-corpus-security-aplicado.md`.

## 8. Concilio firmas 4-0

| Rol | Firma |
|---|---|
| 1 Arquitecto BD | ✅ (DRY constitucional) |
| 4 DevOps | ✅ (1 línea de código, bajo riesgo) |
| 19 QA | ✅ (re-index idempotente) |
| 38 ISO 25010 | ✅ (mantenibilidad mejorada) |

## 9. Referencias

- `Normas/01-Filesystem-y-Datos/dry_constitucional_no_duplicar.md`
- `Normas/04-Seguridad-Compliance/claude_code_sin_admin_separation_of_duties.md` — Claude no edita código sin autorización
- Sonnet CC2 reporte 2026-06-03 (riesgo #2)
- `Paver\Ingenieria\llm\rag_pipeline.py` línea 44-47
