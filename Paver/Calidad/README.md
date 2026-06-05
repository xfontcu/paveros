# Paver / Calidad

**Propietario**: Paver/Calidad. Sin subcajas.

Calidad Paver es **mas exigente** que Relem y Fontime - debe cumplir IATF 16949 automotriz.

## Normas que aplica

| Norma | Alcance |
|---|---|
| IATF 16949 | Sistema gestion calidad automotriz |
| VDA 6.3 | Auditoria proceso (alemana, exigida por OEMs alemanes) |
| PPAP | Production Part Approval Process (nivel 3 por defecto) |
| FAI - AS9102 | First Article Inspection (cuando aplica aero) |
| APQP | Advanced Product Quality Planning (con Ingenieria/Gestion-Proyectos) |
| 8D | Resolucion no conformidades |
| ISO 9001 | Base general |
| ISO 14001 | Ambiental |
| ISO/IEC 17025 | Calibracion equipos metrologia |

## Que posee (SSoT)

- Manual de calidad Paver.
- Procedimientos certificados (controlados, version, firma).
- Auditorias internas + externas + clientes.
- No conformidades + 8D abiertos.
- Plan calibracion equipos metrologia.
- AMFE producto + proceso (`amfe_detail` - FMEA).
- Plan control (control plan).
- PPAP por proyecto (5 + 13 elementos).

## Datos vivos en BD

| Tabla | Schema | Concepto |
|---|---|---|
| `audits` | `quality` | Auditorias |
| `non_conformities` | `quality` | NCRs + 8D |
| `amfe_pfmea` | `engineering` | FMEA proceso |
| `amfe_dfmea` | `engineering` | FMEA producto |
| `control_plans` | `quality` | Plan control |
| `ppap_documents` | `quality` | PPAP por proyecto |
| `calibrations` | `metrology` | Plan calibracion |

## KPIs

- ppm cliente, FTQ (first time quality), coste no calidad, on-time PPAP, % auditorias pasadas a la primera.

## Procesos clave

- Recepcion no conformidad cliente - 8D abierto - cierre verificado.
- Auditoria interna trimestral (rotacion proceso).
- Auditoria cliente (VDA 6.3 o IATF).
- Recalibracion anual equipos metrologia.

## Conexiones

- Ingenieria (FMEA + plan control desde diseno).
- Produccion (NCRs producto + audit dispatch).
- Compras (homologacion proveedores).
- Comercial (PPAP entregado cliente).

## Mision constitucional

Garantizar 0 defectos cliente sin sacrificar coste. PGO aplicado: lo proximo que pase por aqui ya esta preparado.
