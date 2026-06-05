---
name: feedback-pycache-scripts-cleanup-boot
description: "boot.ps1 debe limpiar __pycache__ de backend/scripts/ también, no solo backend/app/. Los módulos importados desde routes (ej. visi_full_extract) cachean su .pyc separado y mantienen código viejo tras restart si no se limpia."
metadata: 
  node_type: memory
  type: feedback
  originSessionId: c2e3285f-0d19-4554-bbb6-a54103926d26
---

Regla: `boot.ps1` (y cualquier script de reinicio) DEBE limpiar `__pycache__` recursivamente bajo TODO `backend/`, no solo `backend/app/`.

**Why:** 2026-05-28 sesión VISI E2E: edité `visi_full_extract.py:open_or_reuse()` con fix `GetActiveObject`. Tras ejecutar `boot.ps1` con el backend AÚN corriendo, el if `backend_running -eq 0` falló (puerto 8012 listening) y boot.ps1 saltó el bloque de limpieza pycache. El backend quedó usando el .pyc viejo. Causa raíz: la limpieza pycache en boot.ps1 está condicionada a `backend_running -eq 0`, así que si NO se detiene el backend antes, el .pyc obsoleto sobrevive al "restart". Resultado: 2 ciclos extracting fallidos (B8CC7609 + E63EDFCD primer intento) hasta `Stop-Process python3.11` + cleanup manual recursivo + boot.ps1.

**How to apply:**
- ANTES de ejecutar `boot.ps1` para aplicar un cambio Python, hacer `Stop-Process -Name python3.11 -Force` primero. Sino boot.ps1 ve backend listening en 8012 y omite limpieza.
- O cambiar boot.ps1 para que limpie pycache SIEMPRE (no condicionado a `backend_running -eq 0`). El precio: ~1s de Get-ChildItem extra cuando ya está corriendo y boot.ps1 no hace nada.
- Antes de reportar un cambio Python como "no funciona", verifica `find F:/PaverOS/backend -name "__pycache__" -type d` y compara mtime .py vs .pyc (`find ... -name "*.pyc" -newer source.py`). Si .pyc no es más nuevo que .py, ya está obsoleto.
- Aplica a TODO directorio Python importable, no solo `backend/app/`. PYTHONPATH/sys.path ampliado por sitio + `import` genera .pyc en el directorio del módulo origen.
