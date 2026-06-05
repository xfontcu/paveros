# Paver / Produccion

**Propietario**: Paver/Produccion.

## Subcajas

| Carpeta | Rol |
|---|---|
| `Fabricacion/` | Estampacion en prensas (corazon Paver) |
| `Desengrase/` | Proceso quimico desengrase (pre/post estampacion) |
| `Expediciones/` | Logistica salida cliente |

## Datos vivos en BD

- `SELECT * FROM box00_adn.departments WHERE company_id = 20 AND code IN ('DEPT-PROD','LOG')`

## KPIs agregados

- OEE planta Paver, on-time delivery, % rechazo proceso, golpes/dia.

## Conexiones

- Ingenieria (recibe diseno + plan control).
- Calidad (NCR + control en linea).
- Mantenimiento-Industrial (paradas planta).
- Comercial (pedido / orden produccion).
