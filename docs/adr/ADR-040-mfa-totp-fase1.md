# ADR-040 — MFA TOTP (Fase 1 del plan de excelencia auditable)

- **Status:** `accepted` (implementación en backend y frontend; **flag apagado por defecto**; migración V655 pendiente de aplicar)
- **Fecha decisión:** 2026-12-03
- **Autor(es):** Equipo PaverOS (Fase 1)
- **Concilio relevante:** no requiere (control técnico con referencia normativa: VDA ISA / ISO 27001 A.5.17, A.8.5)
- **Relacionado:** ADR-039 (corrección de afirmaciones)

## Contexto y problema

PaverOS no tenía MFA real. Lo que existía era:

1. Un endpoint `GET /auth/mfa-status` que consultaba `dome_iam.mfa_enrollments`, **tabla que no existe en ninguna migración**.
2. Dos endpoints `POST /auth/mfa-enroll` y `POST /auth/mfa-disable` en `isa95_vda.py` que:
   - guardaban el secreto **en claro** (`secrets.token_hex`),
   - marcaban MFA como activo **sin verificar ningún código**,
   - permitían desactivarlo a **cualquier usuario de nivel 1 sin código**.
3. La página `frontend/src/pages/MfaSetup.tsx` **simulaba el resultado** cuando la API fallaba: aceptaba el código `123456`, devolvía el secreto fijo `JBSWY3DPEHPK3PXP` y mostraba "desactivado" sin llamar a nada. Ofrecía además métodos email y SMS que no existían.
4. `get_current_user` aceptaba **cualquier JWT con `sub` y `staff_id`**, incluidos los refresh tokens. Un refresh token valía como sesión de acceso.

## Decisión drivers

- TISAX exige MFA para acceso privilegiado y remoto.
- Ningún factor puede declararse activo sin prueba de posesión.
- El secreto TOTP en reposo debe estar cifrado.
- No bloquear al único administrador operativo por un despliegue a medias.

## Opciones consideradas

1. **Integrar un proveedor externo de MFA** — descartada en esta fase: añade dependencia de terceros y coste; se revisa en Fase 3.
2. **TOTP propio (RFC 6238) con stdlib + Fernet** — elegida: sin dependencias nuevas de MFA, verificable con vectores oficiales.
3. **WebAuthn/FIDO2** — descartada en esta fase: ya existían endpoints `fido2/*` devueltos como 410 (retirados); requiere más trabajo de frontend.

## Decisión

**Elegida: opción 2.** Detalles:

### Backend

- `app/core/mfa_totp.py`: HOTP/TOTP (HMAC-SHA1, 6 dígitos, paso 30 s, ventana ±1), anti-replay con `last_counter`, cifrado Fernet del secreto, tokens intermedios con `token_type="mfa"` y scope `verify` | `enroll` (caducidad 5 min).
- `app/api/routes/mfa.py`: `GET /auth/mfa/status`, `POST /auth/mfa/enroll/start`, `POST /auth/mfa/enroll/confirm`, `POST /auth/mfa/verify`, `POST /auth/mfa/disable`. Prefijo `/api/v1`.
- `app/api/routes/auth.py`: la emisión de sesión se extrae a `_issue_session` (compartida por `/login` y `/auth/mfa/verify`). Gate MFA:
  - usuario con TOTP activo → `{"mfa_required": true, "mfa_token": ...}` **sin cookies**;
  - rol con `security_level >= MFA_REQUIRED_MIN_SECURITY_LEVEL` sin TOTP → 403 `mfa_enrollment_required` con `enroll_token`.
- `app/api/dependencies.py`: `get_current_user` rechaza tokens cuyo `token_type` no sea `access` (o ausente). Cierra el uso de refresh tokens y tokens MFA como sesión.
- Bloqueo por intentos: `MFA_MAX_FAILED_ATTEMPTS` (5) → bloqueo `MFA_LOCKOUT_MINUTES` (15). Límite de peticiones en `rate_limit.py`.
- Verificación concurrente: el `UPDATE` condicional sobre `last_counter` garantiza que dos peticiones con el mismo código no pasen ambas.
- **Eliminados**: `isa95_vda.py` (placeholder `mfa-status`, `mfa-enroll`, `mfa-disable`).

### Configuración (`app/config.py`, `.env`)

| Variable | Default | Función |
|----------|---------|---------|
| `MFA_ENABLED` | `false` | Activa el gate en login. Apagado = login sin cambios. |
| `MFA_ENCRYPTION_KEY` | vacío | Clave Fernet. Sin clave, el enrolamiento se rechaza (fail-closed). |
| `MFA_REQUIRED_MIN_SECURITY_LEVEL` | `5` | Nivel desde el que MFA es obligatorio. |
| `MFA_MAX_FAILED_ATTEMPTS` | `5` | Intentos antes de bloqueo. |
| `MFA_LOCKOUT_MINUTES` | `15` | Duración del bloqueo. |

Generar la clave: `python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"`. **Guardarla fuera del repositorio** (gestor de secretos).

### Base de datos

- `database/migrations/V655_mfa_totp_enrollments.sql`: crea `dome_iam.mfa_totp_enrollments` con índice único filtrado (un solo TOTP activo por usuario). **No aplicada**.
- Sin FK a `box00_adn.staff`: no encontré el `CREATE TABLE` de esa tabla en el repo, así que no puedo verificar el tipo de su PK. Pendiente.

### Frontend

- `MfaSetup.tsx`: sin datos simulados. Errores de API visibles. Solo TOTP. Desactivar exige código TOTP actual.
- Historial de desafíos MFA: sin endpoint todavía, se muestra vacío.

## Verificación

- `backend/tests/test_mfa_totp.py`: vectores oficiales RFC 6238 (SHA1, 8 dígitos), ventana, anti-replay, formato, cifrado fail-closed, scope de tokens, default `MFA_ENABLED=false`.
- `backend/tests/test_mfa_login_flow.py`: login sin MFA emite sesión igual que antes; con TOTP devuelve challenge sin cookies; rol privilegiado sin TOTP recibe 403; token MFA y refresh token rechazados como sesión.
- Resultado: **34/34 pasan** en el entorno de prueba (ver salvedades).
- Arranque de la aplicación: rutas MFA registradas; rutas legadas ausentes.
- `frontend`: `tsc --noEmit` sin errores; `eslint` limpio en `MfaSetup.tsx`.

### Salvedades de la verificación

- El entorno de prueba **no tiene SQL Server**. Las consultas nuevas no se han ejecutado contra BD real. Las pruebas de flujo usan dobles.
- `pyodbc` no compila aquí. Los tests que importan `auth` usan un stub de `pyodbc` **solo si el driver real no está instalado**.
- **No se ha probado el flujo de extremo a extremo** (enrolar con app TOTP real, login con segundo factor).

## Consecuencias

### Positivas

- MFA real con prueba de posesión, secreto cifrado, anti-replay y bloqueo.
- Cierra la escalada por tokens intermedios y refresh tokens.
- Elimina la simulación en frontend y los endpoints legados inseguros.

### Negativas / Trade-offs

- **Con `MFA_ENABLED=true` el login del frontend no sabe manejar `mfa_required` ni `enroll_token`.** La pantalla de login debe implementar el segundo paso antes de activar el flag.
- Con `MFA_REQUIRED_MIN_SECURITY_LEVEL=5`, el Director tendrá que enrolar TOTP en su primer login tras activar el flag. Hay que tener el enrolamiento listo antes.
- `disable` no funciona para roles obligatorios. Un error en la configuración de niveles puede dejar a alguien sin poder desactivar, por diseño.
- La sesión que ya existe al enrolar no se re-verifica.

## Hallazgos colaterales (registrados, no resueltos aquí)

- **PyJWT** se importa en 5 módulos y no estaba declarado en ningún requirements. Añadido `PyJWT==2.9.0`.
- **Dependencias no declaradas** en `app/`: `sqlalchemy`, `pyyaml`, `redis`, `prometheus_client`, `opentelemetry`, `opencv` (`cv2`), `greenlet`. Algunas pueden estar en `try`; hay que revisarlas. Un entorno limpio puede no arrancar.
- **Rutas duplicadas** pre-existentes: `GET /rrhh/staff/{id}/onboarding`, `GET/POST /products/{id}/versions`, `GET /ppap/{id}`, `GET /ai/models`.
- **Página MfaSetup** llamaba a `/api/v2/auth/mfa-*`, rutas que nunca existieron en el backend.

## Segundo paso de login (implementado)

- `AuthContext.login` devuelve `LoginOutcome`: `ok` | `mfa_required` | `enrollment_required`.
- `AuthContext.completeMfa` canjea el código en `/auth/mfa/verify`.
- `components/MfaChallenge.tsx` gestiona verificación y enrolamiento obligatorio.
- Verificado en navegador (Playwright, API interceptada): código incorrecto muestra error; código correcto inicia sesión; enrolamiento obligatorio muestra el secreto y confirma.

## Pendientes para activar MFA

1. Aplicar V655 en un entorno de staging y verificar.
2. Generar `MFA_ENCRYPTION_KEY` y guardarla en el gestor de secretos.
3. Probar el flujo completo en staging contra backend real con app TOTP real (la verificación de navegador usó API interceptada).
5. Decidir `MFA_REQUIRED_MIN_SECURITY_LEVEL` con el Director.
6. Activar `MFA_ENABLED=true` en producción solo cuando los puntos 1–5 estén cerrados.
7. Resolver la FK a `box00_adn.staff` cuando se confirme el tipo de su PK.
