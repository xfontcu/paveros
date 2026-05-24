# PaverOS — Services

Microservicios auxiliares que se ejecutan independientes del backend FastAPI principal. Comparten BD y autenticación, pero tienen su propio ciclo de vida.

## Servicios actuales

- **mqtt-bridge** — Puente bidireccional entre brokers MQTT industriales (PLCs, SCADA) y el backend FastAPI. Traduce eventos PLC → endpoints REST y viceversa.
- **watchdog** — Vigila procesos críticos (backend, workers, conexiones PLC) y reinicia los que caen. Notifica a `notary_validations` cada reinicio.
- **workers** *(podrían moverse aquí en futuro)* — Hoy embebidos en backend (`event_worker`, `telemetry_aggregator`, `visi_watcher`, etc.); evaluar separarlos como microservicio cuando crezca la carga.

## Qué entra aquí

Cada servicio en su propia subcarpeta con:
- `README.md` propio explicando función, dependencias y arranque
- `pyproject.toml` o `package.json` independiente
- `.env.example` con variables necesarias
- `tests/` con tests unitarios + integración

## Qué NO entra aquí

- Lógica que pertenece al backend principal → `backend/`
- Endpoints HTTP de negocio → `backend/app/api/routes/`
- Despliegue → `infrastructure/`

## Principios

1. **Cada servicio es independiente desplegable**. Puede arrancarse/pararse sin afectar al resto.
2. **Comunican vía BD o HTTP**, nunca por archivos compartidos o pipes locales.
3. **Cada servicio escribe a `notary_validations` los eventos críticos** (heartbeat, errores, reinicios).
4. **Sin estado local persistente** salvo cachés temporales reconstruibles.
