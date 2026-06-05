# Fontime / Produccion

**Propietario**: Fontime/Produccion.

## Que posee (SSoT)

- Planning produccion Fontime.
- OEE planta Fontime.
- Reporting produccion Fontime.

## Que **consulta** desde otras cajas (no copia)

- **Diseno componente**: lo consulta en `Paver/Ingenieria/` cuando aplica. Via BD. NUNCA copia.
- **Recambios criticos del troquel**: los consulta en `Paver/Ingenieria/Recambios/`. Via BD.

## Datos vivos en BD

- `SELECT * FROM production.production_orders WHERE company_id = 40`
- `SELECT * FROM production.press_runs WHERE company_id = 40`

## KPIs

- OEE planta Fontime, lead time, % rechazo, on-time delivery.

## Conexiones

- Paver (cliente principal interno).
- Relem (subcontratacion ocasional cuando excede capacidad Relem).
- Calidad Fontime (control linea).

## IA local

Replica `../../Paver/Ingenieria/IAs-Locales/IA-Fontime/` corre en cajas fisicas Fontime.
