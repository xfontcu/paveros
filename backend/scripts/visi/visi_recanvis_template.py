"""
VISI Assembly Manager — plantilla 'Recanvis' (contrato oficial Páver).

Carga la definición canónica de la plantilla Recanvis desde el XML del perfil
de usuario VISI:

    C:\\Hexagon\\VISI2025.2\\User_Profiles\\Paver\\Esp\\ASSEMBLYMANAGER.XML

La plantilla tiene 50 fields ordenados; 11 de ellos con OnTable=1 son los
visibles en columna del Assembly Manager y constituyen el set OBLIGATORIO
para extracción de recambios.

Si se modifica el XML (Director añade/quita campos), este módulo lo refleja
automáticamente al recargar — no hay hardcoding de nombres.

Falla explícita si:
  - el XML no existe
  - la plantilla 'Recanvis' no aparece dentro del XML
  - el XML está corrupto

Uso módulo:
    from visi_recanvis_template import (
        RECANVIS_XML_PATH,
        load_recanvis_template,
        get_obligatorios,
        get_opcionales,
        normalizar_acabado,
    )

    tpl = load_recanvis_template()    # raises RecanvisTemplateError si falla
    print(tpl.field_names)            # 50 str literales
    print(tpl.obligatorios)           # 11 str con OnTable=1
"""
from __future__ import annotations

import xml.etree.ElementTree as ET
from dataclasses import dataclass
from pathlib import Path
from typing import Iterable


RECANVIS_XML_PATH = Path(
    r"C:\Hexagon\VISI2025.2\User_Profiles\Paver\Esp\ASSEMBLYMANAGER.XML"
)


class RecanvisTemplateError(RuntimeError):
    """Plantilla 'Recanvis' no encontrada o inválida."""


@dataclass(frozen=True)
class RecanvisField:
    """Definición de un campo de la plantilla."""
    name: str
    position: int
    type: int
    on_table: bool

    @property
    def is_obligatorio(self) -> bool:
        return self.on_table


@dataclass(frozen=True)
class RecanvisTemplate:
    """Plantilla cargada desde el XML."""
    name: str            # 'Recanvis'
    type: int            # atributo Type del nodo Template
    fields: tuple[RecanvisField, ...]

    @property
    def field_names(self) -> tuple[str, ...]:
        return tuple(f.name for f in self.fields)

    @property
    def obligatorios(self) -> tuple[str, ...]:
        return tuple(f.name for f in self.fields if f.is_obligatorio)

    @property
    def opcionales(self) -> tuple[str, ...]:
        return tuple(f.name for f in self.fields if not f.is_obligatorio)


def load_recanvis_template(xml_path: Path | str = RECANVIS_XML_PATH) -> RecanvisTemplate:
    """Carga la plantilla Recanvis desde el XML del perfil VISI."""
    path = Path(xml_path)
    if not path.is_file():
        raise RecanvisTemplateError(
            f"ASSEMBLYMANAGER.XML no encontrado: {path}. "
            "¿Está VISI 2025.2 instalado con el perfil 'Paver' configurado?"
        )

    # XML está en UTF-16 LE con BOM. ET.parse maneja el BOM si abrimos en binario.
    try:
        with open(path, "rb") as fh:
            tree = ET.parse(fh)
    except ET.ParseError as e:
        raise RecanvisTemplateError(f"XML inválido en {path}: {e}") from e

    root = tree.getroot()

    # Buscar el nodo Template* cuyo atributo Name == 'Recanvis'.
    recanvis_node = None
    for node in root.iter():
        if node.tag.startswith("Template") and node.get("Name") == "Recanvis":
            recanvis_node = node
            break

    if recanvis_node is None:
        raise RecanvisTemplateError(
            f"Plantilla 'Recanvis' no encontrada dentro de {path}. "
            "Verificar que el Director Páver la ha creado en el Assembly Manager."
        )

    tpl_type_str = recanvis_node.get("Type", "0")
    try:
        tpl_type = int(tpl_type_str)
    except ValueError:
        tpl_type = 0

    fields_container = recanvis_node.find("Fields")
    if fields_container is None:
        raise RecanvisTemplateError(
            f"Nodo <Fields> ausente dentro de plantilla Recanvis en {path}."
        )

    out: list[RecanvisField] = []
    for child in fields_container:
        name = (child.get("Name") or "").strip()
        if not name:
            continue
        try:
            pos = int(child.get("Position", "0"))
        except ValueError:
            pos = 0
        try:
            ftype = int(child.get("Type", "0"))
        except ValueError:
            ftype = 0
        on_table = (child.get("OnTable", "0") == "1")
        out.append(RecanvisField(name=name, position=pos, type=ftype, on_table=on_table))

    if not out:
        raise RecanvisTemplateError(
            f"Plantilla 'Recanvis' sin campos en {path}."
        )

    # Ordenar por Position por si el XML está desordenado.
    out.sort(key=lambda f: f.position)
    return RecanvisTemplate(name="Recanvis", type=tpl_type, fields=tuple(out))


def get_obligatorios(xml_path: Path | str = RECANVIS_XML_PATH) -> tuple[str, ...]:
    """Atajo: nombres de campos OnTable=1 de la plantilla Recanvis."""
    return load_recanvis_template(xml_path).obligatorios


def get_opcionales(xml_path: Path | str = RECANVIS_XML_PATH) -> tuple[str, ...]:
    """Atajo: nombres de campos OnTable=0 de la plantilla Recanvis."""
    return load_recanvis_template(xml_path).opcionales


# ════════════════════════════════════════════════════════════════════════════
# Normalización Acabado → recubrimiento BD
# ════════════════════════════════════════════════════════════════════════════
# Espejo de la función MapearAcabado del macro VBA paver_full_export.bas.
# La plantilla Recanvis captura "Acabado" como texto libre del proveedor
# (ej. "Balinit Triton Star"); BD necesita normalizado (ej. "TiAlN").

def normalizar_acabado(raw: str | None) -> str | None:
    """Normaliza el field 'Acabado' literal → recubrimiento técnico estándar.

    Devuelve None si no hay valor o no se puede inferir.
    Devuelve 'ninguno' si el texto indica explícitamente ausencia.
    """
    if not raw:
        return None
    ac = raw.strip().lower()
    if not ac:
        return None

    has = lambda *needles: all(n in ac for n in needles)

    if has("balinit", "triton"):
        return "TiAlN"
    if has("balinit", "alcrona"):
        return "AlCrN"
    if has("balinit", "futura"):
        return "TiAlN"
    if "tialn" in ac:
        return "TiAlN"
    if "tin" in ac:
        return "TiN"
    if "crn" in ac:
        return "CrN"
    if "ticn" in ac:
        return "TiCN"
    if "dlc" in ac:
        return "DLC"
    if "wc/c" in ac or "wcc" in ac:
        return "WC/C"
    if ac in ("", "ninguno", "sin", "n/a", "na"):
        return "ninguno"
    if "ninguno" in ac or ac.startswith("sin "):
        return "ninguno"
    # Texto desconocido → devolver tal cual para que el Director pueda revisarlo.
    return raw.strip()


if __name__ == "__main__":
    # CLI sencillo: imprime los 50 fields ordenados.
    import sys
    try:
        tpl = load_recanvis_template()
    except RecanvisTemplateError as e:
        print(f"[FAIL] {e}", file=sys.stderr)
        sys.exit(1)
    print(f"Plantilla '{tpl.name}' (Type={tpl.type}) — {len(tpl.fields)} fields")
    for f in tpl.fields:
        mark = "*" if f.on_table else " "
        print(f"  [{mark}] {f.position:>3}  {f.name}")
    print(f"\n  Obligatorios (OnTable=1): {len(tpl.obligatorios)}")
    for n in tpl.obligatorios:
        print(f"    - {n}")
