# Paver / Produccion / Expediciones

**Propietario**: Paver/Produccion/Expediciones.

## Que posee (SSoT)

- Planning expedicion (pedido - lote - transportista - cliente).
- Packing list + albaran.
- Control INCOTERMS + documentacion aduanas.
- Tracking entregas.
- KPI On Time In Full (OTIF).

## Datos vivos en BD

| Tabla | Schema | Concepto |
|---|---|---|
| `shipments` | `logistics` | Expedicion |
| `packing_lists` | `logistics` | Packing list |
| `delivery_status` | `logistics` | Tracking real |
| `customs_documents` | `logistics` | Aduanas cuando aplica |

## KPIs

- OTIF (On Time In Full), tiempo medio Pre-Carga, # incidencias transporte.

## Conexiones

- Fabricacion (pieza terminada lista).
- Comercial (INCOTERMS + cliente).
- Compras (transportista contratado).
