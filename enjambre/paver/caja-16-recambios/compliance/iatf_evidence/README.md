# IATF 16949 Evidence Pack — Caja-16 Recambios Pàver

## Propósito

Evidencia recopilada automáticamente para auditor externo IATF 16949:2016.
Cada operación CRUD spare_parts genera entrada en este pack (feature flag
`iatf_evidence_auto_collect: true`).

## Cláusulas cubiertas

### §7.5.3 Información documentada
- Smart-code MDCT en cada spare_part (INV-CAJA-16-SMART-CODE)
- Audit ledger hash chain inmutable
- Retention 5 años (ADR-027 + gdpr_retention_policy.yaml)

### §8.5.2 Identificación y trazabilidad
- Smart-code POSICIÓN-TROQUEL-REVISIÓN-LOTE en cada componente
- Lot tracking en stock_movements (INV-CAJA-16-LOT-TRACEABILITY)
- Cadena hash audit_ledger preserva trazabilidad

### §8.5.5 Preservación
- Stock_movements registra ubicación + condiciones
- ISO 9001 alignment (Experto 4 firma)

### §6.1.2.3 Análisis riesgos cadena suministro
- Kraljic matrix (V595) + wear_class A monitoring (BCP)
- Worker 18 bcp_health_monitor automatiza detección

## Formato evidencia auto-generada

Cada operación significativa genera JSON firmado:

```json
{
  "evidence_id": "<uuid>",
  "iatf_clause": "8.5.2",
  "operation": "spare_part_created",
  "smart_code": "A001-M2395-00-L240530",
  "actor_id": "<staff_uuid>",
  "timestamp": "2026-05-30T16:50:00Z",
  "audit_ledger_event_id": "<uuid>",
  "cosign_signature": "..."
}
```

## Export para auditor

```
POST /api/v1/compliance/iatf/export
{
  "date_from": "2026-01-01",
  "date_to": "2026-05-30",
  "clauses": ["7.5.3", "8.5.2", "8.5.5"]
}
```

Response: ZIP firmado SHA-256 con JSON evidence + PDFs runbooks + invariantes results.

## Última auditoría

| Fecha | Auditor | Resultado | NCR |
|---|---|---|---|
| _pendiente_ | _pendiente_ | _pendiente_ | _pendiente_ |
