"""
Ejecuta TODAS las business_invariants activas vía pyodbc directo (evita
issues de escape de sqlcmd con comillas/UTF-8 en queries complejas).
"""
from __future__ import annotations
import sys
import pyodbc


CONN_STR = (
    "Driver={ODBC Driver 17 for SQL Server};"
    "Server=localhost;Database=PaverBD;Trusted_Connection=yes;"
)


def main() -> int:
    cn = pyodbc.connect(CONN_STR, timeout=15)
    cn.timeout = 30
    cur = cn.cursor()
    cur.execute(
        "SELECT code, name, verification_query FROM dbo.business_invariants "
        "WHERE is_active = 1 ORDER BY code"
    )
    items = cur.fetchall()
    print(f"Total invariantes activas: {len(items)}\n")

    passed = 0
    failed = 0
    skipped_null = 0
    skipped_error = 0
    failures: list[tuple[str, str]] = []

    for code, name, q in items:
        if q is None or not q.strip():
            skipped_null += 1
            continue
        try:
            cur2 = cn.cursor()
            cur2.execute(q)
            row = cur2.fetchone()
            n_raw = row[0] if row else 0
            n = int(n_raw) if n_raw is not None else 0
        except Exception as e:
            skipped_error += 1
            msg = str(e)[:200]
            failures.append((code, f"SQL error: {msg}"))
            print(f"[ERR ] {code}: {msg[:120]}")
            try:
                cn.rollback()
            except Exception:
                pass
            continue
        if n == 0:
            passed += 1
        else:
            failed += 1
            failures.append((code, f"violations={n} ({name})"))
            print(f"[FAIL] {code}: {n} violaciones — {name}")

    total_runnable = len(items) - skipped_null
    print()
    print("=" * 60)
    print(f"Total:    {len(items)}")
    print(f"NULL q:   {skipped_null}  (manual check)")
    print(f"Runnable: {total_runnable}")
    print(f"Passed:   {passed}/{total_runnable}")
    print(f"Failed:   {failed}")
    print(f"Errors:   {skipped_error}")
    print("=" * 60)

    if failures:
        print("\nDetalle:")
        for code, reason in failures:
            print(f"  - {code}: {reason}")

    return 0 if (failed == 0 and skipped_error == 0) else 1


if __name__ == "__main__":
    sys.exit(main())
