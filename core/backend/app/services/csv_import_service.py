"""Servicio de importación CSV VISI - PaverBD v27

Importa componentes de troqueles desde archivos CSV en formato VISI.
Formato semicolon-separated:
  Posición;Descripción;Revisión;Cantidad;Material;Tratamiento;Acabado;Proveedor;Codigo;Medidas Brutas;Medidas Netas;Util Nº
"""
import csv
import io
import re
from dataclasses import dataclass, field
from typing import Optional
from app.database import Database


# ── Mapeo de categorías: palabra clave en descripción → component_category ──
_CATEGORY_MAP = [
    ("matriu", "die"),
    ("matriz", "die"),
    ("punxo", "punch"),
    ("punzo", "punch"),
    ("punch", "punch"),
    ("pastilla corte", "cutting_edge"),
    ("filo", "cutting_edge"),
    ("corte", "cutting_edge"),
    ("molla", "spring"),
    ("muelle", "spring"),
    ("spring", "spring"),
    ("guia", "guide"),
    ("columna", "guide"),
    ("expulsor", "ejector"),
    ("ejector", "ejector"),
    ("elevador", "lift_pin"),
    ("lift", "lift_pin"),
    ("regla", "ruler"),
    ("ruler", "ruler"),
    ("centrador", "centerer"),
    ("centerer", "centerer"),
    ("porta", "holder"),
    ("holder", "holder"),
    ("placa", "intermediate_plate"),
    ("pisador", "stripper"),
    ("stripper", "stripper"),
    ("postis", "die"),  # Soporte de matriz → die category
    ("sufridera", "intermediate_plate"),
]


@dataclass
class CSVRow:
    """Fila parseada del CSV VISI."""
    position_code: str
    description: str
    revision_code: str
    quantity: int
    material_code: str
    treatment: str
    coating: str
    supplier: str
    reference_code: str
    raw_dimensions: str
    net_dimensions: str
    die_reference: str


@dataclass
class ImportResult:
    """Resultado de la importación."""
    total_rows: int = 0
    imported: int = 0
    skipped: int = 0
    errors: list = field(default_factory=list)
    components_created: list = field(default_factory=list)
    bom_entries_created: int = 0


def _guess_category(description: str) -> str:
    """Infiere component_category a partir de la descripción VISI."""
    from app.services.component_classifier import classify_by_keywords
    result = classify_by_keywords(description)
    return result or "other"


def _parse_dimension(dim_str: str) -> Optional[float]:
    """Extrae la dimensión Z (longitud) de 'X66 x Y20 x Z27' → 27.0"""
    if not dim_str:
        return None
    match = re.search(r"Z\s*([\d.]+)", dim_str, re.IGNORECASE)
    if match:
        return float(match.group(1))
    return None


def _normalize_position_code(raw: str) -> str:
    """Normaliza el código de posición VISI.

    VISI usa códigos numéricos (1100, 3200, etc.)
    Los pasa como string de 4 caracteres.
    """
    code = raw.strip()
    if len(code) < 4:
        code = code.zfill(4)
    return code[:4]


def _find_or_none(db: Database, table: str, name_field: str, name_value: str) -> Optional[str]:
    """Busca un ID por nombre en tabla master. Retorna None si no existe."""
    if not name_value or not name_value.strip():
        return None
    sql = f"SELECT id FROM {table} WHERE {name_field} LIKE ? AND is_active = 1"
    result = db.execute_query(sql, [f"%{name_value.strip()}%"])
    if result:
        return str(result[0]["id"])
    return None


def parse_visi_csv(content: str, delimiter: str = ";") -> list[CSVRow]:
    """Parsea un CSV VISI y retorna lista de filas estructuradas.

    Args:
        content: Contenido del CSV como string
        delimiter: Separador (';' para VISI standard)

    Returns:
        Lista de CSVRow parseadas
    """
    rows = []
    reader = csv.reader(io.StringIO(content), delimiter=delimiter)

    # Saltar cabecera
    header = next(reader, None)
    if not header:
        return rows

    for line_num, row in enumerate(reader, start=2):
        if len(row) < 12:
            continue  # Fila incompleta, saltar

        # Limpiar espacios
        row = [cell.strip() for cell in row]

        # Saltar filas vacías
        if not row[0]:
            continue

        try:
            qty = int(row[3]) if row[3] else 1
        except ValueError:
            qty = 1

        rows.append(CSVRow(
            position_code=_normalize_position_code(row[0]),
            description=row[1],
            revision_code=row[2] if row[2] else "//",  # MDCT 4.3.35: // = pieza original
            quantity=qty,
            material_code=row[4],
            treatment=row[5],
            coating=row[6],
            supplier=row[7],
            reference_code=row[8],
            raw_dimensions=row[9],
            net_dimensions=row[10],
            die_reference=row[11],
        ))

    return rows


def import_components_from_csv(
    db: Database,
    die_id: str,
    csv_content: str,
    staff_id: str,
    delimiter: str = ";",
) -> ImportResult:
    """Importa componentes desde CSV VISI a un troquel existente.

    Args:
        db: Conexión a la base de datos
        die_id: UUID del troquel destino
        csv_content: Contenido del CSV
        staff_id: UUID del usuario que importa (para created_by)
        delimiter: Separador CSV (default ';')

    Returns:
        ImportResult con estadísticas de la importación
    """
    result = ImportResult()

    # Verificar que el troquel existe
    die = db.execute_query(
        "SELECT id, die_number FROM engineering.dies WHERE id = ? AND is_active = 1",
        [die_id]
    )
    if not die:
        result.errors.append("Troquel no encontrado")
        return result

    die_number = die[0]["die_number"]

    # Parsear CSV
    rows = parse_visi_csv(csv_content, delimiter)
    result.total_rows = len(rows)

    if not rows:
        result.errors.append("CSV vacío o sin filas válidas")
        return result

    # Wrap entire import in a single transaction for atomicity.
    # If any row fails, the whole import is rolled back.
    with db.transaction() as tx:
        for row in rows:
            try:
                # Verificar si ya existe un componente con este position_code en este troquel
                tx.execute(
                    """SELECT id FROM engineering.die_components
                       WHERE die_id = ? AND position_code = ? AND is_active = 1""",
                    [die_id, row.position_code]
                )
                existing = tx.fetchone()
                if existing:
                    result.skipped += 1
                    result.errors.append(
                        f"Posición {row.position_code} ya existe en troquel {die_number}, saltada"
                    )
                    continue

                # Resolver material_id (uses helper with separate read queries)
                material_id = _find_or_none(db, "master.materials", "code", row.material_code)
                if not material_id and row.material_code:
                    material_id = _find_or_none(db, "master.materials", "name", row.material_code)

                # Resolver coating_id
                coating_id = _find_or_none(db, "master.coatings", "name", row.coating)

                # Resolver supplier_id
                supplier_id = _find_or_none(db, "master.suppliers", "name", row.supplier)

                # Inferir categoría
                category = _guess_category(row.description)

                # Extraer dimensiones
                nominal_length = _parse_dimension(row.raw_dimensions)
                min_safe_length = _parse_dimension(row.net_dimensions)

                # Normalizar revision_code a 2 dígitos
                rev = row.revision_code.strip()
                if not rev:
                    rev = "00"
                elif len(rev) == 1:
                    rev = f"0{rev}"
                elif len(rev) > 2:
                    rev = rev[:2]

                # INSERT componente
                tx.execute("""
                    DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
                    INSERT INTO engineering.die_components
                        (die_id, position_code, revision_code, component_category,
                         material_id, coating_id, supplier_id, supplier_ref,
                         nominal_length_mm, minimum_safe_length_mm,
                         unit_cost_eur, min_stock_level, reorder_quantity, created_by)
                    OUTPUT INSERTED.id INTO @tmp
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, 1, 1, ?)
                            SELECT id FROM @tmp;
                """, [
                    die_id, row.position_code, rev, category,
                    material_id, coating_id, supplier_id, row.reference_code or None,
                    nominal_length, min_safe_length,
                    staff_id,
                ])
                comp_row = tx.fetchone()

                if comp_row:
                    comp_id = str(comp_row[0])
                    result.imported += 1
                    result.components_created.append({
                        "id": comp_id,
                        "position_code": row.position_code,
                        "description": row.description,
                        "category": category,
                    })

                    # Crear entrada BOM si hay cantidad
                    if row.quantity > 0:
                        tx.execute("""
                            INSERT INTO engineering.die_bom
                                (die_id, component_def_id, stage_number, position_in_stage,
                                 quantity_required, is_critical, notes, created_by)
                            VALUES (?, ?, 1, ?, ?, 1, ?, ?)
                        """, [
                            die_id, comp_id, row.position_code,
                            row.quantity,
                            f"Importado VISI: {row.description}",
                            staff_id,
                        ])
                        result.bom_entries_created += 1

            except Exception as e:
                result.errors.append(f"Error en posición {row.position_code}: {str(e)}")
                raise  # Re-raise to trigger transaction rollback

    return result
