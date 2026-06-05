---
name: pydantic-future-annotations-rompe-fastapi
description: "NUNCA usar `from __future__ import annotations` en archivos con BaseModel de FastAPI — pydantic no resuelve forward refs y rompe en runtime"
metadata: 
  node_type: memory
  type: feedback
  originSessionId: 22a4d20f-b3e7-49f9-b32c-e2d1806723c0
---

**Regla**: En rutas FastAPI (`app/api/routes/*.py`) con clases `BaseModel`, NO incluir `from __future__ import annotations`.

**Why**: Pydantic genera type adapters en runtime. `from __future__ import annotations` convierte TODAS las anotaciones a strings (forward refs). Pydantic intenta `_resolve_forward_ref` y falla con:

```
PydanticUndefinedAnnotation: name 'PreviewImportRequest' is not defined
```

El error solo aparece al importar el módulo (no en lint), por lo que rompe el backend al startup sin error visible si la carga falla silenciosa.

**How to apply**: Antes de añadir router nuevo con `BaseModel`, verificar primera línea no tenga `from __future__ import annotations`. Si necesitas anotaciones perezosas para typing recursivo, usar `Optional["ClassName"]` con string explícito en cada campo afectado.

Caso real: V479 `visi_import_v479.py` rompió backend al import. Fix: quitar la línea. Tras eso, `python -c "from app.api.routes import visi_import_v479; print(...)"` muestra rutas registradas.

Ver también [[session-2026-05-25-mdct-visi-v474-v479]]
