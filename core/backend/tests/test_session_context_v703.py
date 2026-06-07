"""Tests unitarios — V703 RLS fail-open fix (database.py session context)

Valida:
- set_dome_session_context guarda las 7 keys (5 originales + department_id + effective_token_level).
- _apply_session_context setea las 5 keys legacy + user_security_level (alias V703).
- _apply_session_context setea user_department_id_guid SI lookup BD devolvió dept.
- _apply_session_context NO setea user_department_id_guid si dept es None (staff sin assignment).
- _apply_session_context setea effective_token_level con default 'DEPT'.
- set_admin_session_context (helper workers) setea security_level=99 + user_security_level=99 + see_demo_data=true.

Sin requerir SQL Server: mock pyodbc.Connection + cursor.

CVSS 9.1 — V703_rls_fail_open_strict_fix.sql (2026-06-03 Sonnet LL Ciberseguridad).
"""
from unittest.mock import MagicMock, call
from typing import List, Tuple, Any

import pytest

from app.database import (
    set_dome_session_context,
    clear_dome_session_context,
    set_admin_session_context,
    _apply_session_context,
    _session_context,
)


# ── Helpers ─────────────────────────────────────────────────────────────────


def _make_mock_conn() -> Tuple[MagicMock, MagicMock]:
    """Crea conn + cursor mocks. Devuelve (conn, cursor)."""
    conn = MagicMock()
    cursor = MagicMock()
    conn.cursor.return_value = cursor
    return conn, cursor


def _executed_session_keys(cursor: MagicMock) -> List[Tuple[str, Any]]:
    """Extrae lista [(key, value), ...] de las llamadas a sp_set_session_context."""
    pairs: List[Tuple[str, Any]] = []
    for c in cursor.execute.call_args_list:
        # c.args = (sql, params) o (sql,)
        sql = c.args[0]
        params = c.args[1] if len(c.args) > 1 else None
        if "sp_set_session_context" in sql:
            # extraer key del SQL: @key=N'xxx'
            # parseamos crudo: split por N' y N'
            try:
                key = sql.split("N'", 1)[1].split("'", 1)[0]
            except Exception:
                continue
            # value: si hay params, primer elem; si no, parseamos @value=N'xxx'
            if params:
                value = params[0] if isinstance(params, (list, tuple)) else params
            else:
                try:
                    after_value = sql.split("@value=N'", 1)[1]
                    value = after_value.split("'", 1)[0]
                except Exception:
                    value = None
            pairs.append((key, value))
    return pairs


# ── Cleanup fixture ─────────────────────────────────────────────────────────


@pytest.fixture(autouse=True)
def _clear_ctx_after():
    """Garantiza limpieza del ContextVar entre tests."""
    yield
    clear_dome_session_context()


# ── set_dome_session_context: stored values ─────────────────────────────────


class TestSetDomeSessionContext:
    """Verifica que las 7 keys se guardan en el ContextVar."""

    def test_stores_original_5_keys(self):
        """Las 5 keys originales del middleware (pre-V703) se guardan intactas."""
        set_dome_session_context(
            user_id="user-uuid",
            company_id="comp-uuid",
            security_level=5,
            user_is_demo_data=False,
            system_mode="NORMAL",
        )
        ctx = _session_context.get()
        assert ctx is not None
        assert ctx["user_id"] == "user-uuid"
        assert ctx["company_id"] == "comp-uuid"
        assert ctx["security_level"] == 5
        assert ctx["user_is_demo_data"] is False
        assert ctx["system_mode"] == "NORMAL"

    def test_default_effective_token_level_is_DEPT(self):
        """effective_token_level default = 'DEPT' (V703 sin Sprint 3 JWT-aware)."""
        set_dome_session_context(
            user_id="u", company_id="c", security_level=1,
        )
        ctx = _session_context.get()
        assert ctx["effective_token_level"] == "DEPT"

    def test_department_id_none_by_default(self):
        """Sin lookup dept → department_id None (no se setea key en conn)."""
        set_dome_session_context(
            user_id="u", company_id="c", security_level=1,
        )
        ctx = _session_context.get()
        assert ctx["department_id"] is None

    def test_explicit_department_and_token_level(self):
        """Middleware puede pasar dept_id + token_level no-default."""
        set_dome_session_context(
            user_id="u", company_id="c", security_level=1,
            department_id="dept-uuid-aaa",
            effective_token_level="EMPRESA",
        )
        ctx = _session_context.get()
        assert ctx["department_id"] == "dept-uuid-aaa"
        assert ctx["effective_token_level"] == "EMPRESA"


# ── _apply_session_context: 5 legacy keys + alias V703 ─────────────────────


class TestApplySessionContextLegacy:
    """Verifica que las 5 keys originales del middleware se siguen seteando."""

    def test_sets_5_legacy_keys(self):
        """user_id, company_id, user_company_id_guid, security_level, see_demo_data."""
        set_dome_session_context(
            user_id="user-uuid",
            company_id="comp-uuid",
            security_level=5,
            user_is_demo_data=False,
            system_mode="NORMAL",
        )
        conn, cur = _make_mock_conn()
        _apply_session_context(conn)

        pairs = _executed_session_keys(cur)
        keys = [k for k, _ in pairs]

        assert "user_id" in keys
        assert "company_id" in keys
        # SEC-RLS-FIX (pre-V703): user_company_id_guid se setea desde company_id
        assert "user_company_id_guid" in keys
        assert "security_level" in keys
        assert "see_demo_data" in keys

    def test_see_demo_false_for_real_user_in_normal_mode(self):
        """Xavier real (is_demo_data=False) + NORMAL → see_demo_data='false'."""
        set_dome_session_context(
            user_id="u", company_id="c", security_level=7,
            user_is_demo_data=False, system_mode="NORMAL",
        )
        conn, cur = _make_mock_conn()
        _apply_session_context(conn)

        pairs = dict(_executed_session_keys(cur))
        assert pairs["see_demo_data"] == "false"

    def test_see_demo_true_in_implementacion(self):
        """SYSTEM_MODE=IMPLEMENTACION → see_demo_data='true' (sandbox)."""
        set_dome_session_context(
            user_id="u", company_id="c", security_level=7,
            user_is_demo_data=False, system_mode="IMPLEMENTACION",
        )
        conn, cur = _make_mock_conn()
        _apply_session_context(conn)

        pairs = dict(_executed_session_keys(cur))
        assert pairs["see_demo_data"] == "true"

    def test_see_demo_false_for_real_user_in_real_mode(self):
        """V752 (2026-06-07): Xavier real (is_demo_data=False) + REAL -> see_demo_data='false'.
        'REAL' es el modo de produccion del endpoint update_system_state; debe ocultar
        datos demo igual que 'NORMAL' (naming alineado: ambos = produccion)."""
        set_dome_session_context(
            user_id="u", company_id="c", security_level=7,
            user_is_demo_data=False, system_mode="REAL",
        )
        conn, cur = _make_mock_conn()
        _apply_session_context(conn)

        pairs = dict(_executed_session_keys(cur))
        assert pairs["see_demo_data"] == "false"


# ── V703 fix: user_security_level alias ─────────────────────────────────────


class TestUserSecurityLevelAlias:
    """V703: fn lee AMBAS keys, middleware debe setear las dos."""

    def test_user_security_level_alias_present(self):
        """user_security_level setea con mismo valor que security_level."""
        set_dome_session_context(
            user_id="u", company_id="c", security_level=7,
        )
        conn, cur = _make_mock_conn()
        _apply_session_context(conn)

        pairs = dict(_executed_session_keys(cur))
        assert "user_security_level" in pairs
        assert pairs["user_security_level"] == "7"
        # security_level también setea (legacy compat)
        assert pairs["security_level"] == "7"


# ── V703 fix: user_department_id_guid lookup ────────────────────────────────


class TestUserDepartmentIdGuid:
    """V703: capa dept estricta requiere user_department_id_guid si dept asignado."""

    def test_dept_id_set_when_present(self):
        """Si middleware pasó department_id (lookup BD OK) → key se setea."""
        set_dome_session_context(
            user_id="u", company_id="c", security_level=1,
            department_id="dept-aaa-bbb-ccc",
        )
        conn, cur = _make_mock_conn()
        _apply_session_context(conn)

        pairs = dict(_executed_session_keys(cur))
        assert "user_department_id_guid" in pairs
        assert pairs["user_department_id_guid"] == "dept-aaa-bbb-ccc"

    def test_dept_id_NOT_set_when_none(self):
        """Staff sin assignment activo (lookup None) → key NO se setea."""
        set_dome_session_context(
            user_id="u", company_id="c", security_level=1,
            department_id=None,
        )
        conn, cur = _make_mock_conn()
        _apply_session_context(conn)

        pairs = dict(_executed_session_keys(cur))
        # capa dept maneja NULL en fn V703 vía bypass security_level>=7
        # o effective_token_level IN (EMPRESA, GRUPO). NO seteamos key vacía.
        assert "user_department_id_guid" not in pairs


# ── V703 fix: effective_token_level ─────────────────────────────────────────


class TestEffectiveTokenLevel:
    """V703: effective_token_level controla bypass capas dept/company."""

    def test_default_DEPT_is_set(self):
        """Default 'DEPT' se aplica si middleware no especifica."""
        set_dome_session_context(
            user_id="u", company_id="c", security_level=1,
        )
        conn, cur = _make_mock_conn()
        _apply_session_context(conn)

        pairs = dict(_executed_session_keys(cur))
        assert "effective_token_level" in pairs
        assert pairs["effective_token_level"] == "DEPT"

    def test_explicit_EMPRESA(self):
        """Middleware puede setear EMPRESA (Sprint 3 Login3Capas)."""
        set_dome_session_context(
            user_id="u", company_id="c", security_level=1,
            effective_token_level="EMPRESA",
        )
        conn, cur = _make_mock_conn()
        _apply_session_context(conn)

        pairs = dict(_executed_session_keys(cur))
        assert pairs["effective_token_level"] == "EMPRESA"

    def test_explicit_GRUPO(self):
        """Middleware puede setear GRUPO (Sprint 3 Login3Capas)."""
        set_dome_session_context(
            user_id="u", company_id="c", security_level=1,
            effective_token_level="GRUPO",
        )
        conn, cur = _make_mock_conn()
        _apply_session_context(conn)

        pairs = dict(_executed_session_keys(cur))
        assert pairs["effective_token_level"] == "GRUPO"


# ── V703 fix: set_admin_session_context helper para workers ─────────────────


class TestSetAdminSessionContext:
    """Helper workers internos (event_worker, iatf_compliance, _diag)."""

    def test_sets_security_level_99(self):
        """security_level=99 admin bypass."""
        conn, cur = _make_mock_conn()
        set_admin_session_context(conn)

        pairs = _executed_session_keys(cur)
        keys_values = dict(pairs)
        assert keys_values.get("security_level") == "99"

    def test_sets_user_security_level_99_alias(self):
        """user_security_level=99 (V703 fn lee ambas keys)."""
        conn, cur = _make_mock_conn()
        set_admin_session_context(conn)

        pairs = dict(_executed_session_keys(cur))
        assert pairs.get("user_security_level") == "99"

    def test_sets_see_demo_true(self):
        """see_demo_data='true' (worker ve filas demo + reales)."""
        conn, cur = _make_mock_conn()
        set_admin_session_context(conn)

        pairs = dict(_executed_session_keys(cur))
        assert pairs.get("see_demo_data") == "true"

    def test_uses_read_only_flag(self):
        """Las 3 keys se setean con @read_only=1 (no override por queries posteriores)."""
        conn, cur = _make_mock_conn()
        set_admin_session_context(conn)

        # Inspeccionar SQL crudo de cada execute
        for c in cur.execute.call_args_list:
            sql = c.args[0]
            assert "@read_only=1" in sql, f"Falta @read_only=1 en: {sql}"

    def test_commits_after_setup(self):
        """conn.commit() se llama tras setear las keys (persistir SESSION_CONTEXT)."""
        conn, cur = _make_mock_conn()
        set_admin_session_context(conn)

        assert conn.commit.called

    def test_cursor_closed_in_finally(self):
        """cur.close() se llama incluso si execute lanza."""
        conn, cur = _make_mock_conn()
        cur.execute.side_effect = RuntimeError("simulated SQL failure")

        with pytest.raises(RuntimeError):
            set_admin_session_context(conn)

        assert cur.close.called


# ── Sanity: no contexto activo → _apply_session_context es no-op ────────────


class TestApplyNoContext:
    """Si _session_context está None (request público), _apply no hace nada."""

    def test_noop_when_context_none(self):
        clear_dome_session_context()
        conn, cur = _make_mock_conn()
        _apply_session_context(conn)
        # No debe haber llamadas a execute (early return)
        assert not cur.execute.called
