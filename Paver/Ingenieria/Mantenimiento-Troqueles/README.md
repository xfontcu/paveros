# Paver / Ingenieria / Mantenimiento-Troqueles

**Propietario**: Paver/Ingenieria/Mantenimiento-Troqueles.

Distinto a Mantenimiento-Industrial (que vive en `../../Administracion/Mantenimiento-Industrial/`). Aqui se mantienen los **troqueles** (utillaje), no la planta.

## Que posee (SSoT)

- Plan mantenimiento preventivo de cada troquel (por golpes, por horas, por tiempo).
- Historico de mantenimientos por troquel.
- Plan recambios criticos por troquel (stock seguridad, MTBF).
- Diagnostico predictivo (IA-Mantenimiento-Troqueles).
- F27 (Taller utillajes) - control mantenimiento.

## Datos vivos en BD

| Tabla | Schema | Concepto |
|---|---|---|
| `die_maintenance_plans` | `engineering` | Plan preventivo troquel |
| `die_work_orders` | `engineering` | OTs troquel |
| `die_spare_parts_critical` | `engineering` | Recambios criticos por troquel (link a Recambios) |
| `die_lifecycle_states` | `engineering` | Estados ciclo vida troquel |

## KPIs

- MTBF troquel, MTTR troquel, # troqueles en mantenimiento ahora, # recambios criticos sin stock seguridad.

## Conexiones

- Recambios (alimenta plan recambios criticos).
- Mecanizados (cuando troquel requiere rectificado/HMC).
- Produccion (parada planificada).
- Calidad (PPAP afectado si cambio significativo).

## IA local

`../IAs-Locales/IA-Mantenimiento-Troqueles/` - diagnostico predictivo + recomendacion preventiva.
