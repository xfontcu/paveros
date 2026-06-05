# Relem / Administracion

**Propietario**: Relem/Administracion.

## Que posee (SSoT)

- Direccion Relem + funciones soporte propias.
- Comercial Relem (pedidos, ofertas componentes).
- Compras Relem (proveedores propios Relem).
- Finanzas Relem (cierre contable separado).
- RRHH Relem (plantilla, formacion, EPI).

## Que **consulta** (no posee, no copia)

Cuando Administracion Relem necesita info de:

- **Ingenieria** (proyectos, planos, catalogo recambios): consulta `../../Paver/Ingenieria/` via BD. No copia.
- **IAs locales**: el modelo corre localmente en cajas Relem pero el master vive en Paver/Ingenieria/IAs-Locales (sync mesh ADR-036).

## Datos vivos en BD

- `SELECT * FROM box00_adn.departments WHERE company_id = 30`
- `SELECT * FROM master.suppliers WHERE company_id = 30`
- `SELECT * FROM commercial.customers WHERE company_id = 30`

## KPIs

- Ingreso Relem, margen Relem, On Time delivery Relem.
