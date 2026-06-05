---
name: feedback-visi-com-attach-running-instance
description: VISI 2025.2 COM integration — usar win32com.client.GetActiveObject(progID) antes de gencache.EnsureDispatch para attach a instancia VIVA en Running Object Table cuando Director tiene UI VISI activa.
metadata: 
  node_type: memory
  type: feedback
  originSessionId: c2e3285f-0d19-4554-bbb6-a54103926d26
---

Regla: en extractores Python que usan VISI 2025.2 COM (`VISICAD.VISIApplication` + `VISICAD.VISIAssemblyManager`), priorizar attach via `win32com.client.GetActiveObject(progID)` antes de `gencache.EnsureDispatch(progID)`.

**Why:** 2026-05-28 sesión M-2395: cuando Director tiene VISI corriendo manualmente con archivo cargado, `EnsureDispatch` crea una 2ª instancia COM headless separada que colisiona con la UI del Director. Síntoma: extractor stuck "0 posiciones del XML tree" en 0.2s, jobs visi_import_jobs quedan en `extracting` indefinido. `GetActiveObject` attacha al ROT (Running Object Table) y reusa la instancia viva — el archivo ya está cargado, no necesita reopen.

**How to apply:**
- Pattern correcto en `visi_full_extract.py:open_or_reuse()`:
  ```python
  try:
      visi = win32com.client.GetActiveObject("VISICAD.VISIApplication")
      attached = True
  except Exception:
      visi = gencache.EnsureDispatch("VISICAD.VISIApplication")
      attached = False
  ```
- NO forzar `visi.Visible = 0` si `attached=True` (rompería UI del Director). Solo si created new.
- Aplicar mismo patrón a `VISICAD.VISIAssemblyManager`.
- `GetWkfFile()` verifica archivo ya cargado: si coincide con target, omitir `OpenFile()`.
- Esto desbloquea pipeline E2E sin requerir VISI cerrado: Director sigue usando UI, extractor lee fields/bodies en paralelo.
