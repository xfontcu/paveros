"""V703 RLS fail-open fix — re-export del helper `set_admin_session_context`.

Sonnet MM publicó la implementación canónica en `app.database`. Este módulo
re-exporta para consumers que esperan el path `app.utils.session_admin`
(tests Sonnet OO + posibles consumers futuros).

DRY-clean: una sola implementación en `app.database`, este módulo solo
proporciona path alternativo para descubrimiento estable.

Uso:
    from app.utils.session_admin import set_admin_session_context
    set_admin_session_context(pyodbc_conn)
"""

from app.database import set_admin_session_context

__all__ = ["set_admin_session_context"]
