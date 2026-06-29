"""
Detección de errores específicos de SQL Server para degradación honesta.

Aislado y SIN dependencias (solo stdlib) para poder importarse desde los
handlers de error centrales sin riesgo de import circular.

Caso de uso principal: cuando un endpoint hace `EXEC schema.sp_x` sobre un
procedimiento almacenado que NO existe en la base de datos, SQL Server lanza
el error 2812 ("No se encontró el procedimiento almacenado" / "Could not find
stored procedure"). Eso indica una *funcionalidad no desplegada*, no un fallo
interno: la respuesta honesta es 503 (Service Unavailable / feature no
desplegada), nunca un 500 crudo.

Biblia 1 (excelencia, no parches) + obsesión #16 (no fabricar/no basura) +
obsesión #19 (QA forense: cero 500 catastróficos al operario) +
obsesión #10 (robustez). Patrón bendecido por el panel el 2026-06-19.
"""

# Marcadores de mensaje del error 2812 en los idiomas/formatos que devuelve el
# driver ODBC de SQL Server (es-ES y en-US; con y sin acento por si el driver
# normaliza la cadena).
_MISSING_PROC_MARKERS = (
    "could not find stored procedure",
    "no se encontró el procedimiento almacenado",
    "no se encontro el procedimiento almacenado",
)

# Detalle estándar que se devuelve al cliente para una feature sin desplegar.
FEATURE_NOT_DEPLOYED_DETAIL = (
    "Funcionalidad no desplegada: el procedimiento almacenado requerido no "
    "está instalado en esta base de datos."
)


def is_missing_stored_proc(exc: BaseException) -> bool:
    """Devuelve True si la excepción corresponde al error 2812 de SQL Server
    (procedimiento almacenado inexistente).

    Robusto frente a localización: comprueba el número de error y los textos
    conocidos. Nunca lanza (si no puede inspeccionar la excepción, devuelve
    False y deja que el flujo de error normal continúe).
    """
    try:
        msg = str(exc).lower()
    except Exception:
        return False
    if "2812" in msg:
        return True
    return any(marker in msg for marker in _MISSING_PROC_MARKERS)
