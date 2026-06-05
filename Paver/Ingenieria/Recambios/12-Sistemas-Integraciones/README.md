# 12-Sistemas-Integraciones — Recambios / Ingenieria / Paver

## Proposito

Documentar todas las integraciones de sistemas del area Recambios con BD,
frontend, SAGE, VISI, IoT y endpoints REST.

## Mapa de integraciones

```
Frontend PaverOS (/ingenieria/recambios/*)
    |
    v
Backend FastAPI (puerto 8000)
    |-- GET  /api/v1/recambios/                (lista con paginacion)
    |-- GET  /api/v1/recambios/{id}            (detalle)
    |-- POST /api/v1/recambios/                (alta Zero-Typing + IA)
    |-- PUT  /api/v1/recambios/{id}            (actualizacion + optimistic lock)
    |-- POST /api/v1/recambios/{id}/consumo    (consumo por OT)
    |-- GET  /api/v1/recambios/stock-alerts    (alertas stock bajo)
    |-- GET  /api/v1/recambios/demand-forecast (predicciones Hadley-Whitin V569)
    |
    v
BD PaverBD (SQL Server)
    |-- master.normalized_components
    |-- recambios.spare_parts
    |-- recambios.consumption_log
    |-- recambios.purchase_orders
    |-- forecasting.demand_forecasts (V569)
    |-- ai.proposals
```

## Integracion VISI 2025 (V626-V628)

Importacion masiva de componentes desde ensamblaje VISI:
- Script: `F:\PaverOS\GrupoPaver\core\backend\scripts\visi\visi_to_paverbd_adapter.py`
- Fuente: `ASSEMBLYMANAGER.XML` (50 fields, 11 OnTable=1 obligatorios)
- Endpoint: `POST /api/v1/dies/{die_id}/components`
- Validacion: IA validador-MDCT antes de confirmar alta

```python
# Uso tipico (no interactivo, sin colision COM):
from visi_to_paverbd_adapter import VISIAdapter
adapter = VISIAdapter(die_id=2395, token=os.getenv("PAVERBD_TOKEN"))
result = adapter.import_and_validate()
# result: {imported: N, validated: N, errors: [...]}
```

## Integracion SAGE (V626)

Exportacion pedidos de compra recambios a SAGE:
- Endpoint: `POST /api/v1/sage/purchase-orders`
- Sincronizacion: bidireccional (PO creada en PaverBD -> SAGE, facturas SAGE -> PaverBD)
- Frecuencia: en tiempo real (evento BD) + reconciliacion nocturna

## Integracion IoT (V627-V628)

Sensores almacen recambios:
- Lectores RFID en salidas de almacen (consumo automatico)
- Bascula IOT para componentes a granel (muelles, tornillos)
- API: `POST /api/v1/iot/almacen-recambios/consumo`

## Referencia endpoints completa

```sql
-- Ver todos los endpoints activos del modulo recambios
SELECT e.method, e.path, e.description, e.auth_required, e.rls_applied
FROM api.registered_endpoints e
WHERE e.module = 'recambios'
AND e.is_active = 1
ORDER BY e.method, e.path;
```

## Referencias

- session_2026_05_31_sprint_concilio_audit_automotive.md (V626-V628 IoT)
- project_paveros_visi_integration_2026_05_22.md
- project_paveros_visi_plantilla_recanvis.md
- 09-IA-Local/prompts/visi-import.md (en subcaja Mecanizados)
