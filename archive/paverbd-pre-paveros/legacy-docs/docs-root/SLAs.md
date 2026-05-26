# PaverBD — Service Level Agreements (Interno)

> Estos SLAs son **internos** entre el equipo IT/desarrollo y los stakeholders
> de Páver/Fontime/Relem. Pueden negociarse según criticidad.

## Disponibilidad (uptime)

| Componente | Target | Medición |
|---|---|---|
| API backend `/health` | 99.5% mensual | Prometheus `up{job=...}` |
| Frontend SPA | 99.5% mensual | Nginx access log 2xx ratio |
| SQL Server | 99.9% mensual | Servicio Windows |
| Workers background | 99% mensual | `paverbd_worker_up` |

Margen mensual: ~3.6 horas para 99.5% / ~43 minutos para 99.9%.

## Performance

| Endpoint | Latencia p95 | Latencia p99 |
|---|---|---|
| GET `/api/v1/dashboard/summary` | ≤ 400ms | ≤ 1.0s |
| GET `/api/v1/dies` | ≤ 400ms | ≤ 1.0s |
| GET `/api/v1/work-orders` | ≤ 400ms | ≤ 1.0s |
| POST `/api/v1/auth/login` | ≤ 800ms | ≤ 2.0s |
| POST `/api/v1/oms/checkin` | ≤ 500ms | ≤ 1.5s |
| POST `/api/v1/oms/heartbeat` | ≤ 200ms | ≤ 500ms |

## RTO / RPO (Recovery)

- **RTO** (tiempo recuperación): 1 hora tras detección de incidente
- **RPO** (pérdida máxima de datos): 15 minutos (backup LOG cada 15min)
- **Drill DR**: domingo a las 03:00 con validación de invariantes

## Soporte (severidad de tickets)

| Severidad | Definición | Respuesta inicial | Resolución |
|---|---|---|---|
| **P1** | Producción caída, datos perdidos | 15 min | 4 horas |
| **P2** | Función crítica afectada, workaround disponible | 1 hora | 1 día laboral |
| **P3** | Bug no crítico, mejora | 1 día laboral | 1 sprint (2 semanas) |
| **P4** | Cosmético, feature request | 1 semana | Backlog |

## Mantenimiento programado

- Domingos 03:00–05:00 ventana de mantenimiento (notificar ≥48h antes)
- Sin downtime planificado entre lunes-viernes 06:00–22:00 (turnos productivos)

## Métricas de soporte

- **MTTR** (Mean Time To Recover): objetivo < 1 hora
- **MTBF** (Mean Time Between Failures): objetivo > 30 días
- **Adoption rate** kiosko/operarios: objetivo > 90% activos semanales

## Excepciones documentadas

- Mantenimiento SQL Server (índices, stats): mensual
- Renovación cert TLS: automática (Let's Encrypt) o anual (cert empresa)
- Backups OFF-SITE: semanales (jueves 22:00)
