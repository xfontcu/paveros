"""Reset password Director Xavier Fontcuberta (Pilar 12 IAM operativo).

Razon: tras V703 RLS fail-open strict fix + cleanup masivo seeds Mayo, el
Director no recuerda su password actual en box00_adn.staff. bcrypt es
one-way, no se puede recuperar. Reset controlado con audit.

Uso (PowerShell normal o admin, no requiere admin SQL si Windows Auth):
    cd F:/PaverOS/GrupoPaver/core/backend
    python scripts/maintenance/reset_director_password.py

Pregunta nueva password (oculta via getpass) + confirmacion + UPDATE atomico
con system-versioning preservado (history hereda automaticamente). Bypass
RLS via security_level=7 (post-V703).

Director Staff ID hardcoded: 006835F4-C0B3-4E04-A417-35DF295F1F5C
Email: xfontcuberta@paver.es
Employee code: EMP-B9FA2192 (is_demo_data=0, real)

Memoria base:
  - feedback_cero_parches: solucion de raiz (no parche - script formal en
    scripts/maintenance/)
  - feedback_claude_code_sin_admin_separation_of_duties: Claude redacta,
    Director ejecuta
  - feedback_check_mitocondrial_obligatorio: pre-flight + atomica +
    post-flight (verify hash matchea via _verify_password)
"""
from __future__ import annotations

import getpass
import sys

import bcrypt
import pyodbc

DIRECTOR_ID = "006835F4-C0B3-4E04-A417-35DF295F1F5C"
DIRECTOR_EMAIL = "xfontcuberta@paver.es"
EXPECTED_EMPLOYEE_CODE = "EMP-B9FA2192"
CONN_STR = (
    "DRIVER={ODBC Driver 17 for SQL Server};"
    "SERVER=localhost;DATABASE=PaverBD;"
    "Trusted_Connection=yes;TrustServerCertificate=yes"
)
MIN_PWD_LEN = 12  # alineado con constitucion seguridad


def _hash_password(password: str) -> str:
    """Hash bcrypt (mismo algoritmo que app/api/routes/auth.py:72)."""
    return bcrypt.hashpw(password.encode("utf-8"), bcrypt.gensalt(rounds=12)).decode("utf-8")


def _verify_password(password: str, hashed: str) -> bool:
    """Verify (mismo algoritmo que app/api/routes/auth.py:78)."""
    return bcrypt.checkpw(password.encode("utf-8"), hashed.encode("utf-8"))


def main() -> int:
    print("=" * 70)
    print("  Reset password Director PaverOS")
    print("=" * 70)
    print(f"  Staff ID:      {DIRECTOR_ID}")
    print(f"  Email:         {DIRECTOR_EMAIL}")
    print(f"  Employee code: {EXPECTED_EMPLOYEE_CODE}")
    print()

    # --- Input password ---
    pwd1 = getpass.getpass(f"Nueva password (min {MIN_PWD_LEN} chars): ")
    if len(pwd1) < MIN_PWD_LEN:
        print(f"ERROR: minimo {MIN_PWD_LEN} caracteres (recibido {len(pwd1)})")
        return 1

    pwd2 = getpass.getpass("Confirma password: ")
    if pwd1 != pwd2:
        print("ERROR: las passwords no coinciden")
        return 1

    # --- Hash bcrypt ---
    print()
    print("Hasheando con bcrypt rounds=12...")
    pwd_hash = _hash_password(pwd1)
    print(f"  Hash generado: {len(pwd_hash)} chars (prefix: {pwd_hash[:7]})")

    # --- Self-verify hash (pre-flight) ---
    if not _verify_password(pwd1, pwd_hash):
        print("ERROR INTERNO: hash auto-verify fallo (bcrypt roto?)")
        return 2
    print("  Self-verify OK")

    # --- BD update ---
    print()
    print("Conectando a PaverBD...")
    try:
        conn = pyodbc.connect(CONN_STR, autocommit=False)
    except pyodbc.Error as e:
        print(f"ERROR conexion: {e}")
        return 3

    try:
        cur = conn.cursor()
        # Bypass RLS via security_level=7 (V703 post-fix)
        cur.execute(
            "EXEC sp_set_session_context @key=N'security_level', @value=7, @read_only=0"
        )

        # Pre-check existencia + datos coinciden
        cur.execute(
            "SELECT email, employee_code, first_name, last_name, is_active, is_demo_data "
            "FROM box00_adn.staff WHERE id = ?",
            DIRECTOR_ID,
        )
        row = cur.fetchone()
        if not row:
            print(f"ERROR: no se encontro staff con id {DIRECTOR_ID}")
            conn.rollback()
            return 4

        email, emp_code, fn, ln, active, demo = row
        print(f"  Encontrado: {fn} {ln} <{email}>")
        print(f"  employee_code={emp_code}  is_active={active}  is_demo_data={demo}")

        if email != DIRECTOR_EMAIL:
            print(f"WARNING: email en BD ({email}) distinto al esperado ({DIRECTOR_EMAIL})")
        if emp_code != EXPECTED_EMPLOYEE_CODE:
            print(
                f"WARNING: employee_code en BD ({emp_code}) distinto al esperado "
                f"({EXPECTED_EMPLOYEE_CODE})"
            )
        if not active:
            print("ERROR: cuenta is_active=0 (Director debe estar activo)")
            conn.rollback()
            return 5
        if demo:
            print("ERROR: cuenta is_demo_data=1 (Director debe ser real)")
            conn.rollback()
            return 6

        # UPDATE atomico
        print()
        print("Aplicando UPDATE password_hash...")
        cur.execute(
            "UPDATE box00_adn.staff "
            "SET password_hash = ?, modified_by = ?, modified_at = SYSDATETIME() "
            "WHERE id = ?",
            pwd_hash,
            "reset_director_password.py",
            DIRECTOR_ID,
        )
        rows = cur.rowcount
        if rows != 1:
            print(f"ERROR: UPDATE afecto {rows} filas (esperado 1) - ROLLBACK")
            conn.rollback()
            return 7

        # Post-flight: leer hash recien guardado y verify
        cur.execute(
            "SELECT password_hash FROM box00_adn.staff WHERE id = ?", DIRECTOR_ID
        )
        new_hash = cur.fetchone()[0]
        if not _verify_password(pwd1, new_hash):
            print("ERROR post-flight: hash en BD no verifica - ROLLBACK")
            conn.rollback()
            return 8
        print(f"  Post-flight verify OK ({len(new_hash)} chars en BD)")

        conn.commit()
        print()
        print("=" * 70)
        print("  EXITO. Password actualizado y verificado.")
        print("=" * 70)
        print()
        print("Login en https://localhost/ con:")
        print(f"  Email:    {DIRECTOR_EMAIL}")
        print("  Password: (la que acabas de elegir)")
        print()
        return 0
    finally:
        conn.close()


if __name__ == "__main__":
    sys.exit(main())
