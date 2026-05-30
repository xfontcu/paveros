# Fine-tuning corpus — Caja-16 Recambios

## Propósito

Corpus local de entrenamiento federated learning (FedProx) para
`paverbd-sku-classifier`. Esta caja entrena el modelo con datos LOCALES Pàver
y envía solo **weights** (no raw data) al Hub agregador (GDPR Art. 25 by design).

## Archivos esperados

| Archivo | Tamaño esperado | Frecuencia update |
|---|---|---|
| `sku_classifier_corpus.jsonl` | 50-200 MB | Diario (append-only) |
| `sku_classifier_validation.jsonl` | 10-30 MB | Semanal |
| `model_weights_local_v0.8.X.pt` | 1.8 GB | Tras cada training run |
| `gradients_to_upload.pt.cosign` | 50-200 MB | Nocturno antes upload |

## Generación corpus (automático)

Worker local `sku_corpus_generator.py` (cronjob nocturno):

```python
# Cada noche extrae operaciones del día:
SELECT sp.smart_code, sp.component_category, sp.material_id,
       sp.position_code, sp.revision_code, sp.coating_id,
       sm.operator_input_raw,
       sm.classification_confirmed
FROM maintenance.stock_movements sm
JOIN master.spare_parts sp ON sp.id = sm.spare_part_id
WHERE sm.created_at >= DATEADD(DAY, -1, GETDATE())
  AND sm.classification_confirmed IS NOT NULL  -- solo confirmadas operario
  AND sm.is_demo_data = 0;
```

Output JSONL:
```json
{"input": "Punzón 5mm acero...", "label": "A001-M2395-00", "confidence": 0.92}
```

## Federated learning protocol

1. Local training cada noche 3-4 AM (cuando producción para)
2. Diff weights (no raw data) → upload Hub vía mesh canal "federated"
3. Hub agrega via FedProx con outliers filter (Krum)
4. Modelo agregado broadcast → caja-16 pull + verify cosign + replace local
5. Audit ledger registra cada upload + download + accuracy delta

## Privacidad

- ❌ NO se envía raw data al Hub
- ✅ Solo gradients agregados con differential privacy ε=1.0
- ✅ GDPR Art. 25 privacy by design
- ✅ Compatible con TISAX L4 (cross-empresa weights aggregation auditable)
