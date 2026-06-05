"""Generador automático de números de OT - Patrón WO-YYYYMMDD-NNN"""
from datetime import datetime
from app.database import Database


def generate_wo_number(db: Database) -> str:
    """Genera el siguiente wo_number: WO-YYYYMMDD-NNN

    Uses UPDLOCK, HOLDLOCK hints to prevent race conditions when
    multiple requests try to generate a number concurrently.
    """
    today = datetime.now().strftime("%Y%m%d")
    prefix = f"WO-{today}-"
    with db.transaction() as tx:
        tx.execute("""
            SELECT TOP 1 wo_number
            FROM maintenance.work_orders WITH (UPDLOCK, HOLDLOCK)
            WHERE wo_number LIKE ?
            ORDER BY wo_number DESC
        """, [f"{prefix}%"])
        row = tx.fetchone()
        if row:
            last_seq = int(row[0][-3:])
            return f"{prefix}{last_seq + 1:03d}"
        return f"{prefix}001"
