"""
VISI Component Image & Characteristics Extractor
PaverBD -- Extracts component photos and specs from VISI WKF files.

VISI 2025.2 Hexagon installed at C:\\hexagon.
WKF files are ZIP archives containing XML + geometry data.

Usage (CLI):
    python -m app.services.visi_component_extractor --die M-2206 --wkf "C:\\path\\to\\file.wkf"

Usage (API):
    POST /engineering-workflow/extract-components/{die_id}

Strategy:
  1. Try COM automation first (works if VISI is already running)
  2. Fall back to WKF XML extraction (always available)
  3. Generate placeholder images via PIL if COM unavailable
  4. Save metadata JSON if PIL also unavailable
"""

import json
import logging
import os
import re
import sys
import zipfile
import xml.etree.ElementTree as ET
import defusedxml.ElementTree as DefusedET  # XXE-safe parsing (bandit B314); ET kept for type hints
from datetime import datetime
from pathlib import Path
from typing import Any, Dict, List, Optional

logger = logging.getLogger(__name__)

# ── Paths ────────────────────────────────────────────────────────────────────
STORAGE_DIR = Path(r"F:\PaverOS\storage\component_images")
VISI_INSTALL = Path(r"C:\hexagon")
VISI_ROOT = r"C:\Hexagon\VISI2025.2"

# COM ProgID registered by VISI installer
VISI_COM_PROGID = "VISI.Application"


class VisiComponentExtractor:
    """Extract component images and characteristics from VISI WKF files.

    Two modes:
    - COM mode: connects to a running VISI instance, isolates each body,
      sets isometric view, captures screenshots.
    - XML fallback: parses the WKF ZIP for XML metadata (names, materials,
      bounding boxes) without needing VISI running.
    """

    def __init__(self) -> None:
        self.visi: Any = None
        self.connected: bool = False

    # ── COM connection ───────────────────────────────────────────────────

    def connect_visi(self) -> bool:
        """Connect to VISI via COM automation.

        Returns True if connected, False otherwise (fallback mode).
        """
        try:
            import win32com.client  # type: ignore[import-untyped]
        except ImportError:
            logger.warning("win32com not available - using XML fallback mode")
            return False

        # Try running instance first, then launch new one
        for method in ("GetActiveObject", "Dispatch"):
            try:
                if method == "GetActiveObject":
                    self.visi = win32com.client.GetActiveObject(VISI_COM_PROGID)
                else:
                    self.visi = win32com.client.Dispatch(VISI_COM_PROGID)
                self.connected = True
                logger.info("Connected to VISI via %s", method)
                return True
            except Exception as e:
                continue

        logger.warning("Cannot connect to VISI COM - using XML fallback mode")
        return False

    def disconnect(self) -> None:
        """Release COM reference."""
        self.visi = None
        self.connected = False

    # ── Main extraction entry point ──────────────────────────────────────

    def extract_from_wkf(self, wkf_path: str, die_number: str) -> Dict[str, Any]:
        """Extract component data from a WKF file.

        Args:
            wkf_path: Absolute path to the .wkf file.
            die_number: Die identifier (e.g. "M-2206").

        Returns:
            Dict with die_number, components list, extraction metadata.
        """
        wkf = Path(wkf_path)
        if not wkf.exists():
            raise FileNotFoundError(f"WKF file not found: {wkf_path}")

        components = self._parse_wkf_xml(wkf, die_number)

        # Try COM image capture, fall back to placeholders
        if self.connected and self.visi:
            self._extract_images_com(str(wkf), die_number, components)
        else:
            self._generate_placeholder_images(die_number, components)

        return {
            "die_number": die_number,
            "wkf_path": str(wkf_path),
            "components_found": len(components),
            "components": components,
            "extracted_at": datetime.now().isoformat(),
            "method": "com" if self.connected else "xml_fallback",
        }

    # ── WKF XML parsing ──────────────────────────────────────────────────

    def _parse_wkf_xml(self, wkf: Path, die_number: str) -> List[Dict[str, Any]]:
        """Parse component metadata from WKF ZIP's XML files."""
        components: List[Dict[str, Any]] = []

        try:
            with zipfile.ZipFile(wkf, "r") as z:
                xml_files = [f for f in z.namelist() if f.lower().endswith(".xml")]

                for xml_file in xml_files:
                    try:
                        with z.open(xml_file) as xf:
                            tree = DefusedET.parse(xf)
                            root = tree.getroot()
                            self._walk_xml_bodies(root, die_number, components)
                    except ET.ParseError:
                        logger.debug("Skipping unparseable XML: %s", xml_file)
                        continue
        except zipfile.BadZipFile:
            logger.warning("WKF is not a valid ZIP: %s", wkf)

        return components

    def _walk_xml_bodies(
        self,
        root: ET.Element,
        die_number: str,
        components: List[Dict[str, Any]],
    ) -> None:
        """Recursively find body/component/part elements in XML tree."""
        _BODY_TAGS = {"body", "component", "part", "solid", "assembly"}

        for element in root.iter():
            tag_lower = element.tag.lower().split("}")[-1]  # strip namespace
            if tag_lower not in _BODY_TAGS:
                continue

            comp = self._parse_body_element(element, die_number)
            if comp:
                components.append(comp)

    def _parse_body_element(
        self, element: ET.Element, die_number: str
    ) -> Optional[Dict[str, Any]]:
        """Extract meaningful data from a body/component XML element."""
        attrs = element.attrib

        name = attrs.get("name", attrs.get("Name", attrs.get("id", "")))
        if not name:
            return None

        comp: Dict[str, Any] = {
            "name": name,
            "die_number": die_number,
            "position_code": self._extract_position(name),
            "material": attrs.get("material", attrs.get("Material", "")),
            "color": attrs.get("color", attrs.get("Color", "")),
        }

        # Bounding box / dimensions
        for dim_tag in ("BoundingBox", "Dimensions", "Size", "Extent", "Box"):
            dim_el = element.find(f".//{dim_tag}")
            if dim_el is not None:
                comp["dimensions"] = {
                    "x": _safe_float(dim_el, ("x", "X", "length", "dx")),
                    "y": _safe_float(dim_el, ("y", "Y", "width", "dy")),
                    "z": _safe_float(dim_el, ("z", "Z", "height", "dz")),
                }
                break

        # Physical properties
        for prop in ("Volume", "Mass", "Weight", "Area", "SurfaceArea"):
            prop_el = element.find(f".//{prop}")
            if prop_el is not None:
                val = prop_el.text or prop_el.get("value", "0")
                try:
                    comp[prop.lower()] = float(val)
                except (ValueError, TypeError):
                    pass

        return comp

    @staticmethod
    def _extract_position(name: str) -> str:
        """Extract position code from component name.

        Recognizes patterns: POS01, P01, 1110, etc.
        """
        m = re.search(r"(?:POS|P)?(\d{2,4})", name, re.IGNORECASE)
        return m.group(1) if m else name[:10]

    # ── COM image extraction ─────────────────────────────────────────────

    def _extract_images_com(
        self,
        wkf_path: str,
        die_number: str,
        components: List[Dict[str, Any]],
    ) -> None:
        """Capture per-component screenshots using VISI COM automation.

        For each body: hide all others, set isometric view, zoom-to-fit,
        export 800x600 PNG.
        """
        output_dir = STORAGE_DIR / die_number
        output_dir.mkdir(parents=True, exist_ok=True)

        try:
            self.visi.FileOpen(wkf_path)
            doc = self.visi.ActiveDocument

            # Enumerate bodies
            bodies = []
            if hasattr(doc, "Bodies"):
                try:
                    for b in doc.Bodies:
                        bodies.append(b)
                except Exception as e:
                    pass

            if not bodies:
                logger.warning("No bodies found via COM for %s", die_number)
                self._generate_placeholder_images(die_number, components)
                return

            for i, body in enumerate(bodies):
                try:
                    # Hide all
                    for b in bodies:
                        try:
                            b.Visible = False
                        except Exception as e:
                            pass

                    # Show only current body
                    body.Visible = True

                    # Isometric view
                    if hasattr(doc, "ViewIsometric"):
                        doc.ViewIsometric()
                    elif hasattr(doc, "SetView"):
                        doc.SetView("Isometric")

                    # Zoom to fit
                    if hasattr(doc, "ZoomAll"):
                        doc.ZoomAll()
                    elif hasattr(doc, "ZoomExtents"):
                        doc.ZoomExtents()

                    # Determine position code
                    pos_code = (
                        components[i]["position_code"]
                        if i < len(components)
                        else f"comp_{i:03d}"
                    )
                    img_path = str(output_dir / f"{pos_code}.png")

                    # Export screenshot
                    if hasattr(doc, "ExportImage"):
                        doc.ExportImage(img_path, 800, 600)
                    elif hasattr(doc, "SaveScreenshot"):
                        doc.SaveScreenshot(img_path)
                    else:
                        logger.warning("No screenshot method found on VISI document")
                        continue

                    if i < len(components):
                        components[i]["image_path"] = img_path

                    logger.info("Captured %s -> %s", pos_code, img_path)

                except Exception as e:
                    logger.warning("Error capturing body %d: %s", i, e)

            # Restore all visible
            for b in bodies:
                try:
                    b.Visible = True
                except Exception as e:
                    pass

        except Exception as e:
            logger.error("COM image extraction failed: %s", e)
            self._generate_placeholder_images(die_number, components)

    # ── Placeholder image generation ─────────────────────────────────────

    def _generate_placeholder_images(
        self,
        die_number: str,
        components: List[Dict[str, Any]],
    ) -> None:
        """Generate placeholder info cards when VISI COM is not available.

        Uses PIL if installed; otherwise saves JSON metadata.
        """
        output_dir = STORAGE_DIR / die_number
        output_dir.mkdir(parents=True, exist_ok=True)

        try:
            from PIL import Image, ImageDraw  # type: ignore[import-untyped]

            for comp in components:
                pos = comp.get("position_code", "unknown")
                img = Image.new("RGB", (400, 300), color=(30, 30, 40))
                draw = ImageDraw.Draw(img)

                y = 20
                draw.text((20, y), f"{die_number} - {pos}", fill=(100, 180, 255))
                y += 30
                draw.text(
                    (20, y),
                    f"Componente: {comp.get('name', '-')}",
                    fill=(200, 200, 200),
                )
                y += 30
                draw.text(
                    (20, y),
                    f"Material: {comp.get('material', '-')}",
                    fill=(200, 200, 200),
                )
                y += 30

                dims = comp.get("dimensions", {})
                if dims:
                    draw.text(
                        (20, y),
                        f"Dim: {dims.get('x', 0):.1f} x "
                        f"{dims.get('y', 0):.1f} x "
                        f"{dims.get('z', 0):.1f} mm",
                        fill=(200, 200, 200),
                    )
                    y += 30

                draw.text((20, y + 20), "Imagen pendiente", fill=(150, 150, 150))
                draw.text(
                    (20, y + 40),
                    "Abrir VISI para captura automatica",
                    fill=(100, 100, 100),
                )

                img_path = str(output_dir / f"{pos}.png")
                img.save(img_path)
                comp["image_path"] = img_path

        except ImportError:
            # No PIL -- save JSON metadata only
            for comp in components:
                pos = comp.get("position_code", "unknown")
                meta_path = str(output_dir / f"{pos}.json")
                with open(meta_path, "w", encoding="utf-8") as f:
                    json.dump(comp, f, indent=2, ensure_ascii=False)
                comp["metadata_path"] = meta_path
                logger.info("Saved metadata (no PIL): %s", meta_path)


# ── Helpers ──────────────────────────────────────────────────────────────────


def _safe_float(el: ET.Element, attr_names: tuple) -> float:
    """Try multiple attribute names, return first valid float or 0."""
    for name in attr_names:
        val = el.get(name)
        if val is not None:
            try:
                return float(val)
            except (ValueError, TypeError):
                continue
    return 0.0


# ── Public API ───────────────────────────────────────────────────────────────


def extract_die_components(die_number: str, wkf_path: str) -> Dict[str, Any]:
    """Main entry point -- extract components from a WKF file.

    Args:
        die_number: Die identifier (e.g. "M-2206").
        wkf_path: Absolute path to the .wkf file.

    Returns:
        Dict with extraction results (components, images, metadata).
    """
    extractor = VisiComponentExtractor()
    extractor.connect_visi()
    try:
        return extractor.extract_from_wkf(wkf_path, die_number)
    finally:
        extractor.disconnect()


# ── CLI ──────────────────────────────────────────────────────────────────────

if __name__ == "__main__":
    import argparse

    parser = argparse.ArgumentParser(
        description="Extract VISI component images and characteristics"
    )
    parser.add_argument("--die", required=True, help="Die number (e.g., M-2206)")
    parser.add_argument("--wkf", required=True, help="Path to WKF file")
    parser.add_argument("--verbose", action="store_true")
    args = parser.parse_args()

    logging.basicConfig(
        level=logging.DEBUG if args.verbose else logging.INFO,
        format="%(asctime)s %(levelname)s %(name)s: %(message)s",
    )

    result = extract_die_components(args.die, args.wkf)
    print(json.dumps(result, indent=2, ensure_ascii=False))
