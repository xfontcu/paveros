---
type: decision_rationale
category: recambios
subcategory: intercambiabilidad_cross_troquel
date: 2026-05-16
director_response: "si"
question: "¿La IA local debe SUGERIR candidatos intercambiabilidad cross-troquel basados en similitud geométrica?"
decision: IA_SUGIERE_INGENIERIA_APRUEBA
related: [[2026-05-16_taxonomia_4_categorias]], [[../knowledge_base/recambios/05_patrones_heredables]]
---

# Decisión: IA sugiere intercambiabilidad cross-troquel, Ingeniería aprueba

## Pregunta
"¿La IA local debe SUGERIR candidatos de intercambiabilidad cross-troquel basados en similitud geométrica/dimensional (con Ingeniería aprobando cada propuesta)?"

## Respuesta Director
**"si"**

## Decisión vinculante

PaverOS: la IA local (cuando paverbd-experts + Qdrant estén operativos) **propone activamente** candidatos de intercambiabilidad cross-troquel basados en similitud dimensional. Ingeniería aprueba/rechaza cada candidato (HITL).

### Coherencia
- Norma de oro [[normas-oro-paveros]] "IA propone, humano decide"
- Tabla `engineering.component_interchangeable` ya existe (PaverBD mig179 con 10 cols)
- Rol 27 (Análisis Destructivo Feb 2026) lo pidió

## Implementación BD PaverOS

### Tabla existente PaverBD (heredar + extender)
```sql
-- engineering.component_interchangeable ya tiene:
-- source_component_id (componente origen, troquel A)
-- target_component_id (componente destino, troquel B)
-- relation_type (equivalent / emergency_substitute / improved)
-- approved_by, approved_at
-- restrictions (texto)

-- Extender:
ALTER TABLE engineering.component_interchangeable ADD
    proposed_by_ai BIT DEFAULT 0,  -- TRUE si IA sugirió
    ai_similarity_score DECIMAL(5,4),  -- 0.0000 a 1.0000
    ai_model_version NVARCHAR(50),  -- ej "paverbd-experts:7b-v3.1"
    ai_proposal_at DATETIME2,
    ai_evidence_path NVARCHAR(500),  -- JSON con detalle análisis (dimensiones comparadas, etc.)
    
    human_decision NVARCHAR(20) CHECK IN ('pending','approved','rejected','deferred','superseded'),
    human_decision_by UNIQUEIDENTIFIER FK → master.users, -- Rol 13/15 Ingeniería
    human_decision_at DATETIME2,
    human_decision_rationale NVARCHAR(500)
;
```

### Pipeline IA (cuando Qdrant + paverbd-experts operativos)

```python
# Pseudo-código worker async
async def suggest_interchangeable_candidates(component_id):
    # 1. Obtener embeddings dimensionales del componente
    embedding = await get_geometric_embedding(component_id)
    
    # 2. Buscar similares en Qdrant
    candidates = await qdrant.search(
        collection='component_geometry',
        vector=embedding,
        limit=10,
        score_threshold=0.85  # solo alta similitud
    )
    
    # 3. Filtrar:
    #    - mismo material (acero, dureza HRC)
    #    - mismo tipo (punzón corte, matriz, etc.)
    #    - no ya intercambiables aprobadas
    filtered = filter_candidates(candidates, component_id)
    
    # 4. Generar propuestas en BD
    for candidate in filtered:
        insert_proposal(
            source_component_id=component_id,
            target_component_id=candidate.id,
            ai_similarity_score=candidate.score,
            ai_model_version="paverbd-experts:7b-v3.1",
            evidence={
                'dimensions_compared': [...],
                'tolerance_overlap_pct': ...,
                'material_match': True,
                'similar_cases_historical': [...]
            }
        )
    
    # 5. Notificación a Ingeniería: "X propuestas pendientes revisión"
    notify_engineering_inbox(count=len(filtered))
```

### Ingeniería UI (frontend)

Pantalla "Propuestas IA Intercambiabilidad":
```
Componente origen: P101 (troquel 2251)
       ↓
Candidato 1: P101 (troquel 2252)     | Similitud: 98% | [Aprobar] [Rechazar] [Diferir]
Candidato 2: P102 (troquel 2253)     | Similitud: 92% | [Aprobar] [Rechazar] [Diferir]
Candidato 3: P105 (troquel 2251_v2)  | Similitud: 87% | [Aprobar] [Rechazar] [Diferir]

Evidencia detallada [expandir]:
- Dimensiones nominales: idénticas (15.2 ± 0.05)
- Material: 1.2379 templado 60-62 HRc (match)
- Tipo: punzón corte (match)
- Histórico: 5 casos similares aprobados en 2025
```

## Beneficios

| Antes (manual) | Después (IA + HITL) |
|---|---|
| Ingeniero busca candidatos a mano | IA propone top-10 ordenados por similitud |
| Cobertura limitada al recuerdo | Cobertura completa de catálogo |
| Tiempo: horas/días | Tiempo: minutos para revisar |
| Decisión arbitraria | Decisión basada en evidencia dimensional |
| Sin trazabilidad histórica | Histórico aprobaciones alimenta modelo (feedback loop) |

## Calibración modelo (feedback loop)

- Cada decisión Ingeniería → alimenta `ai.learning_feedback`
- Modelo aprende qué scores resultan en aprobaciones humanas
- Ajuste umbral threshold dinámicamente
- Drift detection en `ai.few_shot_drift_log`

## Lecciones

- IA NO decide intercambiabilidad (riesgo crítico si falla → componente erróneo → pieza defectuosa)
- IA acelera el trabajo de Ingeniería (de buscar a revisar)
- Trazabilidad bidireccional: propuesta + decisión + razón

## Decisión derivada PENDIENTE
- ¿Threshold de similitud para que IA proponga? (>= 85% recomendado, configurable)
- (Para próxima sesión Ingeniería)

Ver también [[../knowledge_base/recambios/05_patrones_heredables]] (patrón #4 intercambiabilidad), [[../../memory/feedback_normas_oro_paveros]] (HITL).
