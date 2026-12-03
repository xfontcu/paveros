# ADR-041 — Dependencias declaradas y guardia de CI

- **Status:** `accepted`
- **Fecha decisión:** 2026-12-03
- **Autor(es):** Equipo PaverOS (Fase 1 del plan de excelencia auditable)
- **Relacionado:** ADR-040 (MFA), que detectó PyJWT sin declarar

## Contexto y problema

El código de `backend/app/` importaba paquetes de terceros que no estaban en ningún `requirements`. Un entorno limpio podía no arrancar, y nada en CI lo detectaba. Eso es un problema de reproducibilidad, y en auditoría (TISAX / ISO 27001 A.8.8 gestión de vulnerabilidades, y trazabilidad de componentes) se pregunta justo por eso: qué software exacto se ejecuta.

## Método

1. **Escaneo estático** (AST) de todos los imports de terceros en `app/`.
2. **Prueba empírica**: venv limpio con solo lo declarado en `requirements.txt`, e importación de `app.main`. Cada `ModuleNotFoundError` se registró y se instaló por separado para encontrar la siguiente capa.
3. **Clasificación por contexto** de cada import: módulo (crítico si se carga al arrancar), `try` (opcional con fallback) o función (perezoso).

El escaneo estático solo no basta: marca imports que nunca se ejecutan. La prueba empírica dice qué rompe de verdad.

## Hallazgos y decisiones

### Obligatorios (rompen el arranque sin ellos) — declarados

| Paquete | Versión fijada | Motivo |
|---------|----------------|--------|
| `sqlalchemy[asyncio]` | 2.1.9 | `gap1_service.py` lo importa a nivel de módulo; arrastra `greenlet` |
| `opencv-python-headless` | 5.1.0.95 | `qr_decode.py` lo importa a nivel de módulo |
| `pyyaml` | 6.0.4 | Usado en workers; antes llegaba solo como dependencia transitiva de `uvicorn[standard]` |
| `PyJWT` | 2.9.0 | Importado en 5 módulos (ya en ADR-040) |

Las versiones fijadas son las instaladas y verificadas con `app.main` importando en un venv limpio.

### Opcionales (solo rompen una funcionalidad) — `requirements-optional.txt`

Redis (rate limit compartido), pandas / reportlab / pypdf2 (informes e IA), pillow / pymupdf / pytesseract (productos), watchdog (VISI), zxcvbn (medidor de contraseñas), cadquery (CAD), OpenTelemetry (trazas, con aviso en log si faltan), pywin32 (solo Windows, COM con VISI).

Cada línea documenta qué funcionalidad necesita el paquete.

### Excepciones documentadas

- **`pythonocc-core` (OCC)**: import dentro de `try` en `geometry_service.py`. Se instala con conda, no con pip en Linux. Sin él, la ruta OCC queda desactivada.

### Código muerto eliminado

- **`app/services/observability_service.py`** (595 líneas): no tenía ningún importador en el repo. Era la única razón para declarar `prometheus_client`. Eliminado con `git rm`.

### Falso positivo corregido (VISI)

El escaneo marcó `visi_full_extract` y `visi_to_paverbd_adapter` como dependencias no declaradas. Investigado: son scripts en `backend/scripts/visi/` que la ruta añade a `sys.path` al importar (`visi_import_v479.py:42`). El import funciona. **No se cambió la ruta.** La guardia reconoce `backend/scripts/` como código local.

## Guardia de CI

`backend/scripts/check_declared_deps.py` falla si un import de terceros en `app/` no está en `requirements.txt` ni en `requirements-optional.txt`. Se ejecuta en `.github/workflows/ci.yml` tras la instalación. Un import nuevo sin declarar ya no llega a producción sin que CI lo marque.

## Verificación

- Venv nuevo instalado **solo** desde `requirements.txt` + `requirements-optional.txt` (sin pywin32 ni pythonocc): instalación correcta, `app.main` importa.
- `tests/test_mfa_totp.py` + `tests/test_mfa_login_flow.py`: 34/34 pasan en ese venv.
- Guardia: exit 0.

### Salvedades

- **Python 3.11 (CI) no se ha probado aquí.** La verificación se hizo con Python 3.13. `opencv-python-headless` 5.x y `sqlalchemy` 2.1 deben comprobarse en 3.11 antes de fusionar.
- Los tests de seguridad movidos (`tests/security/`) no se ejecutaron contra BD: requieren SQL Server.

## Cambios de estructura

- `app/security/test_rls_endpoints.py` y `test_sql_injection_prevention.py` movidos a `tests/security/`. Eran tests dentro del paquete de producción y importaban `pytest`, que no está en producción.

## Pendiente (no resuelto aquí)

1. **Dos ficheros de requirements divergen**: `requirements-ci.txt` (CI, Python 3.11) y `requirements.txt` (3.13). Deberían generarse desde una única fuente (p. ej. `requirements.in` + `pip-compile`).
2. **`paveros-ci.yml`** instala `pyyaml` a mano en un paso separado: parche de la falta de declaración, ya cubierto aquí. Se puede eliminar ese paso.
3. **Dependencias sin versión fijada**: `pythonocc-core`.
4. **Escaneo de vulnerabilidades**: `weekly-audit.yml` ejecuta `safety` con `|| true`, es decir, nunca falla. Hay que hacerlo bloqueante para críticas.
5. **Rutas VISI con rutas Windows hardcodeadas** (`F:/PaverOS/storage/...`). No es dependencia, pero afecta a portabilidad.
