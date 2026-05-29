# ADR-016 — Real-time semafórico SSE (verde/ámbar/rojo)

**Status**: stub_v0 (esbozo — detalle pendiente próxima sesión)
**Date**: 2026-05-21
**Authors**: Opus (esbozo) + Director (especificación)
**Related**: ADR-015 (frontend adaptive), Doc Director sección 1 código semafórico

## Contexto

Doc Director sección 1: **Código de colores semafórico estricto** en toda la interfaz para estados producción, calidad, logística:

- **Verde #2ecc71**: producción en marcha dentro tolerancias o validación conforme
- **Ámbar #f1c40f**: micro-retrasos, derivas que rozan límite, alertas plazos
- **Rojo #e74c3c**: bloqueo duro — congela avance frontend hasta corrección registrada

Esto requiere actualizaciones real-time desde múltiples fuentes:
- Estado máquina (production.machine_states)
- Tolerancias calidad (quality.measurements)
- Plazos logística (logistics.shipment_eta_deviations)

## Decisión preliminar

**SSE (Server-Sent Events)** en lugar de WebSocket por simplicidad:
- HTTP estándar
- Auto-reconexión nativa browser
- Solo server→client (suficiente para semáforo)
- Compatible con cookie auth existente

Endpoint: `GET /api/v1/sse/semaphore` (mantiene conexión abierta, envía eventos al frontend).

## Esquema preliminar BD

```sql
CREATE TABLE nexus.semaphore_targets (
    id              UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    target_type     VARCHAR(30) NOT NULL,    -- 'machine','quality_measurement','shipment','workorder'
    target_id       UNIQUEIDENTIFIER NOT NULL,
    current_state   CHAR(1) NOT NULL CHECK (current_state IN ('G','A','R')),
    previous_state  CHAR(1) NULL,
    reason_i18n_key VARCHAR(80) NULL,
    triggered_at    DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
    triggered_by    UNIQUEIDENTIFIER NULL,
    company_id      UNIQUEIDENTIFIER NOT NULL,
    CONSTRAINT UX_semaphore_target UNIQUE (target_type, target_id)
);

CREATE TRIGGER trg_semaphore_state_change
ON nexus.semaphore_targets
AFTER UPDATE
AS BEGIN
    -- INSERT en nexus.event_bus → SSE worker propaga al cliente
END;
```

## Pendiente próxima sesión

- Definir worker SSE publisher (Python async generator + Service Broker queue)
- Definir cliente SSE consumer (`useSemaphore(target)` hook)
- Listar fuentes de actualización (qué TRIGGER actualizan semaphore_targets)
- Backoff strategy reconexión
- Filtros: cliente solo escucha targets visibles en su pantalla
