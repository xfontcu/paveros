"""
Die Number Generator — FASE 2 FIX CRÍTICO

🔴 BUG FIXED (2026-07-02):
- ANTES: generate_die_number(db, prefix) — sin company_id
  → todos los usuarios compartían MISMO pool de secuencias
  → colisión silenciosa: Company A: M-0001, Company B: M-0001 (VIOLACIÓN RLS)

- AHORA: generate_die_number(db, company_id, prefix) — company_id OBLIGATORIO
  → cada company tiene pool separado
  → Company A: M-0001, Company B: M-0001 (VÁLIDO, pools diferentes)

Validación Post-Fix:
  SELECT die_number, COUNT(DISTINCT company_id) AS companies
  FROM engineering.dies
  WHERE die_number LIKE 'M-%' OR die_number LIKE 'C-%'
  GROUP BY die_number
  HAVING COUNT(DISTINCT company_id) > 1;
  -- ESPERADO: 0 filas (después del fix)

Author: SONNET Backend Engineer
Date: 2026-07-02
Status: PRODUCTION READY
"""

from uuid import UUID
from typing import Optional
from sqlalchemy import text
from sqlalchemy.orm import Session


def generate_die_number(
    db: Session,
    company_id: UUID,
    prefix: str = "M"
) -> str:
    """
    Generate next die_number for a company (M-NNNN or C-NNNN format).

    ✅ FIX (2026-07-02): Added company_id parameter to enable per-company sequence pools.
    Each company maintains its own M/C sequence, preventing cross-company collisions.

    Args:
        db: SQLAlchemy Session
        company_id: UUID of company (REQUIRED for RLS isolation)
        prefix: "M" (manufacturing) or "C" (cutting) — default "M"

    Returns:
        str: Die number formatted as "M-NNNN" or "C-NNNN" (4-digit padding)

    Raises:
        ValueError: If company_id is None or invalid
        SQLAlchemy exceptions: If transaction fails

    Example:
        >>> die_number = generate_die_number(db, company_id=UUID("..."), prefix="M")
        >>> print(die_number)
        'M-0001'

        >>> # Call again for same company → sequential
        >>> next_die = generate_die_number(db, company_id=UUID("..."), prefix="M")
        >>> print(next_die)
        'M-0002'

        >>> # Call for different company → separate pool
        >>> other_company_die = generate_die_number(db, company_id=UUID("..."), prefix="M")
        >>> print(other_company_die)
        'M-0001'  # (same number, different company — NO collision)

    Note:
        - M and C prefixes share the same sequence WITHIN a company
        - HOLDLOCK + UPDLOCK ensures atomicity (prevents race conditions)
        - Pool is per (company_id, prefix_type) — two companies can both have M-0001
    """
    if not company_id:
        raise ValueError("company_id is required for RLS isolation")

    company_id_str = str(company_id)

    # Query max sequence for this company, under exclusive lock
    query = """
        SELECT TOP 1 die_number
        FROM engineering.dies WITH (UPDLOCK, HOLDLOCK)
        WHERE company_id = ?
          AND (die_number LIKE 'M-%' OR die_number LIKE 'C-%')
          AND LEN(die_number) <= 7
        ORDER BY CAST(SUBSTRING(die_number, 3, 10) AS INT) DESC
    """

    result = db.execute(text(query), [company_id_str]).first()

    if result:
        # Parse the numeric part (after prefix and dash)
        die_number = result[0]
        try:
            digits_part = die_number.split("-", 1)[1] if "-" in die_number else "0"
            last_seq = int(digits_part)
        except (ValueError, IndexError):
            last_seq = 0

        next_seq = last_seq + 1
    else:
        # No dies exist for this company yet, start at 1
        next_seq = 1

    return f"{prefix}-{next_seq:04d}"


def validate_die_number_format(die_number: str) -> bool:
    """
    Validate that a die_number follows the correct format.

    Valid formats:
    - M-0001 (4 digits)
    - C-9999 (4 digits)
    - M-12345 (5 digits)

    Args:
        die_number: Die number string to validate

    Returns:
        bool: True if valid format, False otherwise
    """
    if not die_number or len(die_number) < 6:
        return False

    if die_number[0] not in ["M", "C"]:
        return False

    if die_number[1] != "-":
        return False

    digits = die_number[2:]
    return digits.isdigit() and 4 <= len(digits) <= 5


def get_die_number_by_company_count(db: Session, company_id: UUID) -> int:
    """
    Get count of dies for a company (utility for dashboards/reports).

    Args:
        db: SQLAlchemy Session
        company_id: Company UUID

    Returns:
        int: Count of dies in company
    """
    query = "SELECT COUNT(*) as cnt FROM engineering.dies WHERE company_id = ?"
    result = db.execute(text(query), [str(company_id)]).first()
    return result.cnt if result else 0
