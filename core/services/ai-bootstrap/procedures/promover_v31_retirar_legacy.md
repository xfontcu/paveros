---
type: procedure
category: ai_local_setup
status: approved_pending_execution
director_approved: 2026-05-16 "3 si"
priority: medium
estimated_time_min: 15
estimated_risk: low
requires_servidor_ollama: true
requires_smoke_test: true
---

# Procedimiento: Promover paverbd-experts:7b-v3.1 a canónica + retirar legacy

**Aprobado por Director 2026-05-16** ("3 sí" — eliminar dualidad, una sola versión canónica).

## Por qué

Existen 2 versiones de `paverbd-experts` instaladas:
- `paverbd-experts:7b-v3.1` (4 semanas, basado en qwen2.5-coder:7b, "45 Experts Integral Fix")
- `paverbd-experts:7b` (5 semanas, legacy)

**Backend** (`F:\PaverBD\production\backend\app\core\config.py`) declara:
```python
OLLAMA_MODEL_EXPERTS = "paverbd-experts:7b"   # ← apunta a LEGACY
```

Esto significa que producción consume la versión vieja, no v3.1. Sin política, los rationales y few-shots quedan inconsistentes entre versiones → riesgo auditoría IATF.

**Norma de oro [[normas-oro-paveros]]**: UNA sola versión canónica. Cero deuda técnica acumulada por dualidad.

## Estrategia (3 pasos seguros)

### Paso 1 — Smoke test v3.1 (validar antes de promover)

```powershell
ollama run paverbd-experts:7b-v3.1 "Identifica las 3 caras del Departamento de Ingeniería en PaverBD"
```

**Criterio de éxito**: respuesta coherente que mencione (1) oficina técnica/CAD, (2) taller de utillajes, (3) metrología/calibración. Si responde algo distinto o desactualizado → STOP, diagnóstico antes de retirar legacy.

### Paso 2 — Promover v3.1 a alias canónico `:latest`

```powershell
# Crear alias canónico
ollama cp paverbd-experts:7b-v3.1 paverbd-experts:latest

# Verificar
ollama list | Select-String "paverbd-experts"
# Debe mostrar 3 entradas: :7b (legacy), :7b-v3.1, :latest
```

Editar `F:\PaverBD\production\backend\app\core\config.py`:
```python
# ANTES:
OLLAMA_MODEL_EXPERTS = "paverbd-experts:7b"

# DESPUÉS:
OLLAMA_MODEL_EXPERTS = "paverbd-experts:latest"
```

Reiniciar backend FastAPI:
```powershell
# Asumiendo systemd-style o pm2:
pm2 restart paverbd-backend
# o supervisor:
supervisorctl restart paverbd-backend
# o manual (si dev):
# Ctrl+C en la terminal del uvicorn + relanzar
```

### Paso 3 — Smoke test endpoint /ai/chat (verificar end-to-end)

```powershell
$body = @{
    message = "Identifica las 3 caras del Departamento de Ingeniería"
    context_type = "general"
} | ConvertTo-Json

Invoke-RestMethod -Uri "http://localhost:8012/api/v1/chat" -Method Post -Body $body -ContentType "application/json"
```

**Criterio de éxito**: respuesta del endpoint coincide con respuesta directa de v3.1 → backend está consumiendo `:latest` que apunta a v3.1.

### Paso 4 — Retirar legacy

```powershell
# SOLO si Paso 3 OK
ollama rm paverbd-experts:7b

# Verificar
ollama list | Select-String "paverbd-experts"
# Ahora solo debe mostrar 2 entradas: :7b-v3.1 y :latest
```

## Rollback plan

Si algo falla en Paso 3:
```powershell
# Revertir config.py
# OLLAMA_MODEL_EXPERTS = "paverbd-experts:7b"

# Reiniciar backend
pm2 restart paverbd-backend

# NO retirar legacy hasta diagnóstico
```

## Estado de ejecución

- [x] Aprobado por Director (2026-05-16)
- [ ] Servidor Ollama operativo (BLOQUEANTE — actualmente caído)
- [ ] Smoke test v3.1 (Paso 1)
- [ ] Crear alias :latest (Paso 2a)
- [ ] Actualizar config.py (Paso 2b)
- [ ] Reiniciar backend (Paso 2c)
- [ ] Smoke test endpoint (Paso 3)
- [ ] Retirar legacy (Paso 4)

## Documentación adicional

- `F:\PaverBD\production\ai\Modelfile` (definición v3.1 actual)
- `F:\PaverBD\production\ai\Modelfile.paverbd-experts-7b` (legacy, conservar como referencia histórica)
- Migración 092 (plataforma IA full)

## Riesgo identificado

**Bloqueante actual**: servidor Ollama caído. Mientras tanto, esto queda **aprobado y documentado pero pendiente de ejecución**.

Cuando hardware permita correr Ollama estable → ejecutar este procedimiento (15 min total).
