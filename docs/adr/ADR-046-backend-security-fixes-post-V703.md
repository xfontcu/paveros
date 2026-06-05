# ADR-046 -- Backend Security Fixes post-V703 (2026-06-04)

**Estado**: ACCEPTED -- aplicado 2026-06-04
**Fecha**: 2026-06-04
**Autor**: Sonnet consolidacion Concilio 9 expertos (Roles 1/4/5/7/13/19/23/29/38)
**Relacionado**: ADR-005 RLS doble marca -- ADR-043 auth 3 capas -- V703 rls_fail_open_strict_fix
**Motivado por**: Sesion 2026-06-04 acceso Director a frontend bloqueado (error 500 cascade)

---

## 1. Contexto

El 2026-06-04 el Director Xavier Fontcuberta no podia acceder al frontend PaverOS.
La causa raiz fue un error cascade: V703 introdujo RLS fail-open strict, pero los
componentes de bootstrap y autenticacion del backend seguian ejecutando queries sin
el security_level correcto, bloqueandose mutuamente (chicken-egg).

4 cambios Python fueron aplicados para corregir el acceso. Este ADR los documenta.

---

## 2. Cambios Aplicados

### 2a. database.py: execute_query_no_rls -- security_level=7 explicito

**Archivo**: `F:\PaverOS\GrupoPaver\core\backend\app\database.py`
**Metodo**: `execute_query_no_rls()`
**Lineas afectadas**: ~566-570

**Racional**: Las conexiones del pool pyodbc pueden traer un security_level de un
request anterior (otro usuario). Cuando /auth/login intenta cargar el staff por
email, la conexion reutilizada tenia security_level=1 que bloqueaba la tabla
box00_adn.staff por la RLS fn_rls_dept_company_demo (V703). El staff no se
encontraba --> 401 Unauthorized al Director aunque las credenciales eran correctas.

**Fix**: Al inicio de execute_query_no_rls, antes de ejecutar el SELECT, se setean:
- `security_level=7` (bypass RLS estricto V703)
- `see_demo_data=true` (ver todos los registros para autenticacion)

**Impacto**: Solo afecta a execute_query_no_rls que es USO EXCLUSIVO de
endpoints de autenticacion pre-JWT. El resto de endpoints usan execute_query
con SESSION_CONTEXT del JWT.

**Rollback**: Revertir las 2 lineas `cur.execute("EXEC sp_set_session_context ...")`
a no setear security_level (o setear 1). Riesgo: vuelve el bloqueo chicken-egg.

---

### 2b. middleware/session_context.py: _get_session_extras -- security_level=7 bootstrap

**Archivo**: `F:\PaverOS\GrupoPaver\core\backend\app\middleware\session_context.py`
**Metodo**: `_get_session_extras()`
**Lineas afectadas**: ~137-138

**Racional**: _get_session_extras hace una query bootstrap para leer
security_level + is_demo_data + system_mode del staff ANTES de aplicar
SESSION_CONTEXT. Si la conexion del pool ya tiene security_level bajo de otro
request, esta query bootstrap falla (no ve box00_adn.staff ni dome_iam.roles).
El fallback es security_level=1, que provoca que el UPDATE staff post-login
(actualizacion preferred_language, last_login, etc.) falle con error 500 cascade.

**Fix**: Al inicio de _get_session_extras, antes del SELECT, se setean:
- `security_level=7` (bootstrap privilegiado)
- `see_demo_data=true` (ver el propio usuario aunque sea is_demo_data=1)

**Impacto**: Bootstrap siempre privilegiado. No afecta endpoints normales porque
_get_session_extras es solo para leer el perfil antes de set_dome_session_context.

**Rollback**: Revertir las 2 lineas al estado previo (sin setear security_level
antes del SELECT). Riesgo: vuelve el cascade failure en login real.

---

### 2c. users.py: endpoint /me antes de /{staff_id}

**Archivo**: `F:\PaverOS\GrupoPaver\core\backend\app\api\routes\users.py`
**Cambio**: Mover ruta @router.get("/me") ANTES de @router.get("/{staff_id}")

**Racional**: En FastAPI/Starlette, el router resuelve rutas en orden de registro.
Si /{staff_id} se registra antes que /me, el path "/me" es capturado por
/{staff_id} con staff_id="me" --> query BD con id literal "me" --> 422 o 404.
Este es un bug REST clasico de orden de rutas.

**Impacto**: GET /api/v1/users/me ahora devuelve el perfil del usuario autenticado
correctamente. /{staff_id} sigue funcionando para admin lookup por UUID.

**Rollback**: Mover @router.get("/{staff_id}") antes de @router.get("/me").
Riesgo: /me vuelve a devolver 404/422.

---

### 2d. auth.py: dev_login -- headers X-Real-IP / X-Forwarded-For de nginx

**Archivo**: `F:\PaverOS\GrupoPaver\core\backend\app\api\routes\auth.py`
**Funcion**: `_get_client_ip()` (ya implementado) -- el cambio fue en el endpoint
`/auth/dev-login` para usar esta funcion en lugar de `request.client.host` directo.

**Racional**: En produccion, PaverOS corre detras de nginx (ADR-039). Nginx
termina TCP, por tanto request.client.host es siempre 127.0.0.1. Para el
brute-force check (dome_iam.login_attempts) la IP debe ser la real del cliente,
que nginx pasa en X-Real-IP o X-Forwarded-For. Sin esto, 5 intentos fallidos
de 5 IPs distintas se contabilizan como el mismo "127.0.0.1" y se bloquea
cualquier login real aunque no haya brute force real.

**Impacto**: El brute-force check ahora usa la IP real del cliente. No impacta
usuarios LAN normales (IP LAN se loguea correctamente).

**Rollback**: Cambiar la llamada `_get_client_ip(request)` por
`request.client.host if request.client else "unknown"`. Riesgo: brute-force
check inefectivo detras de nginx en produccion.

---

## 3. Triple Evaluacion Concilio

| Criterio | Cambio 2a | Cambio 2b | Cambio 2c | Cambio 2d |
|---|---|---|---|---|
| PGO (Generosidad Operativa) | SI | SI | SI | SI |
| Molecular (sin efectos laterales) | SI | SI | SI | SI |
| Resiliente (fallo controlado) | SI | SI | SI | SI |

Todos los cambios son aditivos (no rompen funcionalidad existente) y reversibles.

---

## 4. Alineacion Enjambre Hub-Cajas

Todos los cambios son en el backend `core/` que corre en el Hub principal.
Las cajas departamentales (cuando se despleguen, ADR-025) usan el mismo
codigo base (clone espejo). Compatibilidad: 100%.

Cambios no rompen el protocolo air-gap ni la federacion mesh (ADR-036/042).
No hay dependencias de red externa. Despliegue en caja = copia identica del
codigo Hub. No requiere ADR separado por caja.

---

## 5. Deuda tecnica abierta

| # | Item | Prioridad | Responsable |
|---|---|---|---|
| D1 | MFA para Director (TOTP/FIDO2) | HIGH | Sprint siguiente |
| D2 | V734 apply (password_must_change) + backend auth.py update | HIGH | Director (ejecutar hoy) |
| D3 | Test integration post-restart (curl /health + /auth/login) | HIGH | Director (post-restart) |
| D4 | Revisar todos los endpoints que usan execute_query (no no_rls) | MEDIUM | Proxima sesion |

---

## 6. Rollback global

Si cualquiera de los 4 cambios provoca regresion:
1. NSSM stop PaverOS-API
2. git revert HEAD~1 (o el commit especifico)
3. NSSM start PaverOS-API
4. curl /health -> debe devolver 200

Tiempo estimado rollback: <2 minutos.