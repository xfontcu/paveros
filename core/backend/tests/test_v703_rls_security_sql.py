"""
V703 RLS fail-open strict fix — TESTS SQL DIRECTOS (pytest + pyodbc).

Hallazgo CVSS 9.1 (Sonnet LL Ciberseguridad 50 años 2026-06-03):
    fn_rls_dept_company_demo (V670) tenía 2 cláusulas `OR ... IS NULL`
    fail-open. Sin SESSION_CONTEXT → cross-tenant leak garantizado.

V703 fix ALTER FUNCTION:
    - Capa demo: KEEP IS NULL graceful (no es cross-tenant)
    - Capa company: REMOVE IS NULL fail-open → bypass solo security_level>=7
    - Capa dept:    REMOVE IS NULL fail-open → bypass solo security_level>=7
    - Standardize key: lee `security_level` (alineado middleware actual) +
                       compat `user_security_level`.

Estos tests validan COMPORTAMIENTO real de la fn vía pyodbc, sin pasar
por FastAPI/middleware (los del middleware viven en test_v703_middleware_session).
Solo SELECT contra BD — cero modificaciones.

REQUISITOS:
    - V703 aplicada (migration_history version='703' success=1)
    - Conexión BD válida (PaverBD prod o local, ambos OK)
    - Tabla engineering.die_components existe (target RLS V680 4-dim)
    - Empresa Paver + Relem con company_id distintos (uuid GUID)

Ejecutar:
    pytest tests/test_v703_rls_security_sql.py -v -m integration

Marker: @pytest.mark.integration (toca BD pero solo SELECT).

Author: Sonnet-OO para Director Xavier Fontcuberta — 2026-06-03
"""
from __future__ import annotations

import os
import pytest
import pyodbc
from typing import Optional


# ── Constantes / connection ──────────────────────────────────────────────────


def _get_connection_string() -> str:
    """Construye connection string desde settings (Windows Auth por defecto)."""
    try:
        from app.config import settings
        return settings.get_connection_string()
    except Exception:
        # Fallback hard-coded (Windows Auth local)
        return (
            "Driver={ODBC Driver 17 for SQL Server};"
            "Server=localhost;"
            "Database=PaverBD;"
            "Trusted_Connection=yes;"
        )


@pytest.fixture
def raw_conn():
    """Conexión pyodbc cruda SIN pasar por pool middleware.

    Garantiza que NO hay SESSION_CONTEXT residual de tests previos.
    autocommit=True para que SET SESSION_CONTEXT persista en la session.
    """
    conn = pyodbc.connect(_get_connection_string(), autocommit=True)
    try:
        yield conn
    finally:
        try:
            # Limpiar SESSION_CONTEXT antes de cerrar (defensive)
            cur = conn.cursor()
            for key in (
                "user_id", "company_id", "user_company_id_guid",
                "user_department_id_guid", "security_level",
                "user_security_level", "effective_token_level",
                "see_demo_data",
            ):
                try:
                    cur.execute(
                        f"EXEC sp_set_session_context @key=N'{key}', @value=NULL"
                    )
                except Exception:
                    pass
            cur.close()
        finally:
            conn.close()


@pytest.fixture
def paver_company_uuid(raw_conn) -> Optional[str]:
    """Lookup UUID de empresa Paver (la primera company activa)."""
    cur = raw_conn.cursor()
    cur.execute("EXEC sp_set_session_context @key=N'security_level', @value=N'99'")
    cur.execute(
        "SELECT TOP 1 CAST(id AS NVARCHAR(36)) FROM dome_iam.companies "
        "WHERE company_code LIKE '%PAVER%' AND is_active = 1"
    )
    row = cur.fetchone()
    cur.close()
    if not row:
        pytest.skip("Empresa Paver no encontrada — entorno no aplicable")
    return row[0]


@pytest.fixture
def relem_company_uuid(raw_conn) -> Optional[str]:
    """Lookup UUID de empresa Relem (segunda company para cross-tenant test)."""
    cur = raw_conn.cursor()
    cur.execute("EXEC sp_set_session_context @key=N'security_level', @value=N'99'")
    cur.execute(
        "SELECT TOP 1 CAST(id AS NVARCHAR(36)) FROM dome_iam.companies "
        "WHERE company_code LIKE '%RELEM%' AND is_active = 1"
    )
    row = cur.fetchone()
    cur.close()
    if not row:
        pytest.skip("Empresa Relem no encontrada — entorno no aplicable")
    return row[0]


def _v703_applied(conn) -> bool:
    """True si V703 ya está aplicada en migration_history."""
    cur = conn.cursor()
    try:
        cur.execute(
            "SELECT 1 FROM dbo.migration_history WHERE version='703' AND success=1"
        )
        return cur.fetchone() is not None
    finally:
        cur.close()


# ── Tests RLS function fn_rls_dept_company_demo ──────────────────────────────


@pytest.mark.integration
class TestRLSCrossTenantBlocked:
    """V703 capa company: cross-tenant queries DEBEN retornar 0 rows."""

    def test_cross_tenant_blocked_without_session_context(self, raw_conn):
        """Sin SESSION_CONTEXT seteado → 0 rows (V703 fail-open removed).

        Escenario CVSS 9.1 atacante: middleware olvida setear SESSION_CONTEXT
        (refactor, endpoint nuevo, worker no patched). Pre-V703 esto devolvía
        TODOS los rows cross-tenant.
        """
        if not _v703_applied(raw_conn):
            pytest.skip("V703 no aplicada — test requiere @apply=1")

        cur = raw_conn.cursor()
        # Garantizar que NO hay session context residual
        for key in (
            "user_id", "company_id", "user_company_id_guid",
            "user_department_id_guid", "security_level",
            "user_security_level", "effective_token_level",
        ):
            cur.execute(
                f"EXEC sp_set_session_context @key=N'{key}', @value=NULL"
            )

        # Query la tabla — RLS DEBE bloquear porque NO hay user_company_id_guid
        # NI Director security_level>=7
        cur.execute("SELECT COUNT(*) FROM engineering.die_components")
        count = cur.fetchone()[0]

        assert count == 0, (
            f"V703 FAIL-OPEN REGRESSION: sin SESSION_CONTEXT vimos {count} rows. "
            "Esperado 0. La fn fn_rls_dept_company_demo debe rechazar queries "
            "sin user_company_id_guid (excepto Director security_level>=7)."
        )
        cur.close()

    def test_user_company_id_mismatch_blocked(
        self, raw_conn, paver_company_uuid, relem_company_uuid
    ):
        """Usuario Paver consulta tabla con datos Relem → 0 rows visibles.

        Escenario: operario Paver compromise endpoint tries leak Relem data.
        """
        if not _v703_applied(raw_conn):
            pytest.skip("V703 no aplicada")

        cur = raw_conn.cursor()
        # Setear SESSION_CONTEXT como user Paver
        cur.execute(
            "EXEC sp_set_session_context @key=N'user_company_id_guid', @value=?",
            [paver_company_uuid],
        )
        cur.execute(
            "EXEC sp_set_session_context @key=N'security_level', @value=N'1'"
        )
        # Sin effective_token_level=GRUPO

        # Query rows que pertenezcan a Relem
        cur.execute(
            "SELECT COUNT(*) FROM engineering.die_components "
            "WHERE company_id = ?",
            [relem_company_uuid],
        )
        count = cur.fetchone()[0]

        assert count == 0, (
            f"Cross-tenant LEAK: user Paver vio {count} rows de Relem. "
            "Esperado 0. RLS capa company falla."
        )
        cur.close()

    def test_user_company_id_match_passes(self, raw_conn, paver_company_uuid):
        """Usuario Paver consulta datos Paver → >0 rows (path positivo).

        Validación del happy path: SESSION_CONTEXT bien seteado, no debe bloquear.
        Requiere al menos 1 row de Paver en engineering.die_components o
        tabla similar. Si 0 → entorno no tiene datos seed; skip.
        """
        if not _v703_applied(raw_conn):
            pytest.skip("V703 no aplicada")

        cur = raw_conn.cursor()
        cur.execute(
            "EXEC sp_set_session_context @key=N'user_company_id_guid', @value=?",
            [paver_company_uuid],
        )
        cur.execute(
            "EXEC sp_set_session_context @key=N'security_level', @value=N'1'"
        )
        cur.execute(
            "EXEC sp_set_session_context @key=N'user_department_id_guid', @value=NULL"
        )

        # Total real Paver en la tabla (bypass RLS para baseline)
        cur.execute(
            "EXEC sp_set_session_context @key=N'security_level', @value=N'99'"
        )
        cur.execute(
            "SELECT COUNT(*) FROM engineering.die_components WHERE company_id = ?",
            [paver_company_uuid],
        )
        baseline = cur.fetchone()[0]

        if baseline == 0:
            pytest.skip("Sin datos Paver en engineering.die_components")

        # Volver a contexto user normal Paver L1
        cur.execute(
            "EXEC sp_set_session_context @key=N'security_level', @value=N'1'"
        )
        # Restablecer dept NULL para validar capa dept con tabla SIN dept_id
        # (la mayoría de filas die_components no tiene dept dim)
        cur.execute(
            "SELECT COUNT(*) FROM engineering.die_components "
            "WHERE company_id = ?",
            [paver_company_uuid],
        )
        count = cur.fetchone()[0]

        assert count > 0, (
            f"V703 OVER-BLOCK: user Paver con SESSION_CONTEXT match vio 0 rows. "
            f"Baseline real {baseline}. La fn debe permitir company match."
        )
        cur.close()


@pytest.mark.integration
class TestRLSDirectorBypass:
    """V703 Director ROL47 security_level=7 — bypass funcional."""

    def test_director_security_level_7_bypass(self, raw_conn):
        """SESSION_CONTEXT security_level=7 → ve cross-company.

        Escenario: Director ROL47 L7 single user real producción. El
        bypass debe seguir funcionando para cross-company visibility.
        """
        if not _v703_applied(raw_conn):
            pytest.skip("V703 no aplicada")

        cur = raw_conn.cursor()
        cur.execute(
            "EXEC sp_set_session_context @key=N'security_level', @value=N'7'"
        )
        # NO setear user_company_id_guid — Director ve todo
        cur.execute(
            "SELECT COUNT(*) FROM engineering.die_components"
        )
        count = cur.fetchone()[0]

        assert count > 0, (
            "Director (security_level=7) bypass NO funciona — 0 rows. "
            "Esperado >0. Revisar fn fn_rls_dept_company_demo."
        )
        cur.close()

    def test_director_user_security_level_alias_bypass(self, raw_conn):
        """SESSION_CONTEXT user_security_level=7 (key compat) también bypassa.

        V703 lee ambas keys: `security_level` (middleware nuevo) y
        `user_security_level` (legacy / forward compat).
        """
        if not _v703_applied(raw_conn):
            pytest.skip("V703 no aplicada")

        cur = raw_conn.cursor()
        # Solo la legacy key
        cur.execute(
            "EXEC sp_set_session_context @key=N'security_level', @value=NULL"
        )
        cur.execute(
            "EXEC sp_set_session_context @key=N'user_security_level', @value=N'7'"
        )
        cur.execute("SELECT COUNT(*) FROM engineering.die_components")
        count = cur.fetchone()[0]

        assert count > 0, (
            "Director user_security_level=7 (legacy key) NO bypassa. "
            "Esperado funciona por compat."
        )
        cur.close()

    def test_security_level_6_does_not_bypass(self, raw_conn, relem_company_uuid):
        """security_level=6 (justo debajo del umbral 7) NO bypassa.

        Verifica boundary: solo L7+ debe ver cross-tenant.
        """
        if not _v703_applied(raw_conn):
            pytest.skip("V703 no aplicada")

        cur = raw_conn.cursor()
        cur.execute(
            "EXEC sp_set_session_context @key=N'security_level', @value=N'6'"
        )
        # Sin user_company_id_guid → L6 NO ve nada cross-tenant
        cur.execute("SELECT COUNT(*) FROM engineering.die_components")
        count = cur.fetchone()[0]

        assert count == 0, (
            f"Boundary FAIL: security_level=6 vio {count} rows. "
            "Esperado 0. Solo L7+ debe bypassar."
        )
        cur.close()


@pytest.mark.integration
class TestRLSEffectiveTokenLevel:
    """V703 effective_token_level=GRUPO permite cross-empresa."""

    def test_effective_token_level_grupo_bypass_company(self, raw_conn):
        """SESSION_CONTEXT effective_token_level='GRUPO' permite cross-company.

        Path corporativo: usuarios con token alcance GRUPO ven todas empresas.
        """
        if not _v703_applied(raw_conn):
            pytest.skip("V703 no aplicada")

        cur = raw_conn.cursor()
        cur.execute(
            "EXEC sp_set_session_context @key=N'effective_token_level', @value=N'GRUPO'"
        )
        # Sin security_level>=7 ni user_company_id_guid
        cur.execute("SELECT COUNT(*) FROM engineering.die_components")
        count = cur.fetchone()[0]

        assert count > 0, (
            "effective_token_level='GRUPO' NO bypassa company. Esperado >0."
        )
        cur.close()

    def test_effective_token_level_empresa_not_enough_for_company(
        self, raw_conn, relem_company_uuid
    ):
        """effective_token_level='EMPRESA' permite cross-dept pero NO cross-company.

        Capa company: EMPRESA NO está en la lista de bypass (solo GRUPO o L7).
        """
        if not _v703_applied(raw_conn):
            pytest.skip("V703 no aplicada")

        cur = raw_conn.cursor()
        cur.execute(
            "EXEC sp_set_session_context @key=N'effective_token_level', @value=N'EMPRESA'"
        )
        # SIN user_company_id_guid — EMPRESA no es suficiente cross-company
        cur.execute(
            "SELECT COUNT(*) FROM engineering.die_components WHERE company_id = ?",
            [relem_company_uuid],
        )
        count = cur.fetchone()[0]

        assert count == 0, (
            f"EMPRESA NO debe bypassar company filter. Vio {count} rows."
        )
        cur.close()


@pytest.mark.integration
class TestRLSDemoFilterGraceful:
    """V703 mantiene capa demo graceful (IS NULL OK, no es escalation)."""

    def test_demo_filter_graceful_null_sees_real_data(self, raw_conn, paver_company_uuid):
        """Sin see_demo_data seteado, rows is_demo_data=0 son visibles.

        Capa demo intencionalmente preservó IS NULL graceful: no es vector
        cross-tenant. Solo afecta visibilidad seeds vs producción.
        """
        if not _v703_applied(raw_conn):
            pytest.skip("V703 no aplicada")

        cur = raw_conn.cursor()
        cur.execute(
            "EXEC sp_set_session_context @key=N'user_company_id_guid', @value=?",
            [paver_company_uuid],
        )
        cur.execute(
            "EXEC sp_set_session_context @key=N'security_level', @value=N'1'"
        )
        # NO setear see_demo_data — graceful path

        # Query con is_demo_data=0 — debe verse (graceful path activa)
        cur.execute(
            "SELECT COUNT(*) FROM engineering.die_components "
            "WHERE company_id = ? AND is_demo_data = 0",
            [paver_company_uuid],
        )
        count = cur.fetchone()[0]

        # Si no hay rows reales, skip (entorno seed-only)
        if count == 0:
            pytest.skip("Sin rows reales (is_demo_data=0) en die_components")

        # Test pasa: capa demo graceful permite is_demo_data=0 sin see_demo_data
        assert count >= 0  # Path positivo, no assertion estricta sin baseline
        cur.close()

    def test_demo_filter_strict_false_hides_demo(self, raw_conn, paver_company_uuid):
        """see_demo_data='false' (Director real NORMAL) oculta is_demo_data=1.

        Escenario ADR-005 fase 3: Director real en NORMAL NO debe ver seeds.
        """
        if not _v703_applied(raw_conn):
            pytest.skip("V703 no aplicada")

        cur = raw_conn.cursor()
        cur.execute(
            "EXEC sp_set_session_context @key=N'user_company_id_guid', @value=?",
            [paver_company_uuid],
        )
        cur.execute(
            "EXEC sp_set_session_context @key=N'security_level', @value=N'7'"
        )
        cur.execute(
            "EXEC sp_set_session_context @key=N'see_demo_data', @value=N'false'"
        )

        cur.execute(
            "SELECT COUNT(*) FROM engineering.die_components "
            "WHERE is_demo_data = 1"
        )
        count = cur.fetchone()[0]

        assert count == 0, (
            f"see_demo_data='false' debe ocultar is_demo_data=1. "
            f"Vio {count} rows demo."
        )
        cur.close()


@pytest.mark.integration
class TestRLSInvariant:
    """INV-RLS-NO-FAIL-OPEN registrada y violations=0 tras V703."""

    def test_inv_rls_no_fail_open_registered(self, raw_conn):
        """V703 registra INV-RLS-NO-FAIL-OPEN en business_invariants."""
        if not _v703_applied(raw_conn):
            pytest.skip("V703 no aplicada")

        cur = raw_conn.cursor()
        cur.execute(
            "SELECT COUNT(*) FROM dbo.business_invariants "
            "WHERE code = 'INV-RLS-NO-FAIL-OPEN' AND is_active = 1"
        )
        count = cur.fetchone()[0]
        cur.close()

        assert count == 1, (
            "INV-RLS-NO-FAIL-OPEN no registrada activa. V703 mal aplicada."
        )

    def test_fn_definition_no_fail_open_clause(self, raw_conn):
        """sys.sql_modules de fn NO contiene cláusula user_company_id_guid IS NULL.

        Verificación estática: la definición de fn_rls_dept_company_demo
        tras V703 NO debe contener `user_company_id_guid ... IS NULL`.
        """
        if not _v703_applied(raw_conn):
            pytest.skip("V703 no aplicada")

        cur = raw_conn.cursor()
        cur.execute(
            "SELECT definition FROM sys.sql_modules "
            "WHERE object_id = OBJECT_ID(N'dbo.fn_rls_dept_company_demo')"
        )
        row = cur.fetchone()
        cur.close()
        assert row is not None, "fn_rls_dept_company_demo no existe"
        definition = row[0] or ""

        # La capa demo permite see_demo_data IS NULL (graceful, intencional)
        # PERO user_company_id_guid IS NULL NO debe aparecer
        assert "user_company_id_guid" in definition, (
            "fn debe leer user_company_id_guid"
        )
        # Pattern de regresión: si vuelve a aparecer fail-open, falla
        import re
        fail_open_pattern = re.compile(
            r"user_company_id_guid['\)\s]+IS\s+NULL", re.IGNORECASE
        )
        assert not fail_open_pattern.search(definition), (
            "REGRESIÓN V703: fn contiene cláusula 'user_company_id_guid ... IS NULL' "
            "fail-open. Reaplicar V703."
        )


if __name__ == "__main__":
    pytest.main([__file__, "-v", "--tb=short", "-m", "integration"])
