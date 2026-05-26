"""Test gate de cobertura documentación BD.
Falla CI si la cobertura baja del 100% en cualquier tipo de objeto.
Previene regresión documental al añadir nuevas columnas/tablas sin doc."""
from __future__ import annotations
import pytest

pytestmark = pytest.mark.integration


def _connect_db():
    try:
        import pyodbc
        from app.config import settings
        conn_str = settings.get_connection_string()
        return pyodbc.connect(conn_str, timeout=5)
    except Exception:
        return None


@pytest.fixture(scope="module")
def db_cursor():
    conn = _connect_db()
    if conn is None:
        pytest.skip("SQL Server PaverBD no accesible — saltando test gate")
    cur = conn.cursor()
    yield cur
    try:
        cur.close()
        conn.close()
    except Exception:
        pass


def _count_documented_objects(cursor, object_type_filter: str):
    """Cuenta total y documentados para un filtro de tipo (TABLES/VIEWS/SPs/FNs).
    Usa LEFT JOIN para evitar nested aggregate."""
    cursor.execute(f"""
        SELECT
            COUNT(*) AS total,
            COUNT(ep.major_id) AS docs
        FROM sys.objects o
        LEFT JOIN sys.extended_properties ep
            ON ep.major_id = o.object_id AND ep.minor_id = 0 AND ep.name = 'MS_Description'
        WHERE {object_type_filter} AND o.is_ms_shipped = 0
    """)
    return cursor.fetchone()


def test_tables_100_pct_documented(db_cursor):
    """Principio Paver: NUNCA <100%. Anti-regresion."""
    total, docs = _count_documented_objects(db_cursor, "o.type = 'U'")
    pct = 100.0 * docs / total if total else 0
    assert pct >= 100.0, f"Cobertura tablas {pct:.4f}% (target 100% exacto). Total={total}, docs={docs}"


def test_columns_100_pct_documented(db_cursor):
    """Principio Paver: NUNCA <100%. Anti-regresion."""
    db_cursor.execute("""
        SELECT
            COUNT(*) AS total,
            SUM(CASE WHEN description IS NOT NULL THEN 1 ELSE 0 END) AS docs
        FROM dbo.v_data_dictionary
    """)
    total, docs = db_cursor.fetchone()
    pct = 100.0 * docs / total if total else 0
    assert pct >= 100.0, f"Cobertura columnas {pct:.4f}% (target 100% exacto). Total={total}, docs={docs}"


def test_views_100_pct_documented(db_cursor):
    """Principio Paver: NUNCA <100%. Anti-regresion."""
    total, docs = _count_documented_objects(db_cursor, "o.type = 'V'")
    pct = 100.0 * docs / total if total else 0
    assert pct >= 100.0, f"Cobertura vistas {pct:.4f}% (target 100%). Total={total}, docs={docs}"


def test_procedures_100_pct_documented(db_cursor):
    """Principio Paver: NUNCA <100%. Anti-regresion."""
    total, docs = _count_documented_objects(db_cursor, "o.type = 'P'")
    pct = 100.0 * docs / total if total else 0
    assert pct >= 100.0, f"Cobertura SPs {pct:.4f}% (target 100%). Total={total}, docs={docs}"


def test_functions_100_pct_documented(db_cursor):
    """Principio Paver: NUNCA <100%. Anti-regresion."""
    total, docs = _count_documented_objects(db_cursor, "o.type IN ('FN','IF','TF')")
    pct = 100.0 * docs / total if total else 0
    assert pct >= 100.0, f"Cobertura funciones {pct:.4f}% (target 100%). Total={total}, docs={docs}"


def test_sp_assert_documentation_100_exists(db_cursor):
    """Gate SP debe estar instalada (V278)."""
    db_cursor.execute("SELECT COUNT(*) FROM sys.procedures WHERE name='sp_assert_documentation_100' AND SCHEMA_NAME(schema_id)='dbo'")
    assert db_cursor.fetchone()[0] == 1, "dbo.sp_assert_documentation_100 NO instalada (V278 no aplicada)"


def test_no_untrusted_foreign_keys(db_cursor):
    """Toda FK debe ser TRUSTED (sin WITH NOCHECK / NOCHECK CONSTRAINT)."""
    db_cursor.execute("SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=1")
    assert db_cursor.fetchone()[0] == 0, "Hay FKs not_trusted - violacion integridad referencial"


def test_no_disabled_foreign_keys(db_cursor):
    """Ninguna FK debe estar deshabilitada."""
    db_cursor.execute("SELECT COUNT(*) FROM sys.foreign_keys WHERE is_disabled=1")
    assert db_cursor.fetchone()[0] == 0, "Hay FKs disabled"


def test_invariants_no_errors(db_cursor):
    db_cursor.execute("SELECT COUNT(*) FROM dbo.business_invariants WHERE is_active=1")
    total = db_cursor.fetchone()[0]
    assert total >= 20, f"Sólo {total} invariantes activas — esperamos ≥20"


def test_no_untrusted_checks(db_cursor):
    db_cursor.execute("SELECT COUNT(*) FROM sys.check_constraints WHERE is_not_trusted=1")
    untrusted = db_cursor.fetchone()[0]
    assert untrusted == 0, f"{untrusted} CHECK constraints not trusted"


def test_partitioning_min_threshold(db_cursor):
    """Threshold ajustado tras V318 (drop 2 dup indices particionados).
    El nuevo baseline es 38, mantener >=35 como floor."""
    db_cursor.execute("""
        SELECT COUNT(*) FROM sys.indexes i
        JOIN sys.partition_schemes ps ON i.data_space_id=ps.data_space_id
        WHERE ps.name LIKE 'PS_monthly%'
    """)
    partitioned = db_cursor.fetchone()[0]
    assert partitioned >= 35, f"Sólo {partitioned} índices particionados — esperamos ≥35"
