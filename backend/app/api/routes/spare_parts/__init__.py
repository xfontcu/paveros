"""spare_parts/ package — sustituye al monolítico spare_parts.py (1517L, 65 endpoints).

17 sub-routers por dominio. El router agregador reexpone los 65 endpoints exactos
(mismo path, método, dependencias, modelos pydantic) para compatibilidad con main.py
y cualquier import legacy.
"""
from fastapi import APIRouter

from . import (
    analytics, consumption, cost, cycle_counts, dashboard,
    interchange, kiosk, locations, lots_certs, obsolescence,
    quality, reorder, rules, sharpening, stock, wear, weibull,
)

router = APIRouter()
router.include_router(stock.router)
router.include_router(cost.router)
router.include_router(dashboard.router)
router.include_router(locations.router)
router.include_router(rules.router)
router.include_router(consumption.router)
router.include_router(kiosk.router)
router.include_router(quality.router)
router.include_router(interchange.router)
router.include_router(cycle_counts.router)
router.include_router(reorder.router)
router.include_router(lots_certs.router)
router.include_router(analytics.router)
router.include_router(wear.router)
router.include_router(sharpening.router)
router.include_router(obsolescence.router)
router.include_router(weibull.router)

__all__ = ["router"]
