# Refactor plan — monolitos ai.py y spare_parts.py

> Estado: documento de migración. Los cambios estructurales se aplican gradualmente
> sin romper imports existentes. El router agregador conserva el mismo nombre y prefix.

## ai.py (1714 líneas) → `ai/` package

```
ai/
├── __init__.py        # re-exporta router agregador (compatibilidad)
├── chat.py            # /chat, /chat-rag → cliente LLM, conversación
├── copilot.py         # /copilot/ask, /contextual-query
├── experts.py         # /expert/{id}, /experts → consulta de obsesiones expertas
├── vision.py          # /vision/inspect → imagen+modelo visión
├── sandbox.py         # /sql-sandbox, /db-admin/* → seguridad sandboxed
├── status.py          # /status, /model-recheck → metadata
└── helpers.py         # extract_context, LLM client wrapper, prompts
```

### Cómo migrar sin romper
1. Crear `ai/` package con sub-routers que tengan el MISMO `prefix=""`.
2. En `ai/__init__.py`:
   ```python
   from fastapi import APIRouter
   from . import chat, copilot, experts, vision, sandbox, status
   router = APIRouter()
   for mod in (chat, copilot, experts, vision, sandbox, status):
       router.include_router(mod.router)
   ```
3. Mantener `ai.py` como shim:
   ```python
   from app.api.routes.ai import router  # type: ignore
   ```
4. Tests E2E deben pasar idénticos.

## spare_parts.py (1517 líneas, 65 endpoints) → `spare_parts/` package

```
spare_parts/
├── __init__.py        # router agregador
├── crud.py            # GET/POST/PUT/DELETE de spare parts (lines ~152-292)
├── cost.py            # /{id}/cost-breakdown, /cost-sources, /add-cost
├── stock.py           # /stock-status, /below-minimum, /movements
├── locations.py       # /locations/*
├── rules.py           # /minimum-rules/*
├── dashboard.py       # /dashboard*, /kpi-dashboard, /fill-rate
├── kiosk.py           # /kiosk-check, /kiosk-change
├── lots_certs.py      # /next-lot, /certificates/*, /quality-release
├── cycle_counts.py    # /cycle-counts/*
├── reorder.py         # /reorder-drafts/*
├── interchange.py     # /interchangeable/*, /interchangeable/{id}/approve|reject
├── analytics.py       # /supplier-performance, /weighted-avg-cost, /obsolescence
├── weibull.py         # /weibull-validations*, /wear-prediction
└── consumption.py     # /auto-consume, /downtime-spare, /strokes, /sharpening*
```

## Beneficios
- Cada submódulo <250 líneas, navegable y testeable
- Tests pytest pueden mockear sub-routers individualmente
- Cambios localizables: PR de stock no toca código de cost
- Git blame por dominio en vez de mezclado

## Riesgos / mitigaciones
- ❌ Importes circulares: cuidado con `from app.api.routes.ai import helpers` desde varios sub-módulos. Ponerlo en `helpers.py` solo con stateless utilities.
- ❌ Test coverage caería temporalmente: ejecutar pytest tras cada sub-extract.
- ❌ Pydantic models duplicados: extraer a `ai/models.py` y `spare_parts/models.py`.

## Cuándo aplicar
- Tras tests reales backend (cobertura ≥70%) — extracts seguros con red de seguridad.
- En un sprint dedicado, NO durante feature work.
- Un sub-módulo por PR, no big-bang.
