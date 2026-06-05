# Paver / Ingenieria / Gestion-Proyectos

**Propietario**: Paver/Ingenieria/Gestion-Proyectos.

## Que posee (SSoT)

- Catalogo de proyectos activos (cliente, OEM, troquel, plazo).
- APQP (Advanced Product Quality Planning) - 5 fases.
- Gates de proyecto (Quote - Diseno - PPAP - SOP - Cierre).
- Lecciones aprendidas + decisiones (audit trail).
- Plan recursos por proyecto (Ingenieria + Calidad + Produccion).

## Datos vivos en BD

| Tabla | Schema | Concepto |
|---|---|---|
| `projects` | `engineering` | Catalogo proyectos |
| `project_gates` | `engineering` | APQP gates + estado |
| `project_decisions` | `engineering` | Decisiones registradas (audit) |
| `project_lessons_learned` | `engineering` | Lecciones tras cierre |

## KPIs

- On-time gates (% gates en plazo), proyectos en SOP, # lecciones registradas/cerrado.

## Procesos clave

- Apertura proyecto (commercial gana RFQ - se crea aqui).
- Gate review mensual.
- Cierre proyecto (lessons learned).

## Conexiones

- Comercial (entrega RFQ ganado).
- Calidad (APQP gates).
- Produccion (SOP).
