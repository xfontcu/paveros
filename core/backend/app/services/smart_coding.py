"""
Smart Coding V6.4 - MDCT (Matricería Digital Coding & Traceability)
Formato: POSICIÓN-REVISIÓN-TROQUEL-LOTE

  POSICIÓN  = 4 caracteres (1 letra/dígito + 3 dígitos) → ej. A001, B012, 1110
  REVISIÓN  = 2 dígitos (00 = original, 01 = primera revisión...)
  TROQUEL   = 4 dígitos extraídos del die_number → ej. 2050 (de M-2050 o T-2050)
  LOTE      = 2 dígitos (01, 02...) → instancia física / lote fabricación

Ejemplo completo: A001-00-2050-01
"""
import re


def _extract_die_digits(die_number: str) -> str:
    """Extrae los 4 dígitos significativos del código de troquel.
    Soporta: M-2050, T-2050, 2050, TR-2050, etc.
    """
    # Eliminar prefijos de letra(s) + guión
    digits = re.sub(r"^[A-Za-z]+-?", "", die_number)
    # Tomar solo dígitos
    digits = re.sub(r"[^0-9]", "", digits)
    if len(digits) < 4:
        digits = digits.zfill(4)
    return digits[:4]


def generate_smart_code_base(position_code: str, revision_code: str, die_number: str) -> str:
    """Genera código base MDCT: POSICIÓN-REVISIÓN-TROQUEL (sin lote).
    Ejemplo: A001-00-2050
    """
    pos = position_code.upper().strip()[:4].ljust(4, "0")
    rev = revision_code.strip()[:2].zfill(2)
    die = _extract_die_digits(die_number)
    return f"{pos}-{rev}-{die}"


def generate_instance_code(smart_code_base: str, manufacturing_batch: str) -> str:
    """Genera código instancia completo MDCT: POSICIÓN-REVISIÓN-TROQUEL-LOTE.
    Ejemplo: A001-00-2050-01
    """
    batch = manufacturing_batch.strip()[:2].zfill(2)
    return f"{smart_code_base}-{batch}"


def validate_position_code(code: str) -> bool:
    """Posición: 4 caracteres (letra/dígito + 3 dígitos). Ej: A001, B012, 1110"""
    return bool(re.match(r"^[A-Z0-9][0-9]{3}$", code.upper().strip()))


def validate_revision_code(code: str) -> bool:
    """Revisión: exactamente 2 dígitos. Ej: 00, 01, 12"""
    return bool(re.match(r"^[0-9]{2}$", code.strip()))


def validate_batch_code(code: str) -> bool:
    """Lote: exactamente 2 dígitos. Ej: 01, 02, 15"""
    return bool(re.match(r"^[0-9]{2}$", code.strip()))


def validate_smart_code(code: str) -> bool:
    """Valida un código MDCT completo: POSICIÓN-REVISIÓN-TROQUEL-LOTE"""
    return bool(re.match(r"^[A-Z0-9][0-9]{3}-[0-9]{2}-[0-9]{4}-[0-9]{2}$", code.upper().strip()))


def parse_smart_code(code: str) -> dict:
    """Descompone un código MDCT en sus partes.

    Entrada: 'A001-00-2050-01'
    Salida: {
        'raw': 'A001-00-2050-01',
        'valid': True,
        'position_code': 'A001',   # 4 car
        'revision_code': '//',     # MDCT 4.3.35: '//' original | '00'..'99' revisión
        'die_suffix': '2050',      # 4 díg
        'batch': '01',             # 2 díg
    }
    """
    parts = code.strip().upper().split("-")
    result = {"raw": code, "valid": False}

    if len(parts) >= 3:
        pos = parts[0]
        rev = parts[1]
        die = parts[2]

        if validate_position_code(pos) and validate_revision_code(rev) and re.match(r"^[0-9]{4}$", die):
            result.update({
                "position_code": pos,
                "revision_code": rev,
                "die_suffix": die,
                "valid": True,
            })
            if len(parts) >= 4 and validate_batch_code(parts[3]):
                result["batch"] = parts[3]

    return result
