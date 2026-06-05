# Paver / Administracion / Administracion-Interna

**Propietario**: Paver/Administracion/Administracion-Interna.

Engloba 4 funciones soporte que en Paver no requieren caja propia:

| Funcion | Codigo BD | Rol |
|---|---|---|
| FIN - Finanzas | FIN | Contabilidad + tesoreria + reporting SAGE |
| RRH - Recursos Humanos | RRH | Plantilla + nominas + formacion + EPI |
| LEG - Legal | LEG | Contratos + GDPR + IP + litigios |
| ITS - IT Sistemas | ITS | Infra IT (no IAs, eso es Ingenieria) |

## Que posee (SSoT)

- Cierres contables mensual / anual.
- Maestros empleado (`box00_adn.staff` - PII en BD, no en disco).
- Plan formacion + matriz polivalencia.
- Inventario equipos IT (PCs, impresoras - no servidores de IA).
- Contratos comerciales y laborales (GDPR cumplido).
- EPI por puesto.

## Datos vivos en BD

| Tabla | Schema | Concepto |
|---|---|---|
| `staff` | `box00_adn` | Personas (PII) |
| `staff_skills` | `hr` | Matriz polivalencia |
| `training_plans` | `hr` | Formacion |
| `epi_assignments` | `hr` | EPI por puesto |
| `contracts` | `legal` | Contratos |
| `assets_it` | `its` | Inventario IT (no troqueles, no AI hardware) |

## Conexiones

- Todos los departamentos (RRH alimenta a todos; FIN reporta consolidado; LEG revisa todos los contratos; ITS opera infra).
- Calidad (auditorias internas formacion + EPI + GDPR).

## GDPR

PII vive solo en BD. NUNCA en disco aqui. Norma constitucional.
