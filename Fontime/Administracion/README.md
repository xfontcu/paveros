# Fontime / Administracion

**Propietario**: Fontime/Administracion.

## Que posee (SSoT)

- Direccion Fontime + funciones soporte propias.
- Comercial Fontime.
- Compras Fontime.
- Finanzas Fontime (cierre separado).
- RRHH Fontime.

## Que **consulta** (no posee, no copia)

Cuando Administracion Fontime necesita info de:

- **Ingenieria** (proyectos, planos, catalogo recambios): consulta `../../Paver/Ingenieria/` via BD. No copia.
- **IAs locales**: el modelo corre localmente en cajas Fontime pero el master vive en Paver/Ingenieria/IAs-Locales (sync mesh ADR-036).

## Datos vivos en BD

- `SELECT * FROM box00_adn.departments WHERE company_id = 40`
- `SELECT * FROM master.suppliers WHERE company_id = 40`
- `SELECT * FROM commercial.customers WHERE company_id = 40`

## KPIs

- Ingreso Fontime, margen Fontime, On Time delivery Fontime.
