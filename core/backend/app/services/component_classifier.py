"""
Component Category Classifier — PaverBD
Auto-recognize component type from VISI filename, description, and geometry data.

Used by:
- csv_import_service.py (keyword-only, existing)
- geometry_watcher.py (keyword + geometry heuristics)
- geometry_service.py (post-analysis classification)

Categories (from engineering.die_components CHECK):
  punch, die, spring, guide, ejector, cutting_edge,
  lift_pin, ruler, centerer, holder, intermediate_plate,
  stripper, other
"""
import re
import logging
from typing import Optional

logger = logging.getLogger(__name__)

# ── Keyword map (case-insensitive match in description/filename) ──
KEYWORD_MAP = [
    # Catalan / Spanish / English keywords → category
    ("matriu", "die"),
    ("matriz", "die"),
    ("matrix", "die"),
    ("postis", "die"),
    ("punxo", "punch"),
    ("punzo", "punch"),
    ("punch", "punch"),
    ("pastilla corte", "cutting_edge"),
    ("filo", "cutting_edge"),
    ("cutting", "cutting_edge"),
    ("insert", "cutting_edge"),
    ("molla", "spring"),
    ("muelle", "spring"),
    ("spring", "spring"),
    ("guia", "guide"),
    ("columna", "guide"),
    ("guide", "guide"),
    ("pillar", "guide"),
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
    ("sufridera", "intermediate_plate"),
    ("backup", "intermediate_plate"),
    ("pisador", "stripper"),
    ("stripper", "stripper"),
    ("pad", "stripper"),
]


def classify_by_keywords(text: str) -> Optional[str]:
    """Classify component category by keyword matching in text (description, filename)."""
    if not text:
        return None
    lower = text.lower().strip()
    for keyword, category in KEYWORD_MAP:
        if keyword in lower:
            return category
    return None


def classify_by_geometry(
    bbox_length_mm: Optional[float] = None,
    bbox_width_mm: Optional[float] = None,
    bbox_height_mm: Optional[float] = None,
    total_volume_mm3: Optional[float] = None,
    num_holes: Optional[int] = None,
    num_solids: Optional[int] = None,
) -> Optional[str]:
    """Classify component category by geometric heuristics.

    Rules based on typical progressive die component characteristics:
    - Springs: very small volume, cylindrical (height >> width)
    - Guide pillars: tall and thin, cylindrical
    - Intermediate plates: flat (height < 10mm), large area, many holes
    - Strippers: flat, medium area, some holes
    - Punches: tall, small cross-section
    - Die blocks: large volume, many holes
    """
    if not any([bbox_length_mm, bbox_width_mm, bbox_height_mm]):
        return None

    l = bbox_length_mm or 0
    w = bbox_width_mm or 0
    h = bbox_height_mm or 0
    vol = total_volume_mm3 or 0
    holes = num_holes or 0

    # Skip if dimensions are zero
    if l == 0 or w == 0 or h == 0:
        return None

    aspect_ratio = max(l, w, h) / max(min(l, w, h), 0.1)
    area = l * w
    is_flat = h < 15 and area > 500
    is_tall_thin = h > 50 and max(l, w) < 30

    # Spring: very small, tall relative to width
    if vol < 500 and aspect_ratio > 5 and is_tall_thin:
        return "spring"

    # Guide pillar: tall and thin, cylindrical-ish
    if is_tall_thin and h > 80 and holes <= 1:
        return "guide"

    # Ejector pin: very thin, tall
    if max(l, w) < 15 and h > 30:
        return "ejector"

    # Lift pin: medium thin, tall
    if max(l, w) < 25 and h > 40 and holes <= 2:
        return "lift_pin"

    # Intermediate plate: flat, large area, many holes
    if is_flat and area > 5000 and holes >= 8:
        return "intermediate_plate"

    # Stripper: flat, medium area, some holes
    if is_flat and area > 2000 and 2 <= holes <= 10:
        return "stripper"

    # Die block: large volume, many holes
    if vol > 50000 and holes >= 4:
        return "die"

    # Punch: medium volume, tall
    if h > 40 and max(l, w) < 50 and vol < 30000:
        return "punch"

    return None


def classify_component(
    filename: str = "",
    description: str = "",
    bbox_length_mm: Optional[float] = None,
    bbox_width_mm: Optional[float] = None,
    bbox_height_mm: Optional[float] = None,
    total_volume_mm3: Optional[float] = None,
    num_holes: Optional[int] = None,
    num_solids: Optional[int] = None,
) -> dict:
    """Full classification pipeline: keywords first, then geometry heuristics.

    Returns:
        {
            "suggested_category": str or None,
            "confidence": "high" | "medium" | "low",
            "method": "keyword" | "geometry" | None,
            "source": str  # what matched
        }
    """
    # 1. Try keywords in filename
    cat = classify_by_keywords(filename)
    if cat:
        return {
            "suggested_category": cat,
            "confidence": "high",
            "method": "keyword",
            "source": f"filename: {filename}",
        }

    # 2. Try keywords in description
    cat = classify_by_keywords(description)
    if cat:
        return {
            "suggested_category": cat,
            "confidence": "high",
            "method": "keyword",
            "source": f"description: {description[:50]}",
        }

    # 3. Try geometry heuristics
    cat = classify_by_geometry(
        bbox_length_mm=bbox_length_mm,
        bbox_width_mm=bbox_width_mm,
        bbox_height_mm=bbox_height_mm,
        total_volume_mm3=total_volume_mm3,
        num_holes=num_holes,
        num_solids=num_solids,
    )
    if cat:
        return {
            "suggested_category": cat,
            "confidence": "medium",
            "method": "geometry",
            "source": f"bbox={bbox_length_mm:.0f}x{bbox_width_mm:.0f}x{bbox_height_mm:.0f} vol={total_volume_mm3:.0f} holes={num_holes}",
        }

    return {
        "suggested_category": None,
        "confidence": "low",
        "method": None,
        "source": "no match",
    }
