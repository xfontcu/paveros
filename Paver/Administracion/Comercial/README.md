# Paver / Administracion / Comercial

**Propietario**: Paver/Administracion/Comercial.

## Que posee (SSoT)

- Ofertas y propuestas comerciales Paver.
- Pipeline `commercial.dna_match_*` (matching auto cliente - troquel).
- Tarifas, descuentos y politica comercial.
- INCOTERMS por cliente.

## Datos vivos en BD

| Tabla | Schema | Concepto |
|---|---|---|
| `customers` | `commercial` | Clientes OEM/Tier-1 |
| `cost_estimates` | `commercial` | Estimaciones de coste |
| `dna_match_proposals` | `commercial` | DNA matching IA |
| `incoterms_by_customer` | `commercial` | INCOTERMS cliente |

## KPIs

- Win rate, conversion ofertas - pedidos, ticket medio, margen comercial.
- Query SSoT: `commercial.v_kpi_comercial`.

## Procesos clave

- **Recepcion RFQ** - estudio - propuesta - negociacion - cierre.
- **Onboarding cliente nuevo** (alta + INCOTERMS + tarifa).
- **CSR (Customer Specific Requirements)**: V637.

## Conexiones

- Calidad (para PPAP y FAI cuando cierra venta).
- Produccion (capacity check antes de cerrar).
- Ingenieria (factibilidad tecnica).
