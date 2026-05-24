"""Generador automático de números de troquel - M-NNNN / C-NNNN (secuencia compartida)"""
from app.database import Database


def generate_die_number(db: Database, prefix: str = "M") -> str:
    """Genera el siguiente die_number: M-NNNN o C-NNNN

    M y C comparten la misma secuencia numérica.
    Ejemplo: M-2303 → siguiente (M o C) = 2304.
    """
    with db.transaction() as tx:
        # Buscar el mayor número entre M-% y C-%
        tx.execute("""
            SELECT TOP 1 die_number
            FROM engineering.dies WITH (UPDLOCK, HOLDLOCK)
            WHERE (die_number LIKE 'M-%' OR die_number LIKE 'C-%')
              AND LEN(die_number) <= 7
            ORDER BY CAST(SUBSTRING(die_number, 3, 10) AS INT) DESC
        """)
        row = tx.fetchone()
        if row:
            digits = row[0].split("-", 1)[1] if "-" in row[0] else "0"
            try:
                last_seq = int(digits)
            except ValueError:
                last_seq = 0
            return f"{prefix}-{last_seq + 1:04d}"
        return f"{prefix}-0001"
