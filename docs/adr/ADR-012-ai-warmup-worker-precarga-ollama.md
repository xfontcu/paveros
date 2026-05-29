# ADR-012 — AI Warmup Worker: precarga de modelos Ollama al startup del backend

- **Status:** `accepted` — implementado_v1
- **Fecha decisión:** 2026-05-20
- **Autor(es):** Director Xavier Fontcuberta (mandato latencia primera consulta) + Concilio + Sonnet
- **Concilio relevante:** IA Local · Arquitecto Backend · QA · CFO · CIO/IA
- **Drop / sunset date:** N/A — permanente mientras existan modelos Ollama en PaverOS

> **Bibliografía corpus**: `session_2026_05_20_paveros_hilo_14_15_autonomo.md` · ADR-011 (pool watchdog) · ADR-013 (portabilidad todo en F:/PaverOS) · `feedback_cero_parches.md`

---

## Contexto y problema

PaverOS utiliza Ollama como servidor de inferencia local para los modelos `qwen2.5-coder:7b` (chat AiPanel) y `paverbd-experts:7b` (modelo especializado PaverOS). Ollama aplica lazy-load: carga los pesos del modelo desde disco a VRAM solo cuando llega el primer request. Para `qwen2.5-coder:7b` esto supone aproximadamente 5 GB de transferencia disco→VRAM, con una duración de 8-9 s en disco SSD.

El frontend AiPanel tiene un timeout de 30 s en axios. La primera carga de un modelo suele caber en esa ventana, pero en disco mecánico o cuando hay varios modelos, puede superar el límite. Más crítico: el usuario espera 8-9 s sin ningún feedback y concluye que "la IA no responde", lo que genera desconfianza en el sistema.

La norma constitucional `cero parches` prohíbe alargar el timeout axios (parche superficial que oculta el síntoma). Se requiere una solución estructural.

**Artefacto principal:** `F:/PaverOS/backend/app/workers/ai_warmup.py`
**Registro en main:** `from app.workers.ai_warmup import ai_warmup_once  # ADR-012` (línea 35 de `app/main.py`)

---

## Decision drivers

- **D1 — Latencia primera consulta del usuario**: el Director exige que la primera query al AiPanel responda en menos de 2 s, no en 8-9 s.
- **D2 — No bloquear el startup del backend**: el arranque de FastAPI no puede quedar bloqueado esperando a que Ollama cargue varios GB. Los endpoints REST deben estar disponibles inmediatamente.
- **D3 — Resiliencia ante Ollama no disponible**: si Ollama está caído durante el startup, el backend no debe fallar. El AiPanel simplemente no dispondrá de IA hasta que Ollama vuelva.
- **D4 — Evitar saturación VRAM**: cargar todos los modelos simultáneamente en GPU con VRAM limitada puede causar OOM. La carga debe ser secuencial y espaciada.
- **D5 — Mantenibilidad constitucional**: cualquier técnico del Concilio debe entender el mecanismo sin documentación adicional. Complejidad mínima.
- **D6 — Norma constitucional cero parches**: solución de raíz, no aumentar timeouts en el cliente.
- **D7 — Compatibilidad con OLLAMA_KEEP_ALIVE**: Ollama descarga un modelo de VRAM después de 5 min de inactividad (valor por defecto). El warmup solo tiene sentido si el modelo se usa poco después. La solución debe coexistir con este comportamiento sin requerir cambio de configuración global de Ollama.

---

## Opciones consideradas

La regla constitucional 10×opciones (`feedback_10_opciones_perfeccion.md`) requiere proponer 10 opciones diferentes entre sí para la misma decisión.

| # | Opción | Descripción |
|---|---|---|
| **O1** | Warmup al arrancar el SO (antes del backend) | Script de PowerShell/systemd en el nivel de SO precarga modelos antes de iniciar el proceso Python |
| **O2** | **Warmup async al startup del backend (elegida)** | `asyncio.create_task(ai_warmup_once())` desde el lifespan FastAPI, no bloquea, best-effort |
| **O3** | Lazy on-demand con spinner frontend | No se precarga; el frontend muestra un spinner de "cargando modelo..." durante 8-9 s |
| **O4** | Modelos siempre pinned en GPU (OLLAMA_KEEP_ALIVE=-1) | Ollama configurado para nunca descargar. Los modelos viven en VRAM indefinidamente |
| **O5** | Async worker dedicado con loop periódico | Worker que en loop cada N minutos verifica si los modelos siguen cargados y los recarga si no |
| **O6** | Scheduled task (Task Scheduler Windows) | Tarea de Windows planificada cada 5 minutos que hace un request de warmup a Ollama |
| **O7** | Cron job externo | Cron en SO (Linux) o equivalente que dispara el warmup periódicamente |
| **O8** | boot.ps1 hace warmup antes de lanzar el backend | El script de arranque maestro PaverOS hace curl/httpx a Ollama antes de `uvicorn` |
| **O9** | Warmup síncrono bloqueante al startup | El lifespan FastAPI espera a que todos los modelos estén cargados antes de aceptar requests |
| **O10** | Precarga via GGUF embedding al instalar modelo | Durante `ollama pull`, forzar una primera inferencia como parte del proceso de instalación |

### Tabla de scoring (criterios D1-D7, peso igual)

| # | D1 Latencia 1ª query | D2 No bloquea startup | D3 Resiliencia Ollama caído | D4 VRAM secuencial | D5 Simplicidad | D6 Cero parches | D7 Keep-alive compatible | Total /7 |
|---|---|---|---|---|---|---|---|---|
| O1 | ✅ | ✅ | ⚠️ sin feedback | ✅ manual | ⚠️ acoplado SO | ✅ | ✅ | 5.5/7 |
| **O2** | **✅** | **✅** | **✅** | **✅** | **✅** | **✅** | **✅** | **7/7** |
| O3 | ❌ | ✅ | ✅ | ✅ | ✅ | ❌ parche | ✅ | 5/7 |
| O4 | ✅ | ✅ | ⚠️ peligroso | ❌ OOM riesgo | ✅ | ✅ | ❌ requiere config | 4.5/7 |
| O5 | ✅ parcial | ✅ | ✅ | ✅ | ❌ más complejo | ✅ | ✅ | 6/7 |
| O6 | ✅ parcial | ✅ | ✅ | ✅ | ❌ fuera del repo | ✅ | ✅ | 5.5/7 |
| O7 | ✅ parcial | ✅ | ✅ | ✅ | ❌ fuera del repo | ✅ | ✅ | 5.5/7 |
| O8 | ✅ | ✅ | ⚠️ bloquea boot | ✅ | ✅ | ✅ | ✅ | 6/7 |
| O9 | ✅ | ❌ bloquea | ✅ no (falla) | ✅ | ✅ | ✅ | ✅ | 5.5/7 |
| O10 | ⚠️ solo install | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | 5.5/7 |

---

## Decisión

**Elegida: O2 — Warmup async one-shot al startup del backend**

Al arrancar FastAPI (lifespan), se dispara `asyncio.create_task(ai_warmup_once())`. La tarea es one-shot (ejecuta una vez y termina). No bloquea el startup. Si Ollama no responde, aborta con WARNING y el backend funciona normalmente. Si Ollama tarda en arrancar (race condition habitual en boot), la tarea implementa backoff exponencial con 5 reintentos (2 s, 4 s, 8 s, 16 s, 32 s = hasta 62 s de tolerancia).

La carga de modelos es secuencial con 2 s de pausa entre modelos para no saturar la VRAM compartida. Cada modelo invoca `POST /api/generate` con `num_predict=1` — suficiente para cargar los pesos a VRAM sin generar output significativo.

---

## Consecuencias

### Positivas

- La primera query del usuario al AiPanel responde en menos de 2 s (modelo caliente en VRAM) en lugar de 8-9 s.
- El startup del backend no se bloquea: los endpoints REST están disponibles desde el primer segundo.
- Si Ollama no está disponible al arrancar, el backend no falla. Log de WARNING permite diagnóstico.
- Backoff exponencial tolera race conditions entre Ollama y el backend al hacer boot simultáneo del sistema.
- Carga secuencial espaciada evita OOM en GPU con VRAM limitada (hardware actual PaverOS).
- `load_duration` de la respuesta Ollama se loguea, permitiendo monitorizar degradación de hardware de disco.

### Negativas / Trade-offs

- El warmup solo ocurre una vez al startup. Si OLLAMA_KEEP_ALIVE=5 min (defecto) expira por inactividad prolongada, el siguiente usuario experimenta el cold start de nuevo. Mitigación: operativa normal mantiene los modelos calientes; el problema solo ocurre en idle prolongado (noche/fin de semana).
- Añade ~8-9 s de actividad Ollama tras el startup (invisible para el usuario, pero carga la CPU/disco). Aceptable.
- Si se añaden modelos nuevos a `_WARMUP_MODELS`, hay que actualizar manualmente el archivo. No es auto-descubrimiento.

### Deuda técnica generada

- **DT-ADR012-01** — Si en el futuro PaverOS opera con 8+ modelos Ollama (según roadmap ADR-024 informe forense F7), el warmup secuencial puede tardar varios minutos. Evaluar entonces O5 (worker periódico con touch each 4 min para evitar keep-alive expiry). Versión destino: post-H2 cuando `ai.models` tenga 8 modelos activos.
- **DT-ADR012-02** — OLLAMA_KEEP_ALIVE=-1 (O4 rechazada) puede ser viable si PaverOS migra a hardware dedicado con VRAM exclusiva para Ollama (ADR-025 enjambre Hub-Cajas). Decisión hardware H3.

---

## Pros y cons por opción

### O1 — Warmup al arrancar el SO
- Bien: garantiza modelo caliente antes de que el backend arranque
- Mal: acoplado al SO (PowerShell/systemd), fuera del control del repo Python; sin feedback de resultado al log del backend; boot del SO es más lento

### O2 — Warmup async al startup del backend (elegida)
- Bien: no bloquea startup; resiliente ante Ollama caído; backoff exponencial; log detallado con duración; dentro del repo Python; test unitario posible
- Mal: OLLAMA_KEEP_ALIVE puede causar cold start en idle prolongado; one-shot no re-calienta tras inactividad

### O3 — Lazy on-demand con spinner frontend
- Bien: sin coste en startup; sencillo
- Mal: viola D1 (el usuario espera 8-9 s); experiencia de usuario degradada; viola norma cero parches (el spinner es el parche visible)

### O4 — Siempre pinned en GPU (KEEP_ALIVE=-1)
- Bien: garantía absoluta de modelo caliente siempre
- Mal: en hardware con VRAM compartida (actual) dos modelos de 5 GB + SQL Server + Python puede causar OOM; requiere cambio de configuración Ollama fuera del backend; no resiliente si Ollama se reinicia

### O5 — Async worker periódico (loop)
- Bien: mantiene modelos calientes indefinidamente
- Mal: complejidad mayor que one-shot; loop cada 4 min genera peticiones Ollama constantes incluso si no hay usuarios; consume recursos en idle

### O6 — Scheduled task Windows
- Bien: independiente del backend; garantía de calentamiento periódico
- Mal: fuera del repositorio Python; requiere gestión en Task Scheduler separada del código; acoplado al SO Windows específico

### O7 — Cron job externo
- Bien: desacoplado del proceso Python
- Mal: fuera del repositorio; no disponible en Windows Server sin WSL; duplica lógica de configuración de modelos

### O8 — boot.ps1 hace warmup
- Bien: centraliza arranque en un único script; garantiza Ollama listo antes del backend
- Mal: boot.ps1 debe esperar a Ollama (bloquea inicio backend para operadores); si Ollama tarda mucho, el sistema parece "colgado" al arrancar; duplica la lista de modelos entre boot.ps1 y el código Python

### O9 — Warmup síncrono bloqueante en lifespan
- Bien: garantiza 100% que el backend solo acepta requests cuando los modelos están calientes
- Mal: viola D2 (bloquea startup hasta 120 s); si Ollama no está disponible, FastAPI no arrancaría; inaceptable para producción

### O10 — Precarga durante ollama pull
- Bien: amortiza el coste en el momento de instalación del modelo
- Mal: solo ayuda en la primera instalación; tras un reinicio del sistema el problema vuelve; no solucionable desde código del backend

---

## Implementación real (verificada)

**Archivo:** `F:/PaverOS/backend/app/workers/ai_warmup.py`

Parámetros de implementación:
- Modelos: `[OLLAMA_MODEL, OLLAMA_MODEL_EXPERTS]` = `[qwen2.5-coder:7b, paverbd-experts:7b]`
- Timeout por modelo: 120 s (tolera HDD lento)
- `num_predict=1` (solo carga pesos, no genera output útil)
- Pausa entre modelos: 2 s
- Backoff sanity check Ollama: `[2, 4, 8, 16, 32]` s (5 intentos, hasta 62 s tolerados)
- Log: INFO con `load_duration` en segundos extraído de la respuesta Ollama

Registro en `app/main.py`:
```python
from app.workers.ai_warmup import ai_warmup_once  # ADR-012
# ... dentro del lifespan handler:
asyncio.create_task(ai_warmup_once())
```

---

## Verificación / Compliance

Al arrancar el backend, el log debe contener secuencialmente:

```
INFO app.workers.ai_warmup: AI warmup: iniciando precarga de 2 modelo(s) Ollama...
INFO app.workers.ai_warmup: AI warmup: modelo 'qwen2.5-coder:7b' caliente. total=8.3s (carga=7.9s)
INFO app.workers.ai_warmup: AI warmup: modelo 'paverbd-experts:7b' caliente. total=6.1s (carga=5.8s)
INFO app.workers.ai_warmup: AI warmup: completado tras 16.4s total.
```

Si aparece WARNING en lugar de INFO: Ollama no estaba disponible o el modelo no existe.

Smoke test manual:
1. Reiniciar backend
2. Esperar log "completado tras X s"
3. Hacer request al AiPanel: debe responder en < 2 s (no los 8-9 s del cold start)

No hay invariante BD asociada (el warmup es infraestructura Python, no estado BD). La observabilidad es por log exclusivamente.

---

## Mini-dictamen Concilio

| Experto | Voto | Razonamiento |
|---|---|---|
| **IA Local** | APROBADO | O2 es la solución estándar en entornos Ollama. One-shot con backoff es el patrón correcto: simple, resiliente, sin overhead en idle. El timeout de 120 s es generoso pero necesario para hardware de almacenamiento mecánico. |
| **Arquitecto Backend** | APROBADO | La integración via `asyncio.create_task` en el lifespan FastAPI es el patrón idiomático. No modifica la interfaz pública de ningún módulo. La dependencia de httpx (ya en requirements.txt) es correcta para llamadas HTTP async en un contexto asyncio. |
| **QA** | APROBADO | Best-effort con log detallado permite diagnóstico claro. El hecho de que el warmup no bloquee el startup garantiza que los tests de integración no dependan de que Ollama esté disponible en el entorno CI. |
| **CFO** | APROBADO | Coste cero en hardware: usa el mismo proceso Python y la misma instancia Ollama existentes. Reduce soporte (menos incidencias de "la IA no responde"). |
| **CIO/IA** | APROBADO CON NOTA | Cuando el roadmap ADR-025 (enjambre Hub-Cajas) se materialice, el warmup deberá extenderse a los 8+ modelos Ollama del Hub. DT-ADR012-01 documenta esta deuda. Por ahora O2 es la solución correcta para el monolito actual. |

---

## Constitución §8 — Checklist de cierre (8 filtros)

| # | Filtro | Evaluación |
|---|---|---|
| **0** | **PGO** | PASA. El siguiente compañero (humano o IA) encuentra un backend que arranque sin errores y un AiPanel que responde en < 2 s desde el primer uso. Sin configuración adicional. |
| **1** | **Leyes Supremas** | PASA. Solo Aditivo: ningún módulo eliminado. El warmup es un worker adicional. Cero Sombra: no hay estado oculto; todo queda en el log del backend. |
| **2** | **Triple Concilio** | PASA. 5 expertos firmaron. PGO (facilita primer uso), Molecular (worker desacoplado), Resiliente (best-effort, no falla si Ollama caído). |
| **3** | **Universo declarado** | PASA. El warmup no distingue REAL/TEST/SIMULATION: ejecuta en todos los entornos. Correcto: el modelo caliente es necesario en cualquier entorno. |
| **4** | **Audit fields** | N/A. El warmup no toca BD. Observabilidad por log Python. |
| **5** | **Seguridad** | PASA. El warmup solo hace requests HTTP al localhost Ollama. Sin autenticación (Ollama sin auth por diseño en red interna). Sin exposición a Internet. |
| **6** | **Frontend** | N/A. Este ADR es infraestructura backend. Impacto frontend: AiPanel responde en < 2 s, mejora UX directamente. |
| **7** | **IA Local 5 Reglas Oro** | PASA. Cifras verificadas contra el archivo real (timeout 120 s, backoff [2,4,8,16,32], num_predict=1). Sin invención. |
| **8** | **Mantra cierre** | "El compañero del 2075 arrancará el backend y la IA estará caliente. Sin esperas. Sin misterios. Sé Paver." |

---

## Bibliografía y referencias

- Código fuente: `F:/PaverOS/backend/app/workers/ai_warmup.py`
- Registro: `F:/PaverOS/backend/app/main.py` línea 35 + bloque lifespan
- Sesión de implementación: `session_2026_05_20_paveros_hilo_14_15_autonomo.md`
- ADRs relacionados: ADR-011 (pool watchdog, mismo patrón worker async), ADR-013 (Ollama en F:/PaverOS/ai/ollama/), ADR-025 (enjambre Hub-Cajas, DT destino de esta deuda)
- Documentación Ollama `/api/generate`: `https://github.com/ollama/ollama/blob/main/docs/api.md#generate-a-completion`
