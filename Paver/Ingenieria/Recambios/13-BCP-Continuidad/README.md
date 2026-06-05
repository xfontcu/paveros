# 13-BCP-Continuidad — Recambios / Ingenieria / Paver

## Proposito

Plan de continuidad de negocio para el area Recambios, garantizando que una
rotura de stock critica no para la produccion. Implementacion: V590, ISO 22301.

## Vista BD critica

```sql
-- V590: vista componentes criticos BCP
SELECT * FROM recambios.v_bcp_critical_components
WHERE company_id = @company_id
ORDER BY criticality_score DESC;
```

Campos clave:
- `paver_code`: referencia PAV-N/F/S
- `criticality_score`: 0-100 (calculado: impacto x probabilidad rotura)
- `safety_stock`: stock minimo BCP (superior al stock_min operativo)
- `current_stock`: stock real tiempo real
- `bcp_status`: OK / AT_RISK / CRITICAL

## Escenarios de contingencia

### Escenario 1: Stock cero recambio critico

Trigger: `bcp_status = CRITICAL`

Respuesta:
1. Alerta inmediata al Director y Responsable Recambios (< 5 min)
2. IA evalua alternativas: recambio equivalente en stock, fabricacion interna express
3. Contacto proveedores alternativos (lista en BD)
4. Decision HITL: cual alternativa ejecutar
5. Si no hay alternativa en < 4h: notificar Produccion para reprogramar

RTO (Recovery Time Objective): 4 horas para recambio critico clase A.
RPO (Recovery Point Objective): stock minimo BCP siempre >= 1 unidad.

### Escenario 2: Proveedor principal no disponible

Trigger: no respuesta proveedor en 2 dias habiles

Respuesta:
1. Activar proveedor alternativo (BD: `suppliers.approved_suppliers.is_backup = 1`)
2. Si no hay alternativo: activar proceso fabricacion interna express (PAV-F)
3. Notificar Compras y Director

### Escenario 3: BD PaverBD no disponible

Referencia: ADR-007 (recovery model) + Runbook BD Perfecta
Impacto Recambios: operario trabaja con lista papel impresa (snapshot diario)
Snapshot: generado por scheduled job cada 24h, almacenado en F:\PaverOS\backups\recambios\

## Lista recambios BCP (clase A)

Consultar en frontend: `/ingenieria/recambios/bcp-dashboard`
O via BD:

```sql
SELECT sp.paver_code, sp.description_es,
    sp.stock_quantity, sp.safety_stock,
    CASE WHEN sp.stock_quantity >= sp.safety_stock THEN 'OK'
         WHEN sp.stock_quantity > 0 THEN 'AT_RISK'
         ELSE 'CRITICAL' END AS bcp_status
FROM recambios.spare_parts sp
WHERE sp.is_critical = 1 AND sp.is_active = 1
ORDER BY bcp_status DESC, sp.stock_quantity ASC;
```

## Referencias

- V590 migracion BCP ISO 22301
- `recambios.v_bcp_critical_components`
- session_2026_05_29_sprint_maraton_concilios.md (BCP ISO 22301 Worker 18)
- ADR-007 (recovery model BD)
