# Relem / Calidad

**Propietario**: Relem/Calidad.

## Normas que aplica

- **ISO 9001** (siempre).
- **IATF 16949** (puntual segun cliente final).
- REACH si componente afectado.

## Que posee (SSoT)

- Manual calidad Relem.
- Procedimientos Relem.
- NCRs componentes Relem.
- Auditorias internas + externas Relem.
- Plan control componentes Relem.

## Datos vivos en BD

- `SELECT * FROM quality.audits WHERE company_id = 30`
- `SELECT * FROM quality.non_conformities WHERE company_id = 30`

## KPIs

- ppm cliente Relem, % auditorias pasadas, lead time cierre 8D.

## Conexiones

- Produccion Relem (NCR + control linea).
- Compras Relem (homologacion proveedor).
- Calidad Paver (para componentes Relem que entran en troquel Paver - homologacion cruzada).
