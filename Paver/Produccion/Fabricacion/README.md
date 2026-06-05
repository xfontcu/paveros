# Paver / Produccion / Fabricacion

**Propietario**: Paver/Produccion/Fabricacion.

Corazon de Paver - estampacion en prensas progresivas y de corte fino.

## Que posee (SSoT)

- Planning estampacion (orden produccion - prensa - troquel).
- OEE en tiempo real prensas (caja-22).
- Tonnage gate (V644 + worker 17 - control sobrecarga troquel).
- Reporting consumo material (eta - mermas).
- Setup change overs (SMED).

## Datos vivos en BD

| Tabla | Schema | Concepto |
|---|---|---|
| `production_orders` | `production` | Orden produccion |
| `press_runs` | `production` | Run real en prensa (tonnage, golpes) |
| `tonnage_gates` | `production` | Gate sobrecarga (V644) |
| `setup_changes` | `production` | SMED + tiempo cambio |

## KPIs

- OEE (Availability x Performance x Quality), golpes/dia, tiempo cambio medio, % material aprovechado.

## Conexiones

- Mantenimiento-Industrial (paradas planta).
- Mantenimiento-Troqueles (cambio troquel).
- Calidad (control en linea + NCR).
- Desengrase (entrada material) y Expediciones (salida pieza).

## IA local

`../../Ingenieria/IAs-Locales/IA-Fabricacion/` - prediccion OEE + alerta tonnage.
