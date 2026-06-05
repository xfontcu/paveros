#!/usr/bin/env python3
"""
Importador M-2395 Troquel desde archivos CSV
Convierte Components_M-2395.csv + Normalizats_M-2395.csv → VisiImportRequest JSON
Ejecutar: python3 import_m2395_from_csv.py
"""

import json
import csv
import re
from pathlib import Path
from typing import Optional, List, Dict

# Mapeo de categorías CSV → Pydantic enum (punzón, matriz, guía, muelle, placa, otro)
CATEGORY_MAPPING = {
    "placa": "placa",
    "placa casquillo": "placa",
    "postizo": "matriz",  # Postizos son piezas de matriz
    "punzon": "punzón",
    "punzon silueta": "punzón",
    "punzon separar": "punzón",
    "rmac": "otro",  # Componentes normalizados
    "rmao": "otro",
    "rpbc": "otro",
    "rpbo": "otro",
    "corte": "placa",  # Placas de corte
}

def map_category(desc: str) -> str:
    """Mapea descripción CSV a categoría Pydantic."""
    desc_lower = desc.lower()
    for key, category in CATEGORY_MAPPING.items():
        if key in desc_lower:
            return category
    return "otro"  # Default

def parse_dimensions(dim_str: Optional[str]) -> tuple[Optional[float], Optional[float], Optional[float]]:
    """Parsea 'X70.1 x Y37.7 x Z32.1' → (70.1, 37.7, 32.1)"""
    if not dim_str:
        return None, None, None

    try:
        # Pattern: X<float> x Y<float> x Z<float>
        match = re.search(r'X([\d.]+)\s*x\s*Y([\d.]+)\s*x\s*Z([\d.]+)', dim_str, re.IGNORECASE)
        if match:
            return float(match.group(1)), float(match.group(2)), float(match.group(3))
    except:
        pass
    return None, None, None

def read_components_csv(filepath: Path) -> List[Dict]:
    """Lee Components_M-2395.csv y retorna lista de componentes."""
    components = []

    # Leer archivo en bytes y intentar detectar encoding
    encodings_to_try = ['latin-1', 'iso-8859-1', 'cp1252', 'utf-8']
    file_content = None
    used_encoding = None

    for encoding in encodings_to_try:
        try:
            with open(filepath, 'r', encoding=encoding) as f:
                file_content = f.read()
                used_encoding = encoding
                break
        except (UnicodeDecodeError, LookupError):
            continue

    if file_content is None:
        raise Exception(f"No se pudo leer {filepath}")

    # Parsear CSV desde contenido en memoria
    lines = file_content.split('\n')
    reader = csv.DictReader(lines)

    for row in reader:
        if not row or not row.get('Artículo') and not row.get('Articulo'):
            continue

        position = row.get('Posición', '').strip() or row.get('Posicion', '').strip()
        description = row.get('Descripción', '').strip() or row.get('Descripcion', '').strip()
        quantity_str = row.get('Cantidad', '1').strip()

        try:
            # Parsear cantidad (puede ser "P3", "2", etc)
            quantity = 1
            for char in quantity_str:
                if char.isdigit():
                    quantity = int(char)
                    break
        except:
            quantity = 1

        dimensions = row.get('Medidas Netas', '').strip() or row.get('Medidas netas', '').strip()
        material = row.get('Material', '').strip()

        bbox_x, bbox_y, bbox_z = parse_dimensions(dimensions)

        # Skip si no hay dimensiones o posición
        if not position or not bbox_x:
            continue

        # Asegurar position_code es 4 dígitos
        position_code = position.zfill(4)[-4:]

        components.append({
            'position_code': position_code,
            'component_category': map_category(description),
            'quantity': max(1, quantity),
            'bbox_x_mm': bbox_x,
            'bbox_y_mm': bbox_y,
            'bbox_z_mm': bbox_z,
            'description': description,
            'material_grade': material if material else None,
        })

    return components

def create_visi_import_request(components: List[Dict], die_number: str = "M-2395") -> Dict:
    """Crea VisiImportRequest compatible con Pydantic."""
    return {
        "die_number": die_number,
        "source": "visi_bridge",
        "components": [
            {
                "position_code": c['position_code'],
                "component_category": c['component_category'],
                "quantity": c['quantity'],
                "bbox_x_mm": c['bbox_x_mm'],
                "bbox_y_mm": c['bbox_y_mm'],
                "bbox_z_mm": c['bbox_z_mm'],
                "description": c['description'],
                "material_grade": c['material_grade'],
            }
            for c in components
        ],
        "strip_study": None
    }

def main():
    # Rutas
    csv_components = Path("H:\\Oficina Tecnica\\Planos\\M-2395 Spigot Waterbox E3870072076\\Recanvis\\Components_M-2395.csv")
    csv_normalizados = Path("H:\\Oficina Tecnica\\Planos\\M-2395 Spigot Waterbox E3870072076\\Recanvis\\Normalizats_M-2395.csv")
    output_json = Path("F:\\PaverBD\\production\\imports\\m2395_visi_import.json")

    # Crear output dir
    output_json.parent.mkdir(parents=True, exist_ok=True)

    print("[M-2395 IMPORTER] Leyendo Components_M-2395.csv...")
    components = read_components_csv(csv_components)

    print(f"[M-2395 IMPORTER] Encontrados {len(components)} componentes")

    print("[M-2395 IMPORTER] Leyendo Normalizats_M-2395.csv...")
    normalizados = read_components_csv(csv_normalizados)
    print(f"[M-2395 IMPORTER] Encontrados {len(normalizados)} componentes normalizados")

    # Combinar
    all_components = components + normalizados

    # Crear request
    visi_request = create_visi_import_request(all_components)

    # Guardar JSON
    with open(output_json, 'w', encoding='utf-8') as f:
        json.dump(visi_request, f, indent=2, ensure_ascii=False)

    print(f"\n[M-2395 IMPORTER] OK - JSON guardado: {output_json}")
    print(f"   Total componentes: {len(visi_request['components'])}")
    print(f"   Troquel: {visi_request['die_number']}")

    # Mostrar sample
    print(f"\n[SAMPLE] Primeros 3 componentes:")
    for i, comp in enumerate(visi_request['components'][:3]):
        print(f"  [{i+1}] Pos {comp['position_code']} | {comp['component_category']} | {comp['description']}")
        print(f"       Dims: {comp['bbox_x_mm']}x{comp['bbox_y_mm']}x{comp['bbox_z_mm']}mm | Qty: {comp['quantity']}")

if __name__ == "__main__":
    main()
