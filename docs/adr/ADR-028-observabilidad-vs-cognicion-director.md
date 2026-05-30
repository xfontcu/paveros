# ADR-028 — Observabilidad vs Cognición del Director (D1 distinguido)

- **Status:** `accepted`
- **Fecha decisión:** 2026-05-30
- **Autor(es):** Opus 4.7 (Concilio Forense Mitocondrial Bloque D Experto 1 Director General)
- **Drop / sunset date:** N/A — directiva permanente

---

## Contexto

ADR-025 define driver D1: *"la IA principal sabe en cada momento qué pasa en PaverOS"*. El Director Xavier exige omnisciencia operativa via Canal "telemetría inversa" (cajas → Hub, lag < 5 s).

Concilio Forense 2026-05-29 Bloque D Experto 1 detectó un riesgo de expectativa: el Director puede confundir dos conceptos distintos cuando dice "la IA sabe":

1. **Observabilidad**: el Hub VE las métricas en tiempo casi real (lag < 5 s telemetría inversa).
2. **Cognición**: el modelo IA `paverbd-unified:72b` ha INCORPORADO ese conocimiento en sus pesos. Esto requiere re-entrenamiento, que es batch semanal/mensual.

Sin separar conceptualmente, decisiones estratégicas del Director pueden basarse en "la IA sabe" cuando en realidad la IA ve pero no ha aprendido aún.

---

## Decisión

**Dos capas de "saber" claramente separadas y comunicadas al Director:**

### Capa 1 — Observabilidad operativa (tiempo real)
- **Latencia objetivo**: ≤ 30 segundos desde evento hasta visible en dashboard Director.
- **Mecanismo**: Canal telemetría inversa (cajas → Hub vía NATS sobre WireGuard, payload firmado HMAC).
- **Visualización**: `KpiDashboard.tsx` + `DomePanel.tsx` con timestamp último refresh + indicador "Datos en vivo".
- **Granularidad**: por caja, por línea producción, por OT, por turno.
- **Garantía**: Director ve lo que pasa AHORA con lag mínimo. La IA NO ha procesado todavía esos datos para decisión.

### Capa 2 — Cognición IA (batch periódica)
- **Frecuencia re-entrenamiento**: semanal (lunes 03:00 AM) + mensual (consolidación primer lunes).
- **Mecanismo**: continual learning batch sobre datos telemetría agregados de la semana.
- **Versionado**: cada re-entrenamiento genera nuevo `model_version_hash` cosign firmado (D5 ADR-025 IATF auditabilidad).
- **Visualización**: badge `IA cosign: {hash[:8]}` + timestamp `model_trained_at` en cada respuesta IA.
- **Garantía**: cuando la IA "responde X", X refleja lo aprendido hasta `model_trained_at` (no más reciente).

---

## Implementación visible al Director

### Banner cabecera dashboard Director
```
┌─────────────────────────────────────────────────────────────┐
│ 📊 Observabilidad: lag 4 s · última actualización 14:32:15  │
│ 🧠 Cognición IA:  modelo v2026.21 entrenado 2026-05-25     │
└─────────────────────────────────────────────────────────────┘
```

### En cada respuesta IA (chat, análisis, predicciones)
```
[IA paverbd-unified:72b · model v2026.21 · entrenado hace 5 días]
"Para troquel M-2034 sugiero...":
  • Datos hasta: 2026-05-25 03:00 (último re-entrenamiento)
  • Eventos posteriores: NO incorporados (ver "Observabilidad" para tiempo real)
```

### Workflow Director ante decisión estratégica
1. **Pregunta IA**: "¿Qué propones para X?" → respuesta refleja modelo última semana.
2. **Verifica observabilidad**: dashboard tiempo real para confirmar contexto AHORA no diverge.
3. **Si diverge** (evento crítico post-entrenamiento): Director sabe que debe complementar con criterio humano (HITL).
4. **Audit trail**: cada decisión Director queda registrada con (modelo_hash, observabilidad_timestamp, hitl_aprobado_si_no).

---

## Endpoints/schema necesarios

### Backend
- `GET /api/v1/ai/cognition-status` → `{model_version, model_trained_at, observability_lag_seconds, latest_event_at}`
- Header automático en respuestas IA: `X-AI-Model-Version` + `X-AI-Trained-At`

### Schema BD
- Tabla `ai.model_versions` (probable ya existe) con columnas:
  - `version`, `cosign_hash`, `trained_at`, `training_dataset_window_days`
- Tabla `ai.decision_audit` (nueva, próximo sprint):
  - `decision_id`, `model_version`, `observability_lag_at_decision`, `hitl_approved_by`, `hitl_at`

---

## Consecuencias

### Positivas
1. **Director toma decisiones informadas**: separa "veo" de "IA aprendió".
2. **IATF §8.5.2 cumplido**: cada decisión IA con modelo trazable.
3. **Confianza en IA aumenta**: usuarios entienden los límites cognitivos.
4. **Re-entrenamiento programado**: ciclo semanal/mensual auditable.
5. **Continual learning estructurado**: telemetría inversa alimenta dataset batch.

### Negativas / Mitigación

| Trade-off | Mitigación |
|---|---|
| Director puede impacientarse si IA no incorpora evento crítico instantáneamente | Documentar en onboarding: la observabilidad SIEMPRE es tiempo real. La IA es asesora batch |
| Re-entrenamiento semanal puede no detectar drift súbito | Worker `ai_drift_monitor` alerta si telemetría inversa diverge >2σ del baseline modelo |
| Cosign hash overhead | Aceptable: ~50ms por respuesta IA (verificación criptográfica) |

---

## Firma

**Director Xavier Fontcuberta** firma 2026-05-30. Sin sunset.

**Concilio responsable**:
- Experto 1 Director General (omnisciencia)
- Experto 26 Auditor Interno (trazabilidad IA)
- IA Local / DevOps Edge

**ADRs relacionados**: ADR-025 (D1 omnisciencia) · ADR-027 (RTO/RPO) · ADR-026 DevOps Edge pendiente.
