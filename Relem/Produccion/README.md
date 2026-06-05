# Relem / Produccion

**Propietario**: Relem/Produccion.

## Que posee (SSoT)

- Planning produccion Relem (fabricacion componentes).
- OEE planta Relem.
- Reporting produccion Relem.
- Subcontratacion cuando excede capacidad.

## Que **consulta** desde otras cajas (no copia)

- **Diseno componente**: lo consulta en `Paver/Ingenieria/` (cuando el componente es para troquel Paver). Via BD `engineering.die_components`. NUNCA copia el plano a Relem.
- **Recambios criticos del troquel**: los consulta en `Paver/Ingenieria/Recambios/`. Via BD.

## Datos vivos en BD

- `SELECT * FROM production.production_orders WHERE company_id = 30`
- `SELECT * FROM production.press_runs WHERE company_id = 30`

## KPIs

- OEE planta Relem, lead time, % rechazo, on-time delivery.

## Conexiones

- Paver (cliente principal interno).
- Fontime (subcontratacion ocasional).
- Calidad Relem (control linea).

## IA local

Replica `../../Paver/Ingenieria/IAs-Locales/IA-Relem/` corre en cajas fisicas Relem.
