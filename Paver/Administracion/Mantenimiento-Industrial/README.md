# Paver / Administracion / Mantenimiento-Industrial

**Propietario**: Paver/Administracion/Mantenimiento-Industrial.

Distinto a Mantenimiento-Troqueles (que vive en Paver/Ingenieria/Mantenimiento-Troqueles/).
Esta caja es mantenimiento **de planta** - prensa, edificios, instalaciones.

## Que posee (SSoT)

- Plan mantenimiento preventivo prensas estampado (orden 100t-2000t).
- Plan mantenimiento edificios (electrico, climatizacion, ITV).
- Inventario activos planta (no troqueles).
- Calibracion no-metrologia (la metrologia esta en Calidad).
- OTs de mantenimiento de planta.

## Datos vivos en BD

| Tabla | Schema | Concepto |
|---|---|---|
| `assets` | `maintenance` | Activos planta (no troqueles) |
| `maintenance_plans` | `maintenance` | Planes preventivos |
| `work_orders` | `maintenance` | OTs (con filtro asset_type) |
| `calibrations` | `metrology` | Solo no-metrologia |

## KPIs

- MTBF prensas, MTTR planta, % OTs preventivas vs correctivas, coste mantenimiento / coste produccion.

## Conexiones

- Produccion (parada planificada vs no planificada).
- Compras (recambios consumibles - los criticos los gestiona Ingenieria/Recambios).
- Calidad (calibracion equipos metrologia - ahi pasa a Calidad).
