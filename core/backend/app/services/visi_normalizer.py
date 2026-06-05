"""
VISI Numeric Field Normalizer — PaverBD
Regla: cualquier campo numérico importado de VISI con menos de 4 dígitos
se rellena con ceros a la izquierda.

Aplica a campos de tipo CÓDIGO (position_code, station numbers, etc.),
NO a campos de medida (mm, kg, EUR, pct).
"""
import re
from typing import Optional, Dict, Any


# Campos que son CÓDIGOS numéricos → deben tener mínimo 4 dígitos con zero-pad
CODE_FIELDS = {
    "position_code", "num_stations", "station_number", "station",
    "die_number_suffix", "sequence", "tool_id", "part_number",
}

# Campos que son MEDIDAS → NUNCA se les hace zero-pad
MEASURE_FIELDS = {
    "bbox_x_mm", "bbox_y_mm", "bbox_z_mm",
    "raw_volume_cm3", "finished_volume_cm3", "material_to_remove_cm3",
    "total_surface_area_cm2", "grinding_area_cm2",
    "wire_cut_perimeter_mm", "wire_cut_thickness_mm",
    "progression_mm", "coil_width_mm", "strip_length_mm",
    "blank_length_mm", "blank_width_mm", "blank_area_mm2",
    "material_utilization_pct", "scrap_pct",
    "cutting_perimeter_mm", "cutting_force_kn", "drawing_force_kn",
    "stripper_force_kn", "total_force_kn", "required_tonnage",
    "recommended_press_tn", "thickness_mm", "weight_per_piece_g",
    "strip_area_per_step_mm2",
}


def pad_numeric_code(value: Any, min_digits: int = 4) -> str:
    """Rellena un valor numérico con ceros a la izquierda hasta min_digits.

    - "5"    → "0005"
    - "42"   → "0042"
    - "110"  → "0110"
    - "1234" → "1234" (ya tiene 4+)
    - "A001" → "A001" (no es puramente numérico, no se toca)
    - None   → ""
    """
    if value is None:
        return ""
    s = str(value).strip()
    if not s:
        return s

    # Si es puramente dígitos, rellenar con ceros
    if s.isdigit():
        return s.zfill(min_digits)

    # Si empieza con letra(s) + dígitos (ej: "A12"), pad solo la parte numérica
    match = re.match(r'^([A-Za-z]+)(\d+)$', s)
    if match:
        prefix = match.group(1)
        digits = match.group(2)
        return f"{prefix}{digits.zfill(min_digits)}"

    return s


def normalize_visi_string_field(field_name: str, value: Any, min_digits: int = 4) -> Any:
    """Normaliza un campo string de importación VISI.
    Si el campo es un código numérico y tiene < min_digits dígitos, lo rellena.
    Si es un campo de medida, lo deja como está.
    """
    if value is None:
        return value

    # Campos de medida nunca se tocan
    if field_name in MEASURE_FIELDS:
        return value

    # Para campos string que son códigos numéricos
    if isinstance(value, str):
        s = value.strip()
        # Si es puramente numérico y tiene < min_digits dígitos
        if s.isdigit() and len(s) < min_digits:
            return s.zfill(min_digits)
        # Si es alfanumérico tipo A12 → A0012
        match = re.match(r'^([A-Za-z]+)(\d+)$', s)
        if match and len(match.group(2)) < min_digits:
            return f"{match.group(1)}{match.group(2).zfill(min_digits)}"

    # Para campos int que son códigos, devolver string con zero-pad
    if isinstance(value, (int, float)) and field_name in CODE_FIELDS:
        return str(int(value)).zfill(min_digits)

    return value


def normalize_visi_import_dict(data: Dict[str, Any], min_digits: int = 4) -> Dict[str, Any]:
    """Normaliza todos los campos de un dict de importación VISI.
    Aplica zero-padding a campos numéricos tipo código.
    """
    result = {}
    for k, v in data.items():
        if isinstance(v, str) and v.strip().isdigit() and len(v.strip()) < min_digits:
            # Cualquier campo string puramente numérico con < 4 dígitos → pad
            result[k] = v.strip().zfill(min_digits)
        elif isinstance(v, dict):
            result[k] = normalize_visi_import_dict(v, min_digits)
        elif isinstance(v, list):
            result[k] = [
                normalize_visi_import_dict(item, min_digits) if isinstance(item, dict) else item
                for item in v
            ]
        else:
            result[k] = v
    return result


def normalize_position_code(code: Optional[str], min_digits: int = 4) -> Optional[str]:
    """Normaliza position_code específicamente: asegura mínimo min_digits caracteres.

    "110" → "0110"
    "1"   → "0001"
    "A1"  → "A001"
    """
    if not code:
        return code
    return pad_numeric_code(code.strip(), min_digits)
