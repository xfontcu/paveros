# Paver / Administracion / Compras

**Propietario**: Paver/Administracion/Compras.

## Que posee (SSoT)

- Maestro proveedores (`master.suppliers`).
- Politica Kraljic (V595/V617) - 4 cuadrantes (apalancamiento, estrategico, cuello, no critico).
- MOQ, plazo entrega, condiciones por proveedor.
- Compliance REACH (V622), 3TG (V623), CBAM (V624), conflict minerals.
- Auditorias proveedores (frecuencia segun cuadrante).

## Datos vivos en BD

| Tabla | Schema | Concepto |
|---|---|---|
| `suppliers` | `master` | Proveedores con Kraljic |
| `supplier_audits` | `master` | Resultados auditorias |
| `reach_substances` | `compliance` | REACH/SVHC |
| `tg_minerals` | `compliance` | 3TG conflict-free |
| `cbam_emissions` | `compliance` | CBAM emisiones |

## KPIs

- Coverage Kraljic (% proveedores cuadrante mapeado), SVHC % declarado, on-time delivery proveedor.

## Procesos clave

- Alta proveedor - homologacion (cuestionario IATF) - clasificacion Kraljic - auditoria.
- Renovacion contratos anual.
- Solicitud declaracion REACH/3TG/CBAM.

## Conexiones

- Calidad (homologacion + inspeccion entrante).
- Produccion (stock seguridad de materia prima).
- Ingenieria (BOM componentes que requieren compra).
