# PaverOS — Backend

API FastAPI en Python que sirve la lógica de negocio en runtime para la aplicación Frontend, kioskos de planta y sistemas externos (PLC, MQTT, integraciones).

## Stack

- Python 3.11+
- FastAPI 0.115
- Pydantic v2
- pyodbc (conexión a `PaverBD` vía Microsoft ODBC Driver 17)
- JWT + MSAL para autenticación
- WebAuthn + cbor2 para firma criptográfica de operario
- paho-mqtt para bridge IoT

## Qué entra aquí

- `app/main.py` — punto de entrada FastAPI
- `app/api/routes/` — endpoints organizados por dominio (auth, phases, manufacturing_orders, etc.)
- `app/schemas/` — Pydantic models de entrada/salida
- `app/services/` — lógica de negocio reutilizable
- `app/middleware/` — audit, security headers, rate limiting, sanitize
- `app/workers/` — workers asíncronos (event, telemetry, health monitor)

## Qué NO entra aquí

- Migraciones de BD → `database/migrations/`
- Configuración de despliegue → `infrastructure/`
- Tests E2E que llegan al Frontend → `frontend/tests/e2e/`
- Lógica administrativa de BD → `database/tools/` (NO se usa pyodbc para administrar BD; eso va por SSMS puro)

## Principios

1. **pyodbc solo en runtime, no en administración.** Las operaciones administrativas de BD (migraciones, drops, alters) van por `sqlcmd` / SSMS — ver `database/README.md`.
2. **`SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;`** en cualquier conexión que cree/use SPs o triggers (regla heredada del incidente V358).
3. **RLS context obligatorio.** Cada request establece `sp_set_context(@company_id, @staff_id)` antes de cualquier query funcional, vía `SessionContextMiddleware`.
4. **Sin lógica de migración en el código del backend.** Si una nueva feature necesita un cambio de schema, se crea V### en `database/migrations/` y se aplica por el pipeline antes de tocar el backend.

## Cómo arrancar en desarrollo

```powershell
# Desde F:/PaverOS/backend/
python -m uvicorn app.main:app --host 127.0.0.1 --port 9999 --reload
```

Variables de entorno en `.env` (no en repo; ver `.env.example`).

## Dependencia con la BD

El backend asume que `PaverBD` está en estado V### o superior según `MIN_MIGRATION_VERSION` definido en `app/config.py`. Si la BD está por debajo, el backend rehúsa arrancar con un error claro.
